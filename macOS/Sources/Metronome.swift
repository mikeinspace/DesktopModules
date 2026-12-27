import SwiftUI

/// The speed of the last few taps. A pause of two seconds starts over.
struct TapTempo {
    private var times: [TimeInterval] = []

    mutating func tap(_ time: TimeInterval) -> Int? {
        if let last = times.last, time - last > 2 { times = [] }
        times = Array((times + [time]).suffix(6))
        guard times.count > 1, let first = times.first else { return nil }
        let speed = 60 * Double(times.count - 1) / max(0.01, time - first)
        return min(Metronome.tempos.upperBound, max(Metronome.tempos.lowerBound, Int(speed.rounded())))
    }
}

/// One metronome for the whole app.
@MainActor
final class Metronome: StepPlayer {
    static let shared = Metronome()
    nonisolated static let tempos = 40...208
    nonisolated static let beats = 4
    @Published private(set) var tempo: Int
    private let defaults: UserDefaults
    private var taps = TapTempo()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.integer(forKey: "MetronomeTempo")
        tempo = Self.tempos.contains(saved) ? saved : 96
        super.init(.metronome, sounds: [Self.click(1_650), Self.click(1_100)])
        update()
    }

    private func update() { clock.set(steps: [1, 2, 2, 2], tempo: tempo) }

    func set(tempo next: Int) {
        tempo = min(Self.tempos.upperBound, max(Self.tempos.lowerBound, next))
        defaults.set(tempo, forKey: "MetronomeTempo")
        update()
    }

    func tap() { if let found = taps.tap(ProcessInfo.processInfo.systemUptime) { set(tempo: found) } }

    /// A short tick from a triangle wave.
    private static func click(_ note: Double) -> [Float] {
        StepClock.bell([(note, 0.42, 0.05), (note * 3, -0.047, 0.05), (note * 5, 0.017, 0.05)])
    }

    nonisolated static func word(_ tempo: Int) -> String {
        switch tempo {
        case ..<60: "Largo"
        case ..<76: "Adagio"
        case ..<108: "Andante"
        case ..<120: "Moderato"
        case ..<168: "Allegro"
        default: "Presto"
        }
    }

    /// How far the arm leans at a part of a beat, in degrees. It reaches one side on each click.
    nonisolated static func lean(_ beat: Int, _ part: Double) -> Double { 24 * cos(.pi * part) * (beat % 2 == 0 ? 1 : -1) }
}

struct MetronomeCard: View {
    @ObservedObject private var metronome = Metronome.shared
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    static let wall = ScenePicture.image("MetronomeWall")
    private static let stand = ScenePicture.image("Metronome")
    private static let size = CGSize(width: 224, height: 140)
    private static let ivory = [CardArtwork.color(0xfffdf4), CardArtwork.color(0xf3ead3), CardArtwork.color(0xe2d5b6)]
    private static let ebony = [CardArtwork.color(0x2f333a), CardArtwork.color(0x14161a), CardArtwork.color(0x0a0b0e)]

    var body: some View {
        // Laid out on the whole card. The picture includes the metronome's shadow.
        ZStack(alignment: .topLeading) {
            ZStack { Self.stand?.resizable().interpolation(.high) }
                .frame(width: Self.size.width, height: Self.size.height)
                .accessibilityElement().accessibilityLabel("Wooden metronome")
            // Counts as touched while it plays, so the lamps still keep time with motion turned off.
            CalmTimeline(running: metronome.playing, held: metronome.playing) { _ in
                let now = metronome.clock.now
                let still: Bool = !motion || reducedMotion
                let lean: Double = still ? 0 : now.step < 0 ? 14 : Metronome.lean(now.step, now.part)
                MetronomeWorks(tempo: metronome.tempo, beat: now.step, lean: lean)
            }
            .allowsHitTesting(false).accessibilityHidden(true)
            controls.frame(width: 109, height: 105).offset(x: 106, y: 26)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .foregroundStyle(CardArtwork.color(0x0b2333))
        .buttonStyle(.card)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .behindHeader()
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(metronome.tempo)").font(.system(size: 36, weight: .bold)).tracking(-1).monospacedDigit()
                Text("bpm").font(.system(size: 11, weight: .medium))
            }
            .lineLimit(1).fixedSize().frame(height: 34).accessibilityElement(children: .combine)
            Text(Metronome.word(metronome.tempo)).font(.system(size: 12.5, weight: .medium))
            Spacer(minLength: 2)
            HStack(spacing: 4) {
                key("−", size: 14) { metronome.set(tempo: metronome.tempo - 2) }.accessibilityLabel("Slower").frame(width: 27)
                key("+", size: 14) { metronome.set(tempo: metronome.tempo + 2) }.accessibilityLabel("Faster").frame(width: 27)
                key("Tap") { metronome.tap() }.help("Tap along to find a speed")
            }
            .padding(.bottom, 5.5)
            key(metronome.failed ? "No sound" : metronome.playing ? "Stop" : "Start", dark: true) { metronome.toggle() }
                .help(metronome.failed ? "The beat couldn’t be played. Check your sound output and try again."
                      : "Keeps playing when the card is out of sight. You can also stop it from the menu bar.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A key like a piano's, in ivory or ebony.
    private func key(_ title: String, size: CGFloat = 11, dark: Bool = false, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3.5)
        let shine: Double = dark ? 0.35 : 0.95
        return Button(action: action) {
            Text(title).font(.system(size: size, weight: .bold)).foregroundStyle(dark ? .white : CardArtwork.color(0x2a2119))
                .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22)
                .background {
                    shape.fill(LinearGradient(colors: dark ? Self.ebony : Self.ivory, startPoint: .top, endPoint: .bottom))
                        .overlay {
                            shape.strokeBorder(LinearGradient(colors: [.white.opacity(shine), .clear], startPoint: .top, endPoint: .center), lineWidth: 0.6)
                        }
                        .shadow(color: CardArtwork.color(0x081622).opacity(0.45), radius: 1.5, y: 1.5)
                }
                .contentShape(Rectangle())
        }
    }
}

/// The moving parts, drawn over the picture of the case in points of the 224 by 140 card.
struct MetronomeWorks: View {
    let tempo: Int
    let beat: Int
    let lean: Double

    /// The arm is drawn in its own units, up from its pivot. This turns and tilts them to match the case.
    static let plane = CGAffineTransform(a: 45.58, b: 1.89, c: -2.44, d: 46.92, tx: 43.09, ty: 102.8)
    /// The scale behind the arm, and everything above the front board.
    private static let face = Path(drawing: "M25.2 95.7L40.6 28.3L57.5 28.2L66.3 97.2z")
    private static let front = Path(drawing: "M0 0H224V103.8L0 95.36z")
    private static let lamps = [CGPoint(x: 27.12, y: 110.01), CGPoint(x: 36.99, y: 110.47), CGPoint(x: 47, y: 110.93), CGPoint(x: 57.13, y: 111.41)]
    private static let weight = ScenePicture.image("MetronomeWeight")
    static let rod: CGFloat = 1.72

    /// How far up the arm the weight's top edge is, so that it meets the scale's mark for the speed.
    static func height(for tempo: Int) -> CGFloat {
        1.4637 - CGFloat(tempo - Metronome.tempos.lowerBound) / CGFloat(Metronome.tempos.count - 1) * 0.9332
    }

    var body: some View {
        Canvas { context, _ in
            let top = -Self.height(for: tempo)
            shadow(in: context, top: top)
            arm(in: context, top: top)
            if Self.lamps.indices.contains(beat) { light(in: context, at: Self.lamps[beat], first: beat == 0) }
        }
    }

    private func shadow(in base: GraphicsContext, top: CGFloat) {
        var context = base
        context.clip(to: Self.face)
        context.translateBy(x: 3.5, y: 2.2)
        context.concatenate(Self.plane)
        context.rotate(by: .degrees(lean))
        // Three sizes, one inside another, soften the edge.
        for soft: CGFloat in [0.03, 0.018, 0.006] {
            var shape = Path(CGRect(x: -0.017 - soft, y: -Self.rod, width: 0.034 + 2 * soft, height: Self.rod))
            context.fill(shape, with: .color(CardArtwork.color(0x301a08).opacity(0.2)))
            shape = Path()
            shape.addLines([CGPoint(x: -0.165 - soft, y: top - soft), CGPoint(x: 0.165 + soft, y: top - soft),
                            CGPoint(x: 0.115 + soft, y: top + 0.26 + soft), CGPoint(x: -0.115 - soft, y: top + 0.26 + soft)])
            shape.closeSubpath()
            context.fill(shape, with: .color(CardArtwork.color(0x301a08).opacity(0.2)))
        }
    }

    private func arm(in base: GraphicsContext, top: CGFloat) {
        var context = base
        context.clip(to: Self.front)
        context.concatenate(Self.plane)
        context.rotate(by: .degrees(lean))
        let steel = Gradient(stops: [.init(color: CardArtwork.color(0x8f979d), location: 0), .init(color: CardArtwork.color(0xfbfdff), location: 0.35),
                                     .init(color: CardArtwork.color(0x777f86), location: 1)])
        context.fill(Path(CGRect(x: -0.017, y: -Self.rod, width: 0.034, height: Self.rod)),
                     with: .linearGradient(steel, startPoint: CGPoint(x: -0.017, y: 0), endPoint: CGPoint(x: 0.017, y: 0)))
        context.fill(Path(ellipseIn: CGRect(x: -0.024, y: -Self.rod - 0.024, width: 0.048, height: 0.048)), with: .color(CardArtwork.color(0xe9eef1)))
        // The picture has a little room around the weight.
        if let weight = Self.weight {
            context.draw(weight.interpolation(.high), in: CGRect(x: -0.1797, y: top - 0.016, width: 0.3594, height: 0.2917))
        }
    }

    private func light(in context: GraphicsContext, at point: CGPoint, first: Bool) {
        func circle(_ radius: CGFloat) -> Path { Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)) }
        let strength: Double = first ? 0.75 : 0.5
        let glow = Gradient(colors: [CardArtwork.color(0xffaa28).opacity(strength), CardArtwork.color(0xff8214).opacity(strength * 0.35),
                                     CardArtwork.color(0xff5a00).opacity(0)])
        context.fill(circle(9), with: .radialGradient(glow, center: point, startRadius: 0, endRadius: 9))
        let bulb = Gradient(colors: [CardArtwork.color(0xfffbe6), CardArtwork.color(first ? 0xffd34d : 0xffb35c), CardArtwork.color(first ? 0xe07a00 : 0xc8500a)])
        context.fill(circle(2.5), with: .radialGradient(bulb, center: CGPoint(x: point.x - 0.5, y: point.y - 0.6), startRadius: 0, endRadius: 3.2))
    }
}
