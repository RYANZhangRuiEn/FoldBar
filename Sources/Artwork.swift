import SwiftUI

extension Color {
    init(hex: Int, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255,
                  blue: Double(hex & 255) / 255, opacity: alpha)
    }
}

/// Drawn in logical coordinates so every scale gets a crisp landscape.
struct Lake: View {
    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            let w = size.width, h = size.height
            ctx.fill(Path(rect), with: .linearGradient(
                Gradient(colors: [Color(hex: 0x11394b), Color(hex: 0x347883), Color(hex: 0xb2d4c4)]),
                startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0.05*w, y: h * 0.95)))
            let sun = CGPoint(x: 0.60*w, y: 0.37*h)
            ctx.fill(Path(rect), with: .radialGradient(
                Gradient(colors: [Color(hex: 0xffdca3, alpha: 0.57), .clear]),
                center: sun, startRadius: 0, endRadius: 116))
            ctx.fill(Path(ellipseIn: CGRect(x:sun.x-16,y:sun.y-16,width:32,height:32)),
                     with:.color(Color(hex: 0xffedc0)))
            // Each ridge follows its own peaks. Add fine irregularities only
            // along its upper edge, keeping the silhouette quiet at small size.
            func mountain(_ knots: [CGFloat], _ ink: Int, _ base: Int, _ seed: CGFloat) {
                var shape = Path()
                shape.move(to: CGPoint(x: 0, y: h))
                for x in 0...Int(w) {
                    let px = CGFloat(x)
                    let f = px / w * CGFloat(knots.count - 1)
                    let i = min(Int(f), knots.count - 2)
                    let t = f - CGFloat(i)
                    let y = h * ((1 - t) * knots[i] + t * knots[i + 1])
                    let noise = 1.5 * sin(px * 0.15 + seed) + 0.85 * sin(px * 0.36 - seed)
                    let fine = sin(px * 2.47 + seed) * 0.58 + sin(px * 0.8) * 0.45
                    shape.addLine(to: CGPoint(x:px, y:y + noise + fine))
                }
                shape.addLine(to: CGPoint(x:w, y:h))
                shape.closeSubpath()
                ctx.fill(shape, with: .linearGradient(
                    Gradient(colors: [Color(hex:ink), Color(hex:base)]),
                    startPoint: CGPoint(x:0,y:0.32*h), endPoint: CGPoint(x:0,y:h)))
            }
            mountain([0.39,0.42,0.5,0.42,0.49,0.33,0.43,0.39,0.48,0.53,0.45,0.41,0.29,0.35,0.30,0.44],
                     0x51858c, 0xc5d7bf, 7)
            mountain([0.23,0.34,0.38,0.51,0.46,0.55,0.49,0.58,0.64,0.52,0.5,0.44,0.38],
                     0x225664, 0x76afa7, 2)
            mountain([0.41,0.5,0.58,0.63,0.55,0.61,0.66,0.72,0.65,0.56,0.53,0.49,0.32,0.28],
                     0x164551, 0x39777e, 6)
            mountain([0.51,0.56,0.69,0.71,0.76,0.87,0.79,0.74,0.68,0.61,0.53],
                     0x103644, 0x154752, 3)
            for (x,y,k) in [(0.47,0.235,1.0),(0.49,0.20,0.72),(0.432,0.26,0.58)] {
                var bird = Path()
                bird.move(to:CGPoint(x:w*x-5*k,y:h*y-2*k))
                bird.addQuadCurve(to:CGPoint(x:w*x,y:h*y), control:CGPoint(x:w*x-2*k,y:h*y-2.4*k))
                bird.addQuadCurve(to:CGPoint(x:w*x+5*k,y:h*y-3*k), control:CGPoint(x:w*x+1*k,y:h*y-2.4*k))
                ctx.stroke(bird, with:.color(Color(hex:0x123943)), lineWidth: 1)
            }
        }.accessibilityHidden(true)
    }
}

struct FoldLogo: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width/1024, y: size.height/1024)
            let box = CGRect(x:100,y:100,width:824,height:824)
            let tile = Path(roundedRect:box,cornerRadius:188,style:.continuous)
            ctx.drawLayer { layer in
                layer.addFilter(.shadow(color:.black.opacity(0.27), radius:18, x:0,y:14))
                layer.fill(tile, with:.color(Color(hex:0x103743)))
            }
            ctx.fill(tile, with:.linearGradient(
                Gradient(colors:[Color(hex:0x459d9a),Color(hex:0x1a626f),Color(hex:0x0a273b)]),
                startPoint:CGPoint(x:255,y:75), endPoint:CGPoint(x:744,y:932)))
            ctx.stroke(tile, with:.color(.white.opacity(0.32)), lineWidth:5)
            func band(_ points: [CGPoint], _ a: Int, _ b: Int) {
                var p = Path()
                p.move(to:points[0])
                for v in points.dropFirst() { p.addLine(to:v) }
                p.closeSubpath()
                ctx.fill(p, with:.linearGradient(Gradient(colors:[Color(hex:a),Color(hex:b)]),
                    startPoint:points[0],endPoint:points[2]))
            }
            band([.init(x:192,y:541),.init(x:377,y:293),.init(x:474,y:424),.init(x:289,y:672)],0xffda86,0xfff6cf)
            band([.init(x:377,y:293),.init(x:610,y:605),.init(x:513,y:735),.init(x:280,y:423)],0xdffff1,0x51b6b6)
            band([.init(x:513,y:735),.init(x:416,y:605),.init(x:666,y:270),.init(x:763,y:400)],0x6ccfca,0xffffff)
            band([.init(x:666,y:270),.init(x:832,y:492),.init(x:735,y:622),.init(x:569,y:400)],0x9be6da,0x2b91a0)
        }
    }
}
