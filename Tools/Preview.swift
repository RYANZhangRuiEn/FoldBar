import SwiftUI

@main struct Preview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let name = "FoldBar.preview." + UUID().uuidString
        let prefs = UserDefaults(suiteName:name)!
        defer { prefs.removePersistentDomain(forName:name) }
        let model = Model(defaults:prefs)
        for (n, scheme) in [ColorScheme.light,.dark,.light].enumerated() {
            if n == 1 { model.mode = .inline; model.hover = true }
            if n == 2 { model.toggle() }
            let view = Settings(model:model).environment(\.colorScheme,scheme)
                .environment(\.locale,Locale(identifier:"zh_CN"))
            let renderer = ImageRenderer(content:view)
            renderer.scale = 2
            if let im = renderer.cgImage,
               let data = NSBitmapImageRep(cgImage:im).representation(using:.png,properties:[:]) {
                print(im.width,im.height)
                try data.write(to:URL(fileURLWithPath: CommandLine.arguments[1] + "/ui\(n).png"))
            }
        }
    }
}
