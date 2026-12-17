import Foundation

@main struct Checks {
    @MainActor static func main() {
        var count = 0
        func expect(_ result: Bool, _ name: String) {
            if !result { fatalError(name) }
            count += 1
        }
        let all: Set<String> = ["com.apple.weather", "a", "b", "c"]
        let hidden = ["a", "b", "absent", "com.apple.weather", Visibility.owner]
        func allow(_ state: Presentation, _ mode: LayoutMode, reveal: String? = nil) -> [String]? {
            Visibility.allow(running: all, hidden: hidden, state: state, mode: mode, revealing: reveal)
        }
        let closed = allow(.collapsed, .drawer) ?? []
        expect(closed.contains("c") && closed.contains(Visibility.owner), "keep arrow and neighbours")
        expect(closed.contains("com.apple.weather"), "protect system items")
        expect(!closed.contains("a") && !closed.contains("b"), "hide selected bundles")
        expect(allow(.expanded, .drawer) == closed, "opening drawer leaves menu bar alone")
        expect(allow(.collapsed, .inline) == closed, "hide identically across modes")
        expect(allow(.expanded, .inline) == nil, "no constraint on inline expansion")
        expect(allow(.arranging, .drawer) == nil, "unrestricted while arranging")
        let temporarily = allow(.revealed, .drawer, reveal: "a") ?? []
        expect(temporarily.contains("a") && !temporarily.contains("b"), "show only the chosen app")
        expect(Visibility.allow(running: all, hidden: ["missing"], state: .collapsed,
                                mode: .drawer, revealing: nil) == nil, "no unnecessary restriction")
        for x0 in [-1920, 0, 1920] {
            for w in [768, 1512, 1920, 3840] {
                let screen = CGRect(x: x0, y: -300, width: w, height: 900)
                for anchor in [screen.minX+10, screen.midX, screen.maxX-6] {
                    for count in [1, 4, 9, 100] {
                        let d = DrawerLayout(screen: screen, barHeight: 32, anchor: anchor, count: count)
                        expect(screen.contains(d.frame), "stay on screen")
                        expect(d.frame.maxY == screen.maxY-33, "below menu bar")
                        expect(d.tip >= 22 && d.tip <= d.frame.width-22, "keep tip off corners")
                        if anchor == screen.midX { expect(d.frame.minX + d.tip == anchor, "aligned tip") }
                    }
                }
            }
        }
        var clock = PointerClock()
        func t(_ time: Double,_ state:Presentation,bar: Bool=false,hot:Bool=false,busy:Bool=false,
               delay:Int=10,hover:Bool=true) -> Presentation? {
            clock.sample(now:time,state:state,delay:delay,hover:hover,inBar:bar,inHotArea:hot,busy:busy)
        }
        expect(t(0,.expanded)==nil, "start timer")
        expect(t(9,.expanded)==nil, "too early")
        expect(t(10,.expanded,bar:true)==nil, "pause inside menu")
        expect(t(11,.expanded)==nil, "left bar")
        expect(t(20,.expanded,busy:true)==nil, "dragging")
        expect(t(21,.expanded)==nil, "restart")
        expect(t(31,.expanded) == .collapsed, "timeout")
        clock.reset(requireExit:true)
        expect(t(32,.collapsed,bar:true,hot:true)==nil, "manual collapse")
        expect(t(33,.collapsed,bar:true,hot:true)==nil, "ignore hover until exit")
        expect(t(34,.collapsed)==nil, "move away")
        expect(t(35,.collapsed,bar:true,hot:true)==nil, "begin hover")
        expect(t(35.49,.collapsed,bar:true,hot:true)==nil, "dwell threshold")
        expect(t(35.5,.collapsed,bar:true,hot:true) == .expanded, "hover expand")
        clock.reset()
        expect(t(36,.expanded,delay:0)==nil && t(100,.expanded,delay:0)==nil, "manual hold")
        expect(t(101,.arranging)==nil && t(200,.arranging)==nil, "setup hold")
        expect(t(201,.collapsed,bar:true,hot:true,hover:false)==nil, "hover disabled")
        expect(Presentation.arranging.toggled == .collapsed, "finish setup")
        expect(Presentation.expanded.toggled == .collapsed, "close")
        expect(Presentation.collapsed.toggled == .expanded, "open")
        let suite = "local.FoldBar.Test." + UUID().uuidString
        let prefs = UserDefaults(suiteName:suite)!
        defer { prefs.removePersistentDomain(forName:suite) }
        prefs.set(true, forKey: "completedSetupV1")
        prefs.set(true, forKey: "deep")
        prefs.set(true, forKey: "compact")
        prefs.set(30, forKey: "delay")
        let model = Model(defaults: prefs)
        expect(model.state == .arranging && model.chosen.isEmpty, "one-time migration")
        expect(model.mode == .drawer && !model.direct && model.delay == 30, "defaults")
        model.choose("c")
        model.choose("b")
        model.choose("c")
        model.choose("a")
        model.choose(Visibility.owner)
        model.mode = .inline
        model.toggle()
        let restored = Model(defaults: prefs)
        expect(restored.mode == .inline && restored.chosen == ["b", "a"], "ordered selection")
        expect(restored.state == .collapsed, "startup")
        print("\(count) checks passed")
        if !FBAvailable() {
            print("此系统未提供可识别的菜单栏接口，已取消安装。")
            exit(3)
        }
    }
}
