import SwiftUI
import AppKit

struct BarApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage
    let pid: Int32
}

private struct Callout: Shape {
    let tip: CGFloat
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: 16, y: 8))
        p.addLine(to: CGPoint(x: tip - 10, y: 8))
        p.addCurve(to: CGPoint(x: tip, y: 1), control1: CGPoint(x: tip - 5, y: 8), control2: CGPoint(x: tip - 3, y: 1))
        p.addCurve(to: CGPoint(x: tip + 10, y: 8), control1: CGPoint(x: tip + 3, y: 1), control2: CGPoint(x: tip + 5, y: 8))
        p.addLine(to: CGPoint(x: w - 16, y: 8))
        p.addQuadCurve(to: CGPoint(x: w, y: 24), control: CGPoint(x: w, y: 8))
        p.addLine(to: CGPoint(x: w, y: h - 16))
        p.addQuadCurve(to: CGPoint(x: w - 16, y: h), control: CGPoint(x: w, y: h))
        p.addLine(to: CGPoint(x: 16, y: h))
        p.addQuadCurve(to: CGPoint(x: 0, y: h - 16), control: CGPoint(x: 0, y: h))
        p.addLine(to: CGPoint(x: 0, y: 24))
        p.addQuadCurve(to: CGPoint(x: 16, y: 8), control: CGPoint(x: 0, y: 8))
        p.closeSubpath()
        return p
    }
}

private struct DrawerView: View {
    let apps: [BarApp]
    let layout: DrawerLayout
    let choose: (BarApp) -> Void
    @State private var hovered: String?
    private var row: some View {
        HStack(spacing: 0) {
            ForEach(apps) { app in
                Button { choose(app) } label: {
                    Image(nsImage: app.icon).resizable().scaledToFit()
                        .frame(width: 29, height: 29)
                        .frame(width: 38, height: 38)
                        .background(Color.primary.opacity(hovered == app.id ? 0.11 : 0),
                                    in: RoundedRectangle(cornerRadius: 10))
                        .frame(width: 42, height: 42).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in hovered = inside ? app.id : nil }
                .help(app.name).accessibilityLabel(app.name)
            }
        }
    }

    var body: some View {
        Group {
            if CGFloat(apps.count) * 42 + 18 > layout.frame.width {
                ScrollView(.horizontal) { row }.frame(height: 46)
            } else { row }
        }
        .padding(.horizontal, 9).padding(.top, 8)
        .frame(width: layout.frame.width, height: layout.frame.height)
        .background(.regularMaterial, in: Callout(tip: layout.tip))
        .overlay(Callout(tip: layout.tip).stroke(.primary.opacity(0.14), lineWidth: 1))
    }
}

private final class DrawerHost: NSHostingView<DrawerView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class Drawer {
    private var panel: NSPanel?
    private var global: Any?
    private var local: Any?
    private var clickAnchor: NSPoint?
    var dismiss: (() -> Void)?
    var choose: ((BarApp) -> Void)?
    func holds(_ point: NSPoint) -> Bool {
        panel?.frame.insetBy(dx: -5, dy: -8).contains(point) ?? false
    }
    func hide() {
        if let global { NSEvent.removeMonitor(global) }
        if let local { NSEvent.removeMonitor(local) }
        global = nil
        local = nil
        panel?.orderOut(nil)
        panel = nil
    }

    func show(_ apps: [BarApp], screen: NSScreen, x: CGFloat) {
        hide()
        let height = max(screen.safeAreaInsets.top, NSStatusBar.system.thickness)
        let layout = DrawerLayout(screen: screen.frame, barHeight: height, anchor: x, count: apps.count)
        clickAnchor = NSPoint(x: x, y: screen.frame.maxY - height / 2)
        let view = DrawerView(apps: apps, layout: layout) { [weak self] app in self?.choose?(app) }
        let window = NSPanel(contentRect: layout.frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hidesOnDeactivate = false
        window.hasShadow = true
        window.level = .popUpMenu
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        window.acceptsMouseMovedEvents = true
        window.contentView = DrawerHost(rootView: view)
        window.setFrame(layout.frame, display: true)
        window.orderFrontRegardless()
        panel = window
        global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] _ in MainActor.assumeIsolated { self?.outside() }
        }
        local = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    MainActor.assumeIsolated { self?.dismiss?() }
                    return nil
                }
            } else {
                MainActor.assumeIsolated { self?.outside() }
            }
            return event
        }
    }

    private func outside() {
        let point = NSEvent.mouseLocation
        if let anchor = clickAnchor, abs(point.x - anchor.x) < 19, abs(point.y - anchor.y) < 19 { return }
        if panel?.frame.contains(point) == false { dismiss?() }
    }
}
