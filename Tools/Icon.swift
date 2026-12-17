import SwiftUI

@main struct IconTool {
    static func block(_ type: String, bytes: Data) -> Data {
        var result = Data(type.utf8)
        var length = UInt32(bytes.count + 8).bigEndian
        withUnsafeBytes(of: &length) { result.append(contentsOf:$0) }
        result.append(bytes)
        return result
    }

    @MainActor static func main() throws {
        _ = NSApplication.shared
        let file = URL(fileURLWithPath:CommandLine.arguments[1])
        let types = ["icp4","ic11","icp5","ic12","ic07","ic13","ic08","ic14","ic09","ic10"]
        var content = Data()
        var index = 0
        for size in [16,32,128,256,512] {
            for scale in 1...2 {
                let view = FoldLogo().frame(width: CGFloat(size),height: CGFloat(size))
                let renderer = ImageRenderer(content: view)
                renderer.scale = CGFloat(scale)
                guard let im = renderer.cgImage,
                      let data = NSBitmapImageRep(cgImage:im).representation(using:.png,properties:[:])
                else { fatalError("Cannot render the application icon") }
                content.append(block(types[index], bytes:data))
                index += 1
            }
        }
        try block("icns",bytes:content).write(to:file)
        guard let image = NSImage(contentsOf:file), image.isValid else { fatalError("Invalid icon") }
    }
}
