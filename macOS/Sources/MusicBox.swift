import SwiftUI

/// A strip of paper with holes. The web app starts with the same tune.
struct MusicPaper: Equatable {
    static let beats = 12
    /// From the top line of the paper down.
    static let notes: [(name: String, pitch: Double)] = [
        ("High E", 1_318.5), ("High D", 1_174.7), ("High C", 1_046.5), ("G", 784), ("E", 659.3), ("C", 523.3)
    ]
    static let first = MusicPaper([32, 8, 12, 16, 4, 2, 36, 2, 1, 8, 4, 16])
    static let blank = MusicPaper(Array(repeating: 0, count: beats))
    /// Six bits to a beat, with the top line first.
    private(set) var holes: [UInt32]

    private init(_ holes: [UInt32]) { self.holes = holes }

    init?(saved: [Int]) {
        guard saved.count == Self.beats, saved.allSatisfy({ (0..<64).contains($0) }) else { return nil }
        holes = saved.map(UInt32.init)
    }

    func isPunched(_ beat: Int, _ line: Int) -> Bool { holes[beat] & (1 << UInt32(line)) != 0 }
    mutating func punch(_ beat: Int, _ line: Int) { holes[beat] ^= 1 << UInt32(line) }
}

/// One music box for the whole app.
@MainActor
final class MusicBox: StepPlayer {
    static let shared = MusicBox()
    nonisolated static let tempos = 70...200
    @Published private(set) var paper: MusicPaper
    @Published private(set) var tempo: Int
    /// The paper before it was cleared.
    @Published private(set) var cleared: MusicPaper?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        paper = (defaults.array(forKey: "MusicBoxPaper") as? [Int]).flatMap(MusicPaper.init(saved:)) ?? .first
        let saved = defaults.integer(forKey: "MusicBoxTempo")
        tempo = Self.tempos.contains(saved) ? saved : 132
        super.init(.musicBox, sounds: MusicPaper.notes.map { note in
            StepClock.bell([(note.pitch, 0.16, 1.3), (note.pitch * 3.01, 0.05, 0.35), (note.pitch * 5.4, 0.03, 0.1)])
        })
        update()
    }

    private func update() { clock.set(steps: paper.holes, tempo: tempo) }

    private func change(to next: MusicPaper) {
        paper = next
        defaults.set(next.holes.map(Int.init), forKey: "MusicBoxPaper")
        update()
    }

    func punch(_ beat: Int, _ line: Int) {
        var next = paper
        next.punch(beat, line)
        cleared = nil
        change(to: next)
        // A new hole sounds as it is punched, unless the tune is about to play it anyway.
        if !playing, next.isPunched(beat, line) { strike(line) }
    }

    /// Clears the paper, or brings it back when nothing was punched since.
    func clearOrRestore() {
        if let old = cleared {
            cleared = nil
            change(to: old)
        } else if paper != .blank {
            cleared = paper
            change(to: .blank)
        }
    }

    func set(tempo next: Int) {
        tempo = min(Self.tempos.upperBound, max(Self.tempos.lowerBound, next))
        update()
    }

    func saveTempo() { defaults.set(tempo, forKey: "MusicBoxTempo") }
}

struct MusicBoxCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var box = MusicBox.shared
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private static let dark = CardArtwork.color(0x4a0a20)
    private static let gold = CardArtwork.color(0xffd98a)

    var body: some View {
        VStack(spacing: 5) {
            strip
            controls.frame(height: 22).padding(.horizontal, 9)
        }
        .foregroundStyle(.white)
        .buttonStyle(.card)
        .padding(.top, -1).padding(.bottom, 8)
    }

    private var strip: some View {
        ZStack {
            Rectangle().fill(CardArtwork.color(0xfbecc8)).shadow(color: CardArtwork.color(0x320012).opacity(0.45), radius: 2, y: 1.5)
            playhead
            MusicLines()
            VStack(spacing: 0) {
                ForEach(MusicPaper.notes.indices, id: \.self) { line in
                    HStack(spacing: 0) { ForEach(0..<MusicPaper.beats, id: \.self) { beat in hole(beat, line) } }
                }
            }
        }
    }

    private func hole(_ beat: Int, _ line: Int) -> some View {
        let on: Bool = box.paper.isPunched(beat, line)
        return Button { box.punch(beat, line) } label: {
            MusicHole(on: on).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .accessibilityLabel("\(MusicPaper.notes[line].name), beat \(beat + 1)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Colors the beat that is sounding.
    private var playhead: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !box.playing)) { _ in
            let step: Int = box.clock.now.step
            GeometryReader { proxy in
                let width: CGFloat = proxy.size.width / CGFloat(MusicPaper.beats)
                CardArtwork.color(0xf2b8a0).frame(width: width).offset(x: CGFloat(max(0, step)) * width).opacity(step < 0 ? 0 : 1)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private var controls: some View {
        HStack(spacing: 7) {
            Button { box.toggle() } label: {
                HStack(spacing: 4) {
                    crank
                    Text(box.failed ? "No sound" : box.playing ? "Stop" : "Play").font(.system(size: 11, weight: .bold)).fixedSize()
                }
                .frame(width: 68, height: 22).foregroundStyle(Self.dark)
                .background(Self.gold, in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
            }
            .help(box.failed ? "The tune couldn’t be played. Check your sound output and try again."
                  : "Keeps playing when the card is out of sight. You can also stop it from the menu bar.")
            Slider(value: Binding(get: { Double(box.tempo) }, set: { box.set(tempo: Int($0.rounded())) }),
                   in: Double(MusicBox.tempos.lowerBound)...Double(MusicBox.tempos.upperBound)) { editing in
                interaction(editing)
                if !editing { box.saveTempo() }
            }
            .controlSize(.mini).tint(Self.gold)
            .keyAdjustable { step in
                box.set(tempo: box.tempo + step)
                box.saveTempo()
            }
            .help("Speed").accessibilityLabel("Speed").accessibilityValue("\(box.tempo) beats per minute")
            wipe
        }
    }

    private var wipe: some View {
        let restores: Bool = box.cleared != nil
        let idle: Bool = !restores && box.paper == .blank
        return Button { box.clearOrRestore() } label: {
            Image(systemName: restores ? "arrow.uturn.backward" : "trash").font(.system(size: 11, weight: .semibold))
                .frame(width: 20, height: 22).contentShape(Rectangle())
        }
        .disabled(idle).opacity(idle ? 0.4 : 0.9)
        .help(restores ? "Bring the holes back" : "Clear the paper").accessibilityLabel(restores ? "Bring the holes back" : "Clear the paper")
    }

    private var crank: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !box.playing || !motion || reducedMotion)) { _ in
            let now = box.clock.now
            let turned: Double = now.step < 0 || !motion || reducedMotion ? 0 : (Double(now.step) + now.part) * 30
            ZStack {
                Path(drawing: "M7 7V2.5").stroke(Self.dark, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                Circle().fill(Self.dark).frame(width: 4, height: 4).position(x: 8.5, y: 2.5)
                Circle().fill(Self.dark).frame(width: 3, height: 3)
            }
            .frame(width: 14, height: 14).rotationEffect(.degrees(turned))
        }
        .accessibilityHidden(true)
    }
}

private struct MusicHole: View {
    let on: Bool

    var body: some View {
        if on {
            Circle().fill(CardArtwork.color(0x4a0a20))
                .overlay(alignment: .top) { Circle().fill(CardArtwork.color(0x1d0009)).mask { Circle().overlay { Circle().offset(y: 1.5).blendMode(.destinationOut) }.compositingGroup() } }
                .background { Circle().fill(.white).offset(y: 0.5) }
                .frame(width: 10, height: 10)
        } else {
            Circle().fill(CardArtwork.color(0xcda968)).frame(width: 4, height: 4)
        }
    }
}

private struct MusicLines: View {
    var body: some View {
        Canvas { context, size in
            let gap: CGFloat = size.height / CGFloat(MusicPaper.notes.count)
            for line in MusicPaper.notes.indices {
                let y: CGFloat = (CGFloat(line) + 0.5) * gap
                context.fill(Path(CGRect(x: 0, y: y - 0.5, width: size.width, height: 1)), with: .color(CardArtwork.color(0xd9bf8a)))
            }
            for bar in 1..<4 {
                let x: CGFloat = size.width * CGFloat(bar) / 4
                context.fill(Path(CGRect(x: x - 0.75, y: 0, width: 1.5, height: size.height)), with: .color(CardArtwork.color(0xc79f5c)))
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
