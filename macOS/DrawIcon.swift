import AppKit

let size = 1024
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

func rounded(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), xRadius: radius, yRadius: radius)
}

let background = rounded(105, 105, 814, 814, 181)
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
shadow.shadowOffset = CGSize(width: 0, height: -17)
shadow.shadowBlurRadius = 34
NSGraphicsContext.saveGraphicsState()
shadow.set()
NSColor(calibratedRed: 0.17, green: 0.13, blue: 0.38, alpha: 1).setFill()
background.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(starting: NSColor(calibratedRed: 0.32, green: 0.26, blue: 0.65, alpha: 1),
           ending: NSColor(calibratedRed: 0.13, green: 0.12, blue: 0.30, alpha: 1))!
    .draw(in: background, angle: -60)

NSColor.white.withAlphaComponent(0.20).setStroke()
background.lineWidth = 4
background.stroke()

for (x, y, opacity): (CGFloat, CGFloat, CGFloat) in
    [(258, 533, 0.87), (533, 533, 0.29), (258, 258, 0.29), (533, 258, 0.60)] {
    NSColor(calibratedRed: 0.82, green: 0.81, blue: 1, alpha: opacity).setFill()
    rounded(x, y, 233, 233, 52).fill()
}
let ink = NSColor(calibratedRed: 0.27, green: 0.21, blue: 0.56, alpha: 1)
ink.setFill()
rounded(313, 675, 55, 23, 8).fill()
rounded(310, 605, 127, 81, 15).fill()
NSColor.white.withAlphaComponent(0.50).setFill()
rounded(594, 361, 108, 10, 5).fill()
rounded(594, 331, 74, 10, 5).fill()

NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
