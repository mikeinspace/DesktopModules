import AppKit

extension ModuleTheme {
    var usesSlabTexture: Bool { self == .walnut || self == .verdeAlpi || self == .leather }

    var headerTexture: NSImage? { Self.textures[self] }

    private static let textures: [ModuleTheme: NSImage] = {
        let size = CGSize(width: 180, height: 38)
        func color(_ hex: UInt32, _ alpha: CGFloat) -> NSColor {
            ModuleBackground.Color(hex: hex).appKitColor.withAlphaComponent(alpha)
        }
        func tile(_ drawing: @escaping (CGRect) -> Void) -> NSImage {
            NSImage(size: size, flipped: false) { bounds in drawing(bounds); return true }
        }
        let shell = tile { bounds in
            NSGradient(colors: [color(0x3d9b93,0.6),color(0xa4dfc4,0.45),color(0x947cad,0.60),
                                color(0x568aa3,0.55),color(0x3d9b93,0.6)])?.draw(in: bounds, angle: 0)
        }
        let agar = tile { _ in
            for (x,y,r,hex) in [(24,30,16,0x9caa38),(52,16,5,0xd77564),(61,10,3,0xc95766),
                                 (126,1,17,0xef806e),(141,14,6,0xd79568),(160,33,9,0xa6a343)] {
                let rect = CGRect(x:x-r,y:y-r,width:r*2,height:r*2)
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(ovalIn:rect).addClip()
                NSGradient(starting:color(UInt32(hex),0.52),ending:color(UInt32(hex),0.04))?
                    .draw(in:rect,relativeCenterPosition:NSPoint(x:-0.18,y:0.16))
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        var textures: [ModuleTheme: NSImage] = [.abalone:shell,.petriDish:agar]
        for (theme, resource) in [(ModuleTheme.walnut, "Walnut"), (.verdeAlpi, "VerdeAlpi"), (.leather, "Leather")] {
            if let url = Bundle.main.url(forResource: resource, withExtension: "png") {
                textures[theme] = NSImage(contentsOf: url)
            }
        }
        return textures
    }()
}
