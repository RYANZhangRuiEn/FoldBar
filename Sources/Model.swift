import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class Model: ObservableObject {
    static let delays = [0, 3, 5, 10, 15, 30, 60]
    private let prefs: UserDefaults
    private var bar: MenuBar?
    private var key: HotKey?
    private var timer: Timer?
    private var clock = PointerClock()
    private var suspended = false
    private var observation: NSKeyValueObservation?
    private var refresh: Task<Void, Never>?
    private var press: Task<Void, Never>?
    private let drawer = Drawer()
    private var settings: (() -> Void)?
    private var running: Set<String> = []
    private var lastAllowed: [String]?
    private var revealing: String?
    private var stoppedForError = false

    @Published private(set) var apps: [BarApp] = []
    @Published private(set) var chosen: [String]
    @Published private(set) var state: Presentation = .arranging
    @Published private(set) var trusted = false
    @Published private(set) var problem: String?
    @Published private(set) var keyError = false
    @Published private(set) var login = false
    @Published private(set) var loginApproval = false
    @Published private(set) var loginError: String?
    @Published var mode: LayoutMode {
        didSet { prefs.set(mode.rawValue, forKey: "mode"); if state.isOpen && state != .arranging { select(.collapsed) } }
    }
    @Published var direct: Bool {
        didSet {
            prefs.set(direct, forKey: "direct")
            if direct && !FBTrusted() { FBRequestAccess() }
            trusted = FBTrusted()
        }
    }
    @Published var delay: Int {
        didSet { prefs.set(delay, forKey: "delay"); updateTimer() }
    }
    @Published var hover: Bool {
        didSet { prefs.set(hover, forKey: "hover"); updateTimer() }
    }
    @Published var shortcut: Shortcut {
        didSet { prefs.set(shortcut.rawValue, forKey: "shortcut"); bindKey() }
    }
    @Published var collapseAtStart: Bool {
        didSet { prefs.set(collapseAtStart, forKey: "collapseAtStart") }
    }

    init(defaults: UserDefaults = .standard) {
        prefs = defaults
        defaults.register(defaults: ["delay": 10, "collapseAtStart": true])
        let savedDelay = defaults.integer(forKey: "delay")
        delay = Self.delays.contains(savedDelay) ? savedDelay : 10
        hover = defaults.bool(forKey: "hover")
        mode = LayoutMode(rawValue: defaults.string(forKey: "mode") ?? "") ?? .drawer
        direct = defaults.bool(forKey: "direct")
        chosen = (defaults.stringArray(forKey: "chosen") ?? []).filter { Visibility.selectable($0) }
        shortcut = Shortcut(rawValue: defaults.integer(forKey: "shortcut")) ?? .controlOptionB
        collapseAtStart = defaults.bool(forKey: "collapseAtStart")
        if defaults.bool(forKey: "completedSetupV2") {
            state = collapseAtStart ? .collapsed : .expanded
        }
    }

    var active: [BarApp] {
        chosen.compactMap { id in apps.first { $0.id == id } }
    }

    func start(settings: @escaping () -> Void) {
        self.settings = settings
        let bar = MenuBar()
        bar.clickedHandle = { [weak self] in self?.toggle(click: true) }
        bar.arrange = { [weak self] in self?.arrange() }
        bar.settings = { [weak self] in
            if self?.state == .expanded && self?.mode == .drawer { self?.select(.collapsed) }
            settings()
        }
        self.bar = bar
        drawer.dismiss = { [weak self] in self?.select(.collapsed) }
        drawer.choose = { [weak self] app in self?.reveal(app) }
        let key = HotKey()
        key.action = { [weak self] in self?.toggle() }
        self.key = key
        bindKey()
        refreshLogin()
        observation = NSWorkspace.shared.observe(\.runningApplications, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.scheduleRefresh() }
        }
        scan()
        guard FBAvailable() else { failed(); return }
        if active.isEmpty && state == .expanded { state = .collapsed }
        render()
        updateTimer()
    }

    private func scheduleRefresh() {
        refresh?.cancel()
        refresh = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            guard let self, self.bar != nil else { return }
            let before = self.active.map(\.pid)
            self.scan()
            if self.state == .expanded && self.mode == .drawer && before != self.active.map(\.pid) {
                self.select(.collapsed)
            } else { self.apply() }
        }
    }

    func scan() {
        trusted = FBTrusted()
        let all = NSWorkspace.shared.runningApplications.filter { !$0.isTerminated }
        running = Set(all.compactMap(\.bundleIdentifier))
        var seen = Set<String>()
        var items: [BarApp] = []
        for app in all {
            guard let id = app.bundleIdentifier, Visibility.selectable(id),
                  let url = app.bundleURL, url.pathExtension.lowercased() == "app",
                  seen.insert(id).inserted else { continue }
            items.append(BarApp(id: id, name: app.localizedName ?? id,
                                icon: app.icon ?? NSWorkspace.shared.icon(forFile: url.path),
                                pid: app.processIdentifier))
        }
        apps = items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func choose(_ id: String) {
        guard Visibility.selectable(id) else { return }
        if chosen.contains(id) { chosen.removeAll { $0 == id } }
        else { chosen.append(id) }
        prefs.set(chosen, forKey: "chosen")
        if state != .arranging { select(.collapsed) }
    }

    func stop() {
        observation?.invalidate()
        refresh?.cancel()
        press?.cancel()
        timer?.invalidate()
        timer = nil
        drawer.hide()
        FBRelease()
        bar?.remove()
        bar = nil
        key?.stop()
        key = nil
    }
    func refreshLogin() {
        trusted = FBTrusted()
        let status = SMAppService.mainApp.status
        login = status == .enabled || status == .requiresApproval
        loginApproval = status == .requiresApproval
    }

    func setLogin(_ enable: Bool) {
        loginError = nil
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginError = "登录项未更改。请将 FoldBar 放入「应用程序」后重试。\n" + error.localizedDescription
        }
        refreshLogin()
    }

    private func bindKey() { keyError = !(key?.bind(shortcut) ?? true) }

    func closeSettings() {
        if state == .arranging && !stoppedForError { select(.collapsed) }
    }

    func toggle(click: Bool = false) {
        if state == .collapsed && (active.isEmpty || stoppedForError) { arrange(); return }
        select(state.toggled, click: click)
    }
    func arrange() {
        if state == .arranging { if stoppedForError { settings?() } else { select(.collapsed) }; return }
        scan()
        select(.arranging)
        settings?()
    }

    private func select(_ next: Presentation, click: Bool = false) {
        press?.cancel()
        if next != .revealed { revealing = nil }
        if state == .arranging && next != .arranging {
            prefs.set(true, forKey: "completedSetupV2")
            stoppedForError = false
            problem = nil
        }
        state = next
        render(click: click)
        updateTimer(requireExit: next == .collapsed)
    }

    private func render(click: Bool = false) {
        guard let bar, !suspended else { return }
        drawer.hide()
        if state == .expanded && mode == .drawer {
            if let (screen, x) = bar.anchor(click: click), !active.isEmpty {
                drawer.show(active, screen: screen, x: x)
            } else { state = .collapsed }
        }
        bar.update(state, mode: mode)
        apply()
    }

    private func apply() {
        guard !suspended, !stoppedForError, bar != nil else { return }
        let ids = Visibility.allow(running: running, hidden: chosen, state: state, mode: mode, revealing: revealing)
        guard ids != lastAllowed else { return }
        lastAllowed = ids
        guard let ids else { FBRelease(); return }
        FBApply(ids) { [weak self] success in
            MainActor.assumeIsolated {
                if !success { self?.failed() }
            }
        }
    }

    private func failed() {
        FBRelease()
        lastAllowed = nil
        stoppedForError = true
        press?.cancel()
        state = .arranging
        drawer.hide()
        bar?.update(state, mode: mode)
        updateTimer()
        problem = "系统未能启用按应用收纳，已停止隐藏。点「完成整理」重试。"
        settings?()
    }

    private func reveal(_ app: BarApp) {
        revealing = app.id
        select(.revealed)
        guard direct, FBTrusted(), !stoppedForError else { return }
        let pid = app.pid
        press = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            guard self?.state == .revealed, self?.revealing == app.id,
                  NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == app.id else { return }
            // A press may time out after actually opening a menu. Never send it twice.
            _ = await Task.detached(priority: .userInitiated) { FBPressSingleExtra(pid) }.value
        }
    }

    func pause() {
        suspended = true
        press?.cancel()
        drawer.hide()
        if state != .arranging { state = .collapsed }
        lastAllowed = nil
        FBRelease()
        updateTimer()
    }

    func resume() {
        suspended = false
        scan()
        displaysChanged()
    }

    func displaysChanged() {
        guard bar != nil else { return }
        if state == .expanded && mode == .drawer || state == .revealed { select(.collapsed) }
        else { render(); updateTimer() }
    }
    private func updateTimer(requireExit: Bool = false) {
        timer?.invalidate()
        timer = nil
        clock.reset(requireExit: requireExit)
        guard bar != nil, !suspended, (state == .collapsed && hover) ||
                (state == .expanded && delay != 0) || state == .revealed else { return }
        let interval: Double = state == .collapsed ? 0.125 : 0.25
        let tick = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        tick.tolerance = interval * 0.2
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }

    private func poll() {
        let mouse = NSEvent.mouseLocation
        var inBar = false
        var hot = false
        for screen in NSScreen.screens {
            let rect = screen.frame
            guard mouse.x >= rect.minX, mouse.x < rect.maxX,
                  mouse.y <= rect.maxY,
                  mouse.y >= rect.maxY - max(screen.safeAreaInsets.top, NSStatusBar.system.thickness)
            else { continue }
            inBar = true
            hot = mouse.x >= (screen.auxiliaryTopRightArea?.minX ?? rect.midX)
            break
        }
        let busy = NSEvent.pressedMouseButtons != 0 || NSEvent.modifierFlags.contains(.command)
        if state == .collapsed && (active.isEmpty || stoppedForError) { return }
        let countdown = state == .revealed ? (delay == 0 ? 15 : max(delay, 10)) : delay
        if let next = clock.sample(now: ProcessInfo.processInfo.systemUptime, state: state,
                                   delay: countdown, hover: hover, inBar: inBar || drawer.holds(mouse), inHotArea: hot,
                                   busy: busy) { select(next) }
    }
}
