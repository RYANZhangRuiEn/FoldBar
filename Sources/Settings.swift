import SwiftUI
import ServiceManagement

struct Settings: View {
    @ObservedObject var model: Model
    @Environment(\.colorScheme) var scheme
    private var ink: Color { scheme == .light ? Color(hex: 0x116b72) : Color(hex: 0x82dcd4) }
    private var panel: Color { scheme == .light ? .white : Color(hex: 0x343637) }
    private var background: Color { scheme == .light ? Color(hex: 0xf2f5f5) : Color(hex: 0x222425) }

    @State private var query = ""
    private var visibleApps: [BarApp] {
        model.apps.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) ||
            $0.id.localizedCaseInsensitiveContains(query) }
    }

    private var demonstration: some View {
        HStack(spacing: 13) {
            Text("布局示意").font(.system(size:11,weight:.medium)).opacity(0.78)
            Spacer(minLength: 6)
            if model.state == .arranging || (model.mode == .inline && model.state.isOpen) {
                Image(systemName: "cloud.fill")
                Image(systemName: "paperplane.fill")
                Image(systemName: "bubble.left.and.bubble.right.fill")
            }
            Image(systemName: model.state == .expanded && model.mode == .drawer ? "chevron.down" :
                  (model.state.isOpen ? "chevron.right" : "chevron.left"))
                .font(.system(size:13, weight:.heavy))
                .frame(width:25,height:23)
                .background(.white.opacity(0.18), in:RoundedRectangle(cornerRadius:7))
            Image(systemName:"headphones")
            Image(systemName:"wifi")
            Image(systemName:"battery.100percent")
            Text("9:41").font(.system(size:13, weight:.semibold, design:.rounded))
        }
        .font(.system(size:14, weight:.medium))
        .foregroundStyle(.white)
        .padding(.horizontal,14).frame(height:41)
        .background(Color(hex:0x0a2939,alpha:0.55), in:RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(.white.opacity(0.21),lineWidth:0.8))
        .animation(.easeInOut(duration:0.2),value:model.state)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("菜单栏布局示意，" + model.state.label)
    }

    private var header: some View {
        VStack(spacing:18) {
            HStack(spacing:9) {
                Text("折栏").font(.system(size:26,weight:.semibold))
                Text("FoldBar").font(.system(size:17,weight:.medium,design:.rounded)).opacity(0.82)
                    .padding(.top,4)
                Spacer()
                Button { model.toggle() } label: {
                    HStack(spacing:5) {
                        Image(systemName: model.state == .arranging ? "checkmark" :
                                (model.state.isOpen ? "chevron.right" : "chevron.left"))
                            .font(.system(size:12,weight:.bold))
                        Text(model.state.action).font(.system(size:13,weight:.semibold))
                    }.padding(.horizontal,14).frame(height:32)
                        .background(Color(hex:0xf3fffc), in:Capsule())
                        .foregroundStyle(Color(hex:0x12474e))
                }.buttonStyle(.plain)
            }
            .foregroundStyle(.white)
            demonstration
        }
        .padding(.horizontal,22).padding(.top,39).padding(.bottom,17)
        .background(Lake())
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("选择要收纳的应用").font(.headline)
                Spacer()
                Text("已选 \(model.chosen.count) 个").foregroundStyle(.secondary)
                Button("刷新") { model.scan() }
            }
            Text("整理时显示全部图标。按想要的顺序勾选有菜单栏图标的应用，同一应用一起收纳。")
                .font(.caption).foregroundStyle(.secondary)
            TextField("搜索正在运行的第三方应用", text: $query).textFieldStyle(.roundedBorder)
            ScrollView {
                LazyVStack(spacing: 0) {
                    if query.isEmpty {
                        ForEach(model.chosen, id: \.self) { id in
                            if !model.apps.contains(where: { $0.id == id }) {
                                HStack {
                                    Text(id).lineLimit(1)
                                    Spacer()
                                    Text("未运行").foregroundStyle(.secondary)
                                    Button("移除") { model.choose(id) }
                                }.padding(6)
                            }
                        }
                    }
                    ForEach(visibleApps) { app in
                        Button { model.choose(app.id) } label: {
                            HStack(spacing: 10) {
                                Image(nsImage: app.icon).resizable().frame(width: 27, height: 27)
                                Text(app.name).lineLimit(1)
                                Spacer()
                                if let index = model.chosen.firstIndex(of: app.id) {
                                    Text("第 \(index + 1) 位").font(.caption).foregroundStyle(ink)
                                }
                                Image(systemName: model.chosen.contains(app.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 17)).foregroundStyle(model.chosen.contains(app.id) ? ink : Color.secondary)
                            }.padding(.horizontal, 11).frame(height: 39).contentShape(Rectangle())
                        }.buttonStyle(.plain).help(app.id)
                    }
                    if visibleApps.isEmpty { Text("没有匹配的运行中应用").foregroundStyle(.secondary).padding() }
                }.padding(5)
            }.frame(height: 247).background(panel, in: RoundedRectangle(cornerRadius: 13))
            Text("使用 macOS 27 非公开接口。若其他图标受影响，按 ⌥ 点箭头恢复全部显示。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var guide: some View {
        HStack(spacing: 8) {
            Image(systemName: "tray").foregroundStyle(ink)
            Text("收纳中 · \(model.active.count) 个应用").font(.headline)
            ForEach(Array(model.active.prefix(6))) { app in
                Image(nsImage: app.icon).resizable().frame(width: 22, height: 22).help(app.name)
            }
            Spacer()
            Button("整理图标") { query = ""; model.arrange() }
        }.frame(height: 30)
    }

    private func row<C: View>(_ icon:String, _ title:String, _ note:String? = nil,
                              @ViewBuilder content: () -> C) -> some View {
        HStack(spacing:11) {
            Image(systemName:icon).font(.system(size:15, weight:.medium))
                .frame(width:20).foregroundStyle(ink).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:2) {
                Text(title).font(.system(size:13))
                if let note { Text(note).font(.system(size:11)).foregroundStyle(.secondary) }
            }
            Spacer(minLength:8)
            content().labelsHidden().accessibilityLabel(title)
        }.frame(minHeight:note == nil ? 42 : 51)
    }

    private func group<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing:0) { content() }
            .padding(.horizontal,14)
            .background(panel,in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Color.primary.opacity(0.08),lineWidth:0.7))
    }
    private var line: some View { Divider().padding(.leading,31).opacity(0.62) }

    private var behavior: some View {
        group {
            row("timer","自动收起","离开菜单栏和浮栏后开始计时") {
                Picker("自动收起",selection:$model.delay) {
                    ForEach(Model.delays,id:\.self) { n in
                        Text(n == 0 ? "从不" : "\(n) 秒后").tag(n)
                    }
                }.frame(width:119)
            }
            line
            row("cursorarrow.motionlines","悬停展开","在菜单栏右半侧停留半秒") {
                Toggle("悬停展开",isOn:$model.hover)
            }
            line
            row("keyboard","全局快捷键",model.keyError ? "注册失败，请换一组组合键" : nil) {
                Picker("全局快捷键",selection:$model.shortcut) {
                    ForEach(Shortcut.allCases) { key in Text(key.title).tag(key) }
                }.frame(width:119)
            }
        }
    }
    private var presentation: some View {
        group {
            row("rectangle.topthird.inset.filled", "点按箭头时") {
                Picker("展示方式", selection: $model.mode) {
                    Text("下方浮栏").tag(LayoutMode.drawer)
                    Text("原位展开").tag(LayoutMode.inline)
                }.pickerStyle(.segmented).frame(width: 203)
            }
            if model.mode == .drawer {
                line
                row("menubar.arrow.up.rectangle", "直接打开菜单",
                    model.direct ? (model.trusted ? "仅在应用有单个菜单时尝试直接打开" : "请在「隐私与安全性 → 辅助功能」中允许折栏") :
                    "点浮栏中的应用图标，临时显示其原菜单栏图标") {
                    Toggle("直接打开菜单", isOn: $model.direct)
                }
            }
        }
    }
    private var preferences: some View {
        group {
            row("arrow.right.to.line","启动时收起") {
                Toggle("启动时收起",isOn:$model.collapseAtStart)
            }
            line
            row("power","登录时启动") {
                if model.loginApproval {
                    Button("前往系统设置批准") { SMAppService.openSystemSettingsLoginItems() }
                }
                Toggle("登录时启动",isOn:Binding(get:{model.login},set:model.setLogin))
            }
        }
    }

    var body: some View {
        VStack(spacing:0) {
            header
            VStack(spacing:13) {
                if let problem = model.problem { Text(problem).font(.caption).foregroundStyle(.orange) }
                if model.state == .arranging {
                    picker
                    presentation
                } else {
                    guide.padding(.horizontal, 3)
                    presentation
                    behavior
                    preferences
                }
                if let error = model.loginError {
                    Text(error).font(.caption).foregroundStyle(.red)
                        .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                }
                HStack(spacing:5) {
                    Text("FoldBar  1.2").font(.system(size:11, weight:.medium,design:.rounded))
                    Text("·  仅在本机运行").font(.system(size:11))
                    Spacer()
                    Button("退出折栏") { NSApp.terminate(nil) }
                        .buttonStyle(.plain).font(.system(size:12))
                        .help("退出并恢复系统原有的菜单栏布局")
                }.foregroundStyle(.secondary).padding(.horizontal,4)
            }.padding(.horizontal,20).padding(.top,15).padding(.bottom,15)
        }
        .toggleStyle(BarSwitch())
        .tint(ink)
        .frame(width:530)
        .fixedSize(horizontal:true,vertical:true)
        .background(background.ignoresSafeArea())
    }
}

private struct BarSwitch: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? Color(hex:0x137e7c) :
                    Color(hex:scheme == .light ? 0xc6cbcd : 0x66696b))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(Color.white)
                        .shadow(color:.black.opacity(0.16),radius:1,y:1)
                        .padding(2)
                }
                .frame(width:36,height:21)
                .animation(reduceMotion ? nil : .easeInOut(duration:0.14),value:configuration.isOn)
                .frame(width:40,height:28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn:configuration.$isOn) { configuration.label }.toggleStyle(.switch)
        }
    }
}
