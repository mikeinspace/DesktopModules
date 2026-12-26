import SwiftUI

enum LavaWax: String, CaseIterable {
    case tangerine = "Tangerine", raspberry = "Raspberry", lime = "Lime", lagoon = "Lagoon", pearl = "Pearl"

    /// The liquid at the top and bottom.
    var liquid: (UInt32, UInt32) {
        switch self {
        case .tangerine: (0x3a0a2e, 0xa3243b)
        case .raspberry: (0x1c0f4f, 0x6a2a9c)
        case .lime: (0x04263f, 0x0b6f86)
        case .lagoon: (0x0a1140, 0x2b3fae)
        case .pearl: (0x2b1406, 0x9a5a16)
        }
    }

    /// The wax in shade and in the light of the bulb.
    var tones: (dark: UInt32, light: UInt32) {
        switch self {
        case .tangerine: (0xd62c18, 0xffc44a)
        case .raspberry: (0xc4146e, 0xff96be)
        case .lime: (0x34961e, 0xd6ff60)
        case .lagoon: (0x0e78be, 0x8cf6ff)
        case .pearl: (0xd6b28c, 0xfffae8)
        }
    }
}

struct LavaLamp {
    struct Blob: Equatable {
        var x: Double, y: Double
        let radius: Double
        var vx = 0.0, vy: Double
        var heat: Double
    }

    static let width = 224.0, height = 113.0
    static let size = CGSize(width: width, height: height)
    private static let grain = 1.5
    static let columns = 336, rows = 170
    private(set) var blobs: [Blob]
    private(set) var held: Int?
    private var finger = CGPoint.zero

    init() {
        let start: [(Double, Double, Double)] = [
            (38, 78, 17), (70, 40, 13), (97, 92, 20), (122, 56, 16), (150, 84, 14),
            (176, 45, 19), (202, 88, 13), (58, 98, 12), (140, 26, 9), (20, 48, 9)
        ]
        blobs = start.map { Blob(x: $0.0, y: $0.1, radius: $0.2, vy: .random(in: -4...4), heat: .random(in: 0.2...0.8)) }
    }

    mutating func grab(_ point: CGPoint) {
        func distance(_ blob: Blob) -> Double { hypot(blob.x - Double(point.x), blob.y - Double(point.y)) }
        held = blobs.indices.min { distance(blobs[$0]) < distance(blobs[$1]) }
        finger = point
    }

    mutating func pull(to point: CGPoint) { finger = point }
    mutating func letGo() { held = nil }

    /// Wax warms at the bottom, rises, cools and sinks.
    mutating func advance(_ time: Double) {
        guard time > 0 else { return }
        let width = Self.width, height = Self.height
        let pointer = (x: Double(finger.x), y: Double(finger.y))
        for index in blobs.indices {
            var blob = blobs[index]
            let grabbed: Bool = index == held
            let depth = blob.y / height
            let warming: Double = depth > 0.75 ? 0.34 : depth < 0.3 ? -0.3 : -0.02
            blob.heat = min(1, max(0, blob.heat + warming * time * (14 / blob.radius)))
            blob.vy += (0.5 - blob.heat) * 26 * time
            blob.vx += sin(blob.y / 19 + blob.radius) * 1.6 * time
            if grabbed {
                blob.vx += (pointer.x - blob.x) * 40 * time
                blob.vy += (pointer.y - blob.y) * 40 * time
            }
            for other in blobs.indices where other != index {
                let dx = blob.x - blobs[other].x, dy = blob.y - blobs[other].y
                let far = max(0.001, hypot(dx, dy)), near = (blob.radius + blobs[other].radius) * 0.8
                guard far < near else { continue }
                let push = (near - far) * 1.5 * time
                blob.vx += dx / far * push
                blob.vy += dy / far * push
            }
            let slow = exp(-(grabbed ? 6 : 0.9) * time)
            blob.vx *= slow
            blob.vy *= slow
            blob.x += blob.vx * time
            blob.y += blob.vy * time
            let edge = blob.radius * 0.8
            if blob.x < edge { blob.x = edge; blob.vx = abs(blob.vx) * 0.4 }
            if blob.x > width - edge { blob.x = width - edge; blob.vx = -abs(blob.vx) * 0.4 }
            if blob.y < edge { blob.y = edge; blob.vy *= -0.2 }
            if blob.y > height - 2 { blob.y = height - 2; blob.vy *= -0.2 }
            blobs[index] = blob
        }
    }

    /// Blobs that come close add up, so their edges flow into one.
    func picture(_ wax: LavaWax) -> CGImage? {
        let columns = Self.columns, rows = Self.rows, grain = Self.grain
        var field = [Float](repeating: 0, count: columns * rows)
        field.withUnsafeMutableBufferPointer { field in
            for blob in blobs {
                // Rising wax stretches a little.
                let tall = 1 + min(0.25, abs(blob.vy) / 60)
                let cx = Float(blob.x * grain), cy = Float(blob.y * grain)
                let reach = blob.radius * grain / 0.54
                let rx = Float(reach / tall), ry = Float(reach * tall)
                let top = max(0, Int((cy - ry).rounded(.up))), bottom = min(rows, Int(cy + ry))
                let left = max(0, Int((cx - rx).rounded(.up))), right = min(columns, Int(cx + rx))
                guard top < bottom, left < right else { continue }
                for row in top..<bottom {
                    let v = (Float(row) - cy) / ry
                    let rest = 1 - v * v
                    for column in left..<right {
                        let h = (Float(column) - cx) / rx
                        let depth = rest - h * h
                        if depth > 0 { field[row * columns + column] += depth * depth }
                    }
                }
            }
        }
        func parts(_ hex: UInt32) -> (Float, Float, Float) { (Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)) }
        let dark = parts(wax.tones.dark), light = parts(wax.tones.light)
        var bytes = Data(count: columns * rows * 4)
        bytes.withUnsafeMutableBytes { raw in
            let out = raw.bindMemory(to: UInt8.self)
            for row in 0..<rows {
                let lit = Float(row) / Float(rows)
                // Wax also gathers over the bulb.
                let near = max(0, 1 - Float(rows - row) / 15)
                let pool = near * near
                for column in 0..<columns {
                    let value = field[row * columns + column] + pool
                    let at = (row * columns + column) * 4
                    let cover = min(1, max(0, (value - 0.48) / 0.06))
                    let mix: Float = cover > 0 ? min(1, 0.05 + lit * lit * 0.75 + min(1, (value - 0.48) * 1.5) * 0.38) : 0
                    out[at] = UInt8(dark.0 + (light.0 - dark.0) * mix)
                    out[at + 1] = UInt8(dark.1 + (light.1 - dark.1) * mix)
                    out[at + 2] = UInt8(dark.2 + (light.2 - dark.2) * mix)
                    // A faint glow surrounds each blob.
                    out[at + 3] = UInt8(cover > 0 ? 40 + 215 * cover : max(0, value - 0.2) * 150)
                }
            }
        }
        return Bitmap.image(bytes, width: columns, height: rows, alpha: .last)
    }
}

/// One lamp for the whole app, so the Island and a module show the same wax.
@MainActor
final class LavaSession {
    static let shared = LavaSession()
    var lamp = LavaLamp()
    private var clock = CalmClock()

    func picture(at date: Date, wax: LavaWax) -> CGImage? {
        lamp.advance(clock.step(to: date))
        return lamp.picture(wax)
    }
}

struct LavaLampCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @AppStorage("LavaWax") private var wax = LavaWax.tangerine
    @State private var touches = 0
    private static let baseHeight: CGFloat = 27

    var body: some View {
        VStack(spacing: 0) {
            lamp
            base
        }
        .background {
            LinearGradient(colors: [CardArtwork.color(wax.liquid.0), CardArtwork.color(wax.liquid.1)], startPoint: .top, endPoint: .bottom)
        }
        .behindHeader()
    }

    private var lamp: some View {
        GeometryReader { proxy in
            let fit = SceneFit(LavaLamp.size, filling: proxy.size)
            CalmTimeline(touches: touches) { date in
                if let picture = LavaSession.shared.picture(at: date, wax: wax) {
                    Image(decorative: picture, scale: 1).resizable().interpolation(.high)
                        .frame(width: LavaLamp.size.width * fit.scale, height: LavaLamp.size.height * fit.scale)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                }
            }
            .pressing(active: interaction, down: { point in
                LavaSession.shared.lamp.grab(fit.scene(point))
                touches += 1
            }, moved: { point in
                LavaSession.shared.lamp.pull(to: fit.scene(point))
                touches += 1
            }, up: { LavaSession.shared.lamp.letGo() })
        }
        .help("Drag the wax to move it")
        .accessibilityElement().accessibilityLabel("Lava lamp")
    }

    private var base: some View {
        HStack(spacing: 2) {
            Text("Wax").font(.system(size: 11, weight: .bold)).foregroundStyle(CardArtwork.color(0x2c1c10))
            Spacer(minLength: 0)
            ForEach(LavaWax.allCases, id: \.self) { choice in
                let chosen: Bool = choice == wax
                Button { wax = choice } label: {
                    Circle().fill(CardArtwork.color(choice.tones.light))
                        .overlay { Circle().strokeBorder(CardArtwork.color(0x3d2212), lineWidth: 1.2) }
                        .padding(2)
                        .background { if chosen { Circle().fill(.white) } }
                        .frame(width: 21, height: 21).padding(.horizontal, 4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.card).help(choice.rawValue).accessibilityLabel(choice.rawValue + " wax")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(.leading, 12).padding(.trailing, 7)
        .frame(height: Self.baseHeight)
        .background {
            LinearGradient(stops: [.init(color: CardArtwork.color(0xe8b98c), location: 0), .init(color: CardArtwork.color(0xa86e45), location: 0.55),
                                   .init(color: CardArtwork.color(0x7d4a2b), location: 1)], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .top) { Color.white.opacity(0.4).frame(height: 1.2) }
        }
    }
}
