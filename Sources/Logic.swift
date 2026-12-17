import Foundation

enum LayoutMode: String { case drawer, inline }

enum Visibility {
    static let owner = "local.ryan.FoldBar"
    static func selectable(_ id: String) -> Bool {
        !id.isEmpty && id != owner && !id.hasPrefix("com.apple.")
    }
    static func allow(running: Set<String>, hidden: [String], state: Presentation,
                      mode: LayoutMode, revealing: String?) -> [String]? {
        if state == .arranging || (state == .expanded && mode == .inline) { return nil }
        var denied = running.intersection(hidden.filter { selectable($0) })
        if state == .revealed, let revealing { denied.remove(revealing) }
        guard !denied.isEmpty else { return nil }
        return running.subtracting(denied).union([owner, "com.apple.controlcenter",
            "com.apple.MenuBarAgent", "com.apple.systemuiserver", "com.apple.notificationcenterui"]).sorted()
    }
}

struct DrawerLayout {
    let frame: CGRect
    let tip: CGFloat
    init(screen: CGRect, barHeight: CGFloat, anchor: CGFloat, count: Int) {
        let width = min(max(80, screen.width - 16), max(62, 18 + CGFloat(count) * 42))
        let x = min(max(screen.minX + 8, (anchor - width / 2).rounded()), screen.maxX - width - 8)
        frame = CGRect(x: x, y: screen.maxY - barHeight - 63, width: width, height: 62)
        tip = min(width - 22, max(22, anchor - x))
    }
}

enum Presentation: Equatable {
    case collapsed, expanded, arranging, revealed
    var isOpen: Bool { self != .collapsed }
    var label: String {
        switch self {
        case .collapsed: "已收起"
        case .expanded: "已展开"
        case .arranging: "整理中"
        case .revealed: "临时显示"
        }
    }
    var action: String {
        switch self {
        case .collapsed: "展开图标"
        case .expanded, .revealed: "收起图标"
        case .arranging: "完成整理"
        }
    }
    var toggled: Self { isOpen ? .collapsed : .expanded }
}

/// A separate deterministic clock for pointer behaviour. Entering the bar or
/// dragging resets the entire countdown, including when a display wakes up.
struct PointerClock {
    private var hoverSince: TimeInterval?
    private var awaySince: TimeInterval?
    private var needsExit = false

    mutating func reset(requireExit: Bool = false) {
        hoverSince = nil
        awaySince = nil
        needsExit = requireExit
    }

    mutating func sample(now: TimeInterval, state: Presentation, delay: Int,
                         hover: Bool, inBar: Bool, inHotArea: Bool,
                         busy: Bool) -> Presentation? {
        if !inHotArea { needsExit = false }
        guard !busy, state != .arranging else {
            hoverSince = nil
            awaySince = nil
            return nil
        }
        if state == .collapsed {
            awaySince = nil
            guard hover && inHotArea && !needsExit else {
                hoverSince = nil
                return nil
            }
            let start = hoverSince ?? now
            hoverSince = start
            if now - start >= 0.5 { return .expanded }
        } else {
            hoverSince = nil
            guard !inBar && delay > 0 else {
                awaySince = nil
                return nil
            }
            let start = awaySince ?? now
            awaySince = start
            if now - start >= Double(delay) { return .collapsed }
        }
        return nil
    }
}

enum Shortcut: Int, CaseIterable, Identifiable {
    case controlOptionB, controlOptionM, controlOptionCommandB, controlOptionSpace, off
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .controlOptionB: "⌃ ⌥ B"
        case .controlOptionM: "⌃ ⌥ M"
        case .controlOptionCommandB: "⌃ ⌥ ⌘ B"
        case .controlOptionSpace: "⌃ ⌥ 空格"
        case .off: "关闭"
        }
    }
}
