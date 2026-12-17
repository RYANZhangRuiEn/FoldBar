import AppKit

@MainActor
final class MenuBar: NSObject {
    var settings: (() -> Void)?
    var arrange: (() -> Void)?
    private let handle = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var lastClick: NSPoint?
    var clickedHandle: (() -> Void)?

    override init() {
        super.init()
        handle.autosaveName = "FoldBar.Handle"
        handle.behavior = []
        handle.isVisible = true
        if let button = handle.button {
            button.imagePosition = .imageOnly
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
        }
    }

    @objc private func clicked() {
        // An action forwarded by MenuBarAgent may look like a primary click.
        let modifiers = NSEvent.modifierFlags
        let event = NSApp.currentEvent?.type
        if modifiers.contains(.command) { return }
        if event == .rightMouseDown || event == .rightMouseUp ||
            NSEvent.pressedMouseButtons & 2 != 0 || modifiers.contains(.control) {
            settings?()
        } else if modifiers.contains(.option) {
            arrange?()
        } else {
            lastClick = NSEvent.mouseLocation
            clickedHandle?()
        }
    }

    func anchor(click: Bool) -> (NSScreen, CGFloat)? {
        let mouse = NSEvent.mouseLocation
        let position = click ? (lastClick ?? mouse) : mouse
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(position) }) ?? NSScreen.main else { return nil }
        // The remote menu bar can supply a zero or stale window frame.
        if let button = handle.button, let window = button.window {
            let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
            if frame.width > 0, frame.width < 70, frame.height > 0,
               screen.frame.contains(NSPoint(x: frame.midX, y: frame.midY)),
               abs(frame.maxY - screen.frame.maxY) < 6,
               !click || abs(position.x - frame.midX) <= 18 {
                return (screen, frame.midX)
            }
        }
        if let lastClick, screen.frame.contains(lastClick) { return (screen, lastClick.x) }
        return (screen, screen.frame.maxX - min(280, screen.frame.width / 4))
    }

    func update(_ state: Presentation, mode: LayoutMode) {
        let label = "折栏 · " + state.action
        let name = state == .expanded && mode == .drawer ? "chevron.down" :
            (state.isOpen ? "chevron.right" : "chevron.left")
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: label)
        let configured = symbol?.withSymbolConfiguration(.init(pointSize: 13, weight: .bold)) ?? symbol
        // Keep the same image canvas for all three directions.
        let image = NSImage(size: NSSize(width: 14, height: 16), flipped: false) { box in
            if let configured {
                let size = configured.size
                configured.draw(at: NSPoint(x: (box.width - size.width) / 2, y: (box.height - size.height) / 2),
                                from: .zero, operation: .sourceOver, fraction: 1)
            }
            return true
        }
        image.isTemplate = true
        handle.button?.image = image
        handle.button?.setAccessibilityLabel(label)
        handle.button?.toolTip = label + "  ·  右键打开设置  ·  ⌥ 点按整理"
    }

    func remove() { NSStatusBar.system.removeStatusItem(handle) }
}
