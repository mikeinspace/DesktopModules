import SwiftUI

/// A bed of pins, each pushed out from 0 to 1. `web/js/cards/pinart.js` works the same way.
struct PinBed {
    enum Shape: String, CaseIterable { case hand = "Hand", heart = "Heart", flat = "Flatten" }

    struct Pin {
        let x: Double, y: Double
        let shine: Double
        var out = 0.0
        var goal = 0.0
    }

    /// A rounded bar.
    private struct Bar {
        let ax: Double, ay: Double, bx: Double, by: Double
        let radius: Double

        /// How high it lifts a pin, from 0 to 1.
        func lift(_ x: Double, _ y: Double) -> Double {
            let u = bx - ax, v = by - ay
            let part: Double = ((x - ax) * u + (y - ay) * v) / (u * u + v * v)
            let along = max(0, min(1, part))
            let far = hypot(x - ax - u * along, y - ay - v * along) / radius
            return far < 1 ? (1 - far * far).squareRoot() : 0
        }
    }

    static let frame = CGRect(x: 18, y: 58, width: 312, height: 212)
    private static let across = 35, down = 25, apart = 8.3
    private static let fingers = [Bar(ax: 150, ay: 190, bx: 128, by: 128, radius: 10.5), Bar(ax: 168, ay: 184, bx: 160, by: 108, radius: 11),
                                  Bar(ax: 187, ay: 184, bx: 193, by: 106, radius: 11), Bar(ax: 204, ay: 192, bx: 224, by: 122, radius: 10.5),
                                  Bar(ax: 145, ay: 218, bx: 106, by: 180, radius: 12)]
    private static let palm = Bar(ax: 164, ay: 206, bx: 190, by: 206, radius: 31)
    private static let wrist = Bar(ax: 176, ay: 220, bx: 177, by: 262, radius: 25)

    private(set) var pins: [Pin]

    init(_ shape: Shape = .hand) {
        pins = (0..<Self.across * Self.down).map { index in
            let row = index / Self.across
            let shift: Double = row % 2 == 0 ? 0 : Self.apart / 2
            return Pin(x: 31 + Double(index % Self.across) * Self.apart + shift, y: 77 + Double(row) * Self.apart * 0.9,
                       shine: (Double(index) * 0.618).truncatingRemainder(dividingBy: 1))
        }
        press(shape)
        rest()
    }

    private static func lift(_ shape: Shape, _ x: Double, _ y: Double) -> Double {
        switch shape {
        case .flat: return 0
        case .hand:
            let finger = fingers.map { $0.lift(x, y) }.max() ?? 0
            return max(0.8 * finger, palm.lift(x, y), 0.9 * wrist.lift(x, y))
        case .heart:
            let a = (x - 181) / 66, b = (172 - y) / 62 + 0.12
            let ring: Double = a * a + b * b - 1
            let inside: Double = a * a * b * b * b - ring * ring * ring
            return inside > 0 ? min(1, 0.45 + 0.75 * min(1, inside * 1.2).squareRoot()) : 0
        }
    }

    mutating func press(_ shape: Shape) {
        for index in pins.indices { pins[index].goal = Self.lift(shape, pins[index].x, pins[index].y) }
    }

    /// Pushes a fingertip along a line. Pins only go further out. Returns how many moved.
    mutating func push(from start: CGPoint, to end: CGPoint) -> Int {
        let dx = Double(end.x - start.x), dy = Double(end.y - start.y)
        let steps = max(1, min(200, Int((hypot(dx, dy) / 5).rounded(.up))))
        var moved = 0
        for step in 1...steps {
            let part = Double(step) / Double(steps)
            let x = Double(start.x) + dx * part, y = Double(start.y) + dy * part
            for index in pins.indices {
                let far = hypot(pins[index].x - x, pins[index].y - y) / 19
                guard far < 1 else { continue }
                let out = 0.95 * (1 - far * far).squareRoot()
                if out > pins[index].goal + 0.03 {
                    pins[index].goal = out
                    moved += 1
                }
            }
        }
        return moved
    }

    /// False once every pin is where it should be.
    mutating func step(_ time: Double) -> Bool {
        var moving = false
        for index in pins.indices {
            let left = pins[index].goal - pins[index].out
            if abs(left) > 0.004 {
                pins[index].out += left * min(1, time * (left > 0 ? 22 : 9))
                moving = true
            } else {
                pins[index].out = pins[index].goal
            }
        }
        return moving
    }

    mutating func rest() { for index in pins.indices { pins[index].out = pins[index].goal } }
}

/// One bed of pins for the whole app.
@MainActor
final class PinArt: FidgetToy {
    static let shared = PinArt()
    private(set) var bed = PinBed()
    private var finger: CGPoint?

    func press(_ point: CGPoint) {
        guard PinBed.frame.contains(point) else { return }
        push(point)
    }

    func move(_ point: CGPoint) { if finger != nil { push(point) } }
    func lift() { finger = nil }

    private func push(_ point: CGPoint) {
        let moved = bed.push(from: finger ?? point, to: point)
        finger = point
        guard moved > 0 else { return }
        FidgetSound.pins.play(0.4 + Double(moved) / 12)
        wake()
    }

    func press(_ shape: PinBed.Shape) {
        bed.press(shape)
        FidgetSound.bed.play()
        wake()
    }

    override func advance(_ time: Double) -> Bool { bed.step(time) }
    override func settle() { bed.rest() }
}

struct PinArtCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var art = PinArt.shared

    var body: some View {
        FidgetScene(art, press: { _ in
            FidgetPress(active: interaction, down: { art.press($0) }, moved: { art.move($0) }, up: { art.lift() })
        }, draw: draw, controls: { fit in
            ForEach(Array(PinBed.Shape.allCases.enumerated()), id: \.offset) { index, shape in
                let flat: Bool = shape == .flat
                FidgetKey(title: shape.rawValue, back: flat ? 0x11141a : 0xdfe4ea, ink: flat ? 0xffffff : 0x1b1f24) { art.press(shape) }
                    .covering(CGRect(x: 342, y: 72 + 62 * CGFloat(index), width: 92, height: 48), fit)
            }
        })
        .help("Drag to push the pins out")
        .accessibilityElement(children: .contain)
    }

    /// Sixteen pin heads, from deep in the bed to nearest the light.
    private static let heads: [Image] = (0..<16).compactMap { index in
        guard let context = Bitmap.context(40, 40) else { return nil }
        let light: CGFloat = 0.34 + 0.66 * CGFloat(index) / 15
        let stops: [(CGFloat, CGFloat)] = [(0, 255), (0.28, 228), (0.62, 150), (0.9, 62), (1, 105)]
        let colors: [CGColor] = stops.map { stop in
            let gray: CGFloat = stop.1 * light / 255
            return CGColor(srgbRed: gray, green: min(1, gray * 1.01), blue: min(1, gray * 1.04), alpha: 1)
        }
        guard let steel = CGGradient(colorsSpace: Bitmap.space, colors: colors as CFArray, locations: stops.map { $0.0 }) else { return nil }
        context.addEllipse(in: CGRect(x: 4.8, y: 4.8, width: 30.4, height: 30.4))
        context.clip()
        context.drawRadialGradient(steel, startCenter: CGPoint(x: 14, y: 12), startRadius: 1, endCenter: CGPoint(x: 20, y: 20), endRadius: 17,
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return context.makeImage().map { Image(decorative: $0, scale: 1) }
    }

    private func draw(_ context: GraphicsContext) {
        let frame = Path(roundedRect: PinBed.frame, cornerRadius: 14)
        context.fill(frame, with: .color(CardArtwork.color(0x0b0d10)))
        let edge = Gradient(colors: [CardArtwork.color(0x7a838d), CardArtwork.color(0x3a4047), CardArtwork.color(0x5b636c)])
        context.stroke(frame, with: .linearGradient(edge, startPoint: PinBed.frame.origin, endPoint: CGPoint(x: PinBed.frame.minX, y: PinBed.frame.maxY)), lineWidth: 2)
        var bed = context
        bed.clip(to: frame)
        var holes = Path()
        for pin in art.bed.pins { holes.addEllipse(in: CGRect(x: pin.x - 3, y: pin.y - 3, width: 6, height: 6)) }
        bed.fill(holes, with: .color(.black))
        let heads = Self.heads.map { bed.resolve($0) }
        guard heads.count == 16 else { return }
        // The ones pushed furthest cover the rest.
        let order = art.bed.pins.sorted { $0.out == $1.out ? $0.y < $1.y : $0.out < $1.out }
        let dark = Color.black.opacity(0.55), steel = CardArtwork.color(0x8c959e), shine = CardArtwork.color(0xd9e0e6)
        for pin in order {
            let tip = CGPoint(x: pin.x - pin.out * 5, y: pin.y - pin.out * 12.5)
            if pin.out > 0.06 {
                bed.line(CGPoint(x: pin.x + 1.2, y: pin.y + 1), CGPoint(x: tip.x + 1.2, y: tip.y + 1), dark, 3.4)
                bed.line(CGPoint(x: pin.x, y: pin.y), tip, steel, 1.7)
                bed.line(CGPoint(x: pin.x - 0.5, y: pin.y), CGPoint(x: tip.x - 0.5, y: tip.y), shine, 0.6)
            }
            let size: CGFloat = 9.2 + pin.out * 1.3
            let head = max(0, min(15, Int((3 + pin.out * 11.5 + pin.shine * 1.2).rounded())))
            bed.draw(heads[head], in: CGRect(x: tip.x - size / 2, y: tip.y - size / 2, width: size, height: size))
        }
    }
}
