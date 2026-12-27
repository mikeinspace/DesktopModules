import SwiftUI

enum KaleidoGlass: String, CaseIterable {
    case bright = "Bright glass", sea = "Sea glass", stained = "Stained glass"

    var colors: [UInt32] {
        switch self {
        case .bright: [0xff4d6d, 0xffb703, 0x3ddbd9, 0x7b5cff, 0xfff1d0, 0xff7a2f]
        case .sea: [0x0fa3b1, 0xb5e2fa, 0xf7a072, 0xeddea4, 0x1d5c99, 0xf9f7f3]
        case .stained: [0xc1121f, 0xf4a300, 0x2a9d5c, 0xfdf0d5, 0x7a0c3a, 0xffd24a]
        }
    }
}

/// Pieces of glass seen through mirrors. The web app makes the same pattern from the same seed.
struct Kaleidoscope {
    struct Shard {
        let far, turn, size: Double
        let sides: Int
        let speed: Double
        let color: Int
        let cover: Double
    }

    /// The card's picture, which patterns are drawn for.
    static let size = CGSize(width: 896, height: 304)
    private static let wedges = 12
    private static let slice = 2 * Double.pi / Double(wedges)
    let shards: [Shard]

    init(seed: Int) {
        var state = seed
        func next() -> Double {
            state = state * 48_271 % 2_147_483_647
            return Double(state) / 2_147_483_647
        }
        _ = next()
        _ = next()
        shards = (0..<26).map { index in
            let far = 30 + next() * 430
            let turn = next() * 6.3
            let size = 46 + next() * 70
            let sides = 3 + Int(next() * 3)
            let speed = (next() - 0.5) * 2.4 + 0.3
            return Shard(far: far, turn: turn, size: size, sides: sides, speed: speed, color: index % 6, cover: 0.62 + next() * 0.3)
        }
    }

    private func outline(_ shard: Shard, _ angle: Double) -> CGPath {
        let at = shard.turn + angle * shard.speed
        let lean = (sin(at) * 0.5 + 0.5) * Self.slice
        let middle = CGPoint(x: shard.far * cos(lean), y: shard.far * sin(lean))
        let path = CGMutablePath()
        for corner in 0..<shard.sides {
            let spin = at * 1.7 + Double(corner) / Double(shard.sides) * 2 * .pi
            let point = CGPoint(x: middle.x + shard.size * cos(spin), y: middle.y + shard.size * sin(spin))
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    func draw(_ glass: KaleidoGlass, angle: Double, in context: CGContext, size: CGSize, scale: CGFloat) {
        context.setFillColor(Bitmap.color(0x160826))
        context.fill(CGRect(origin: .zero, size: size))
        let reach: Double = (hypot(size.width, size.height) / 2 / scale + 4) * 1.05
        let paths: [CGPath] = shards.map { outline($0, angle) }
        let fills: [CGColor] = shards.map { Bitmap.color(glass.colors[$0.color], CGFloat($0.cover)) }
        let wedge = CGMutablePath()
        wedge.move(to: .zero)
        // A little over the edge, so no gap shows between two mirrors.
        wedge.addLine(to: CGPoint(x: reach, y: -1.5))
        wedge.addLine(to: CGPoint(x: reach * cos(Self.slice), y: reach * sin(Self.slice) + 1.5))
        wedge.closeSubpath()
        for index in 0..<Self.wedges {
            context.saveGState()
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            // Every other wedge is a mirror image.
            let mirrored: Bool = index % 2 == 1
            context.rotate(by: Double(mirrored ? index + 1 : index) * Self.slice)
            if mirrored { context.scaleBy(x: 1, y: -1) }
            context.addPath(wedge)
            context.clip()
            context.setStrokeColor(Bitmap.color(0xffffff, 0.5))
            context.setLineWidth(2)
            for (path, fill) in zip(paths, fills) {
                context.setFillColor(fill)
                context.addPath(path)
                context.fillPath()
                context.addPath(path)
                context.strokePath()
            }
            context.restoreGState()
        }
    }
}

/// One kaleidoscope for the whole app.
@MainActor
final class KaleidoSession: ObservableObject {
    static let shared = KaleidoSession()
    @Published private(set) var glass: KaleidoGlass
    @Published private(set) var pattern: Kaleidoscope
    @Published private(set) var held = false
    private(set) var seed: Int
    private(set) var angle: Double
    private var clock = CalmClock()
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        glass = defaults.string(forKey: "KaleidoscopeGlass").flatMap(KaleidoGlass.init) ?? .bright
        let saved = defaults.integer(forKey: "KaleidoscopeSeed")
        let seed = (1..<2_147_483_647).contains(saved) ? saved : 11
        self.seed = seed
        pattern = Kaleidoscope(seed: seed)
        let turned = defaults.object(forKey: "KaleidoscopeAngle") as? Double ?? 0.6
        angle = turned.isFinite ? turned : 0.6
    }

    func angle(at date: Date) -> Double {
        let time = clock.step(to: date)
        if !held { angle += time * 0.05 }
        return angle
    }

    func hold() { held = true }
    func turn(by amount: Double) { angle += amount }

    func letGo() {
        held = false
        save()
    }

    func choose(_ next: KaleidoGlass) {
        glass = next
        save()
    }

    func shuffle() {
        seed = .random(in: 1..<2_147_483_647)
        pattern = Kaleidoscope(seed: seed)
        save()
    }

    func save() {
        defaults.set(glass.rawValue, forKey: "KaleidoscopeGlass")
        defaults.set(seed, forKey: "KaleidoscopeSeed")
        defaults.set(angle, forKey: "KaleidoscopeAngle")
    }

    /// A square picture of the pattern.
    var finished: CGImage? {
        guard let context = Bitmap.context(1_200, 1_200) else { return nil }
        pattern.draw(glass, angle: angle, in: context, size: CGSize(width: 1_200, height: 1_200), scale: 1.8)
        return context.makeImage()
    }
}

struct KaleidoscopeCard: View {
    let keepOpen: () -> Void
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var session = KaleidoSession.shared
    @State private var touches = 0
    @State private var last: CGFloat = 0

    var body: some View {
        VStack(spacing: 6) {
            picture
            controls.frame(height: 22).padding(.horizontal, 9)
        }
        .foregroundStyle(.white)
        .padding(.top, -2).padding(.bottom, 8)
        .onDisappear { session.save() }
    }

    private var picture: some View {
        GeometryReader { proxy in
            CalmTimeline(touches: touches, held: session.held) { date in
                let angle: Double = session.angle(at: date)
                Canvas { context, size in
                    let scale: CGFloat = size.width / Kaleidoscope.size.width
                    context.withCGContext { session.pattern.draw(session.glass, angle: angle, in: $0, size: size, scale: scale) }
                }
            }
            .pressing(active: interaction, down: { point in
                last = point.x
                session.hold()
            }, moved: { point in
                session.turn(by: Double((point.x - last) / proxy.size.width) * 3.6)
                last = point.x
                touches += 1
            }, up: {
                session.letGo()
                touches += 1
            })
        }
        .clipped()
        .help("Drag to turn the glass")
        .accessibilityElement().accessibilityLabel("Kaleidoscope pattern")
    }

    private var controls: some View {
        HStack(spacing: 4) {
            ForEach(KaleidoGlass.allCases, id: \.self) { glassButton($0) }
            Button { session.shuffle() } label: {
                Text("Shuffle").font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CardArtwork.color(0x57368a), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Mix new pieces of glass")
            PictureMenu(name: "Kaleidoscope", keepOpen: keepOpen) { session.finished }
                .foregroundStyle(CardArtwork.color(0x22103a)).frame(width: 34)
                .background(.white, in: RoundedRectangle(cornerRadius: 6))
        }
    }

    private func glassButton(_ glass: KaleidoGlass) -> some View {
        let chosen: Bool = session.glass == glass
        return Button { session.choose(glass) } label: {
            HStack(spacing: 0) { ForEach(0..<3, id: \.self) { CardArtwork.color(glass.colors[$0]) } }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.white.opacity(chosen ? 1 : 0), lineWidth: 1.5) }
                .frame(width: 24).contentShape(Rectangle())
        }
        .buttonStyle(.card).help(glass.rawValue).accessibilityLabel(glass.rawValue)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
