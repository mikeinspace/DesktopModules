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
    private static let ink = CardArtwork.color(0x10293a)

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: !metronome.playing)) { _ in
                let now = metronome.clock.now
                let still: Bool = !motion || reducedMotion
                let lean: Double = still ? 0 : now.step < 0 ? 14 : Metronome.lean(now.step, now.part)
                MetronomeStand(tempo: metronome.tempo, beat: now.step, lean: lean)
            }
            .frame(width: 98).padding(.top, -6)
            .accessibilityElement().accessibilityLabel("Wooden metronome")
            controls
        }
        .foregroundStyle(Self.ink)
        .buttonStyle(.card)
        .padding(.horizontal, 9).padding(.bottom, 8)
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
                key("−", size: 14) { metronome.set(tempo: metronome.tempo - 2) }.accessibilityLabel("Slower").frame(width: 26)
                key("+", size: 14) { metronome.set(tempo: metronome.tempo + 2) }.accessibilityLabel("Faster").frame(width: 26)
                key("Tap") { metronome.tap() }.help("Tap along to find a speed")
            }
            .padding(.bottom, 5)
            key(metronome.failed ? "No sound" : metronome.playing ? "Stop" : "Start", paper: 0x10293a, ink: 0xffffff) { metronome.toggle() }
                .help(metronome.failed ? "The beat couldn’t be played. Check your sound output and try again."
                      : "Keeps playing when the card is out of sight. You can also stop it from the menu bar.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func key(_ title: String, size: CGFloat = 11, paper: UInt32 = 0xbcdaea, ink: UInt32 = 0x10293a, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: size, weight: .bold)).foregroundStyle(CardArtwork.color(ink))
                .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22)
                .background(CardArtwork.color(paper), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }
    }
}

private struct MetronomeStand: View {
    let tempo: Int
    let beat: Int
    let lean: Double
    private static let wood = Path(drawing: "M74 8h48l44 196H30z")
    private static let face = Path(drawing: "M80 14h36l30 142H50z")
    private static let marks = Path(drawing: "M98 30V150M88 48h20M86 66h24M88 84h20M86 102h24M88 120h20")
    private static let front = Path(drawing: "M45 156h106l11 48H34z")
    private static let arm = Path(drawing: "M98 168V12")

    var body: some View {
        Canvas { context, size in
            let unit: CGFloat = min(size.width / 196, size.height / 216)
            context.translateBy(x: (size.width - 196 * unit) / 2, y: size.height - 216 * unit)
            context.scaleBy(x: unit, y: unit)
            func color(_ hex: UInt32) -> GraphicsContext.Shading { .color(CardArtwork.color(hex)) }
            context.fill(Self.wood, with: color(0x6b3518))
            context.fill(Self.face, with: color(0xf6e3bd))
            context.stroke(Self.marks, with: color(0xb58a52), lineWidth: 3)
            var swing = context
            swing.translateBy(x: 98, y: 168)
            swing.rotate(by: .degrees(lean))
            swing.translateBy(x: -98, y: -168)
            swing.stroke(Self.arm, with: color(0x30383d), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            // A slower beat has its weight nearer the top.
            let down: Double = 34 + Double(tempo - Metronome.tempos.lowerBound) / Double(Metronome.tempos.count - 1) * 76
            let weight = Path(drawing: "M80 \(down)h36l-6 24h-24z")
            swing.fill(weight, with: color(0xd9a62e))
            swing.stroke(weight, with: color(0x7c5a10), lineWidth: 2)
            context.fill(Self.front, with: color(0x8a4a24))
            context.fill(Path(roundedRect: CGRect(x: 24, y: 200, width: 148, height: 16), cornerRadius: 4), with: color(0x4f2510))
            for light in 0..<Metronome.beats {
                let lit: UInt32 = light == beat ? (light == 0 ? 0xffd23f : 0xffffff) : 0x5b2c12
                context.fill(Path(ellipseIn: CGRect(x: 54 + CGFloat(light) * 24, y: 172, width: 16, height: 16)), with: color(lit))
            }
        }
    }
}
