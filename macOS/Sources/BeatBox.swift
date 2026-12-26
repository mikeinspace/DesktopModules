import AVFoundation
import os
import SwiftUI

/// Four drums made from sine waves and noise, so no samples are bundled.
enum BeatDrum: Int, CaseIterable {
    case kick, snare, hat, clap
    static let rate = 44_100.0

    var name: String {
        switch self {
        case .kick: "Kick"
        case .snare: "Snare"
        case .hat: "Hat"
        case .clap: "Clap"
        }
    }

    var color: UInt32 {
        switch self {
        case .kick: 0xff5a36
        case .snare: 0xff9d2e
        case .hat: 0xffd84a
        case .clap: 0xf4efe6
        }
    }

    /// One hit, starting at once and fading to silence.
    func sound() -> [Float] {
        let length: Double = [0.34, 0.20, 0.07, 0.20][rawValue]
        let frames = Int(length * Self.rate)
        var seed: UInt32 = 0x9e37_79b9
        var phase = 0.0
        var low = 0.0
        var body = 0.0
        return (0..<frames).map { frame in
            let time = Double(frame) / Self.rate
            seed ^= seed << 13
            seed ^= seed >> 17
            seed ^= seed << 5
            let noise = Double(seed) / Double(UInt32.max) * 2 - 1
            var value: Double
            switch self {
            case .kick:
                phase += 2 * .pi * (44 + 120 * exp(-time * 28)) / Self.rate
                value = sin(phase) * exp(-time * 9) * 0.72
            case .snare:
                low += 0.55 * (noise - low)
                phase += 2 * .pi * 185 / Self.rate
                value = low * exp(-time * 22) * 0.42 + sin(phase) * exp(-time * 30) * 0.28
            case .hat:
                low += 0.62 * (noise - low)
                value = (noise - low) * exp(-time * 70) * 0.42
            case .clap:
                // Three quick slaps, then the room.
                low += 0.32 * (noise - low)
                body += 0.05 * (low - body)
                let slap = time < 0.024 ? exp(-time.truncatingRemainder(dividingBy: 0.012) * 260) : exp(-(time - 0.024) * 26)
                value = (low - body) * slap * 0.85
            }
            // The last few milliseconds close the tail without a click.
            value *= min(1, Double(frames - frame) / 220)
            return Float(value)
        }
    }
}

/// Counts steps on the audio thread, which keeps time however busy the app is.
final class BeatClock: @unchecked Sendable {
    private struct Orders {
        var pattern: UInt32 = 0
        var stepFrames = 1
        var running = false
        var hits: UInt8 = 0
        var step = -1
    }

    private let orders = OSAllocatedUnfairLock(initialState: Orders())
    private let sounds = BeatDrum.allCases.map { $0.sound() }
    // Only the audio thread touches these while an engine runs.
    private var ages = [Int](repeating: .max, count: BeatDrum.allCases.count)
    private var frame = 0

    /// The step now sounding, or -1.
    var step: Int { orders.withLock { $0.running ? $0.step : -1 } }

    func set(pattern: UInt32, tempo: Int) {
        orders.withLock {
            $0.pattern = pattern
            $0.stepFrames = Int(BeatDrum.rate * 30) / max(1, tempo)
        }
    }

    func hit(_ drum: BeatDrum) { orders.withLock { $0.hits |= 1 << UInt8(drum.rawValue) } }

    func run(_ running: Bool) {
        orders.withLock {
            $0.running = running
            $0.step = -1
        }
    }

    /// Call only while no engine is rendering.
    func reset() {
        for index in ages.indices { ages[index] = .max }
        frame = 0
        orders.withLock { $0.hits = 0 }
    }

    func render(into output: UnsafeMutablePointer<Float>, count: Int) {
        var now = orders.withLock { state in
            let copy = state
            state.hits = 0
            return copy
        }
        let started = now.step
        if now.step < 0 { frame = 0 }
        for drum in ages.indices where now.hits & (1 << UInt8(drum)) != 0 { ages[drum] = 0 }
        for index in 0..<count {
            if now.running {
                if frame == 0 {
                    now.step = (now.step + 1) % BeatBox.steps
                    for drum in ages.indices where BeatBox.isOn(now.pattern, drum, now.step) { ages[drum] = 0 }
                }
                frame += 1
                if frame >= now.stepFrames { frame = 0 }
            }
            var mix: Float = 0
            for drum in ages.indices where ages[drum] < sounds[drum].count {
                mix += sounds[drum][ages[drum]]
                ages[drum] += 1
            }
            output[index] = max(-1, min(1, mix))
        }
        let step = now.step
        // A stop or restart during this buffer wins over the step it reached.
        orders.withLock { if $0.running, $0.step == started { $0.step = step } }
    }
}

/// One drum machine for the whole app. Like the mixer, it plays on when its card is out of sight.
@MainActor
final class BeatBox: ObservableObject {
    static let shared = BeatBox()
    nonisolated static let steps = 8
    static let tempos = 70...160
    private static let firstBeat: UInt32 = pattern(["x..x.x..", "....x...", "x.xxx.xx", "......x."])

    /// A bit for each drum and step, eight steps to a drum.
    @Published private(set) var pattern: UInt32
    @Published private(set) var tempo: Int
    @Published private(set) var playing = false
    @Published private(set) var failed = false
    let clock = BeatClock()
    private let defaults: UserDefaults
    private var engine: AVAudioEngine?
    private var rest: Task<Void, Never>?
    private var changes: NSObjectProtocol?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pattern = (defaults.object(forKey: "BeatBoxPattern") as? NSNumber)?.uint32Value ?? Self.firstBeat
        let saved = defaults.integer(forKey: "BeatBoxTempo")
        tempo = Self.tempos.contains(saved) ? saved : 104
        clock.set(pattern: pattern, tempo: tempo)
    }

    nonisolated static func isOn(_ pattern: UInt32, _ drum: Int, _ step: Int) -> Bool {
        pattern & (1 << UInt32(drum * steps + step)) != 0
    }

    nonisolated static func pattern(_ rows: [String]) -> UInt32 {
        var bits: UInt32 = 0
        for (drum, row) in rows.enumerated() {
            for (step, mark) in row.enumerated() where mark == "x" { bits |= 1 << UInt32(drum * steps + step) }
        }
        return bits
    }

    func toggle(_ drum: BeatDrum, _ step: Int) {
        change(to: pattern ^ (1 << UInt32(drum.rawValue * Self.steps + step)))
        // A pad sounds as it goes in, unless the beat is about to play it anyway.
        if !playing, Self.isOn(pattern, drum.rawValue, step) { sound(drum) }
    }

    func clear() { change(to: 0) }

    private func change(to next: UInt32) {
        pattern = next
        defaults.set(NSNumber(value: next), forKey: "BeatBoxPattern")
        clock.set(pattern: next, tempo: tempo)
    }

    func set(tempo next: Int) {
        let next = min(Self.tempos.upperBound, max(Self.tempos.lowerBound, next))
        guard next != tempo else { return }
        tempo = next
        clock.set(pattern: pattern, tempo: next)
    }

    func saveTempo() { defaults.set(tempo, forKey: "BeatBoxTempo") }

    func toggle() { playing ? stop() : play() }

    func play() {
        stop()
        SoundMixer.shared.stop()
        RadioTuner.shared.turnOff()
        RainSound.shared.stop()
        guard start() else { return }
        clock.run(true)
        playing = true
    }

    func stop() {
        rest?.cancel()
        rest = nil
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        clock.run(false)
        engine?.stop()
        engine = nil
        clock.reset()
        if playing { playing = false }
    }

    private func sound(_ drum: BeatDrum) {
        guard engine != nil || start() else { return }
        clock.hit(drum)
        // Let go of the sound output shortly after the last pad.
        rest?.cancel()
        rest = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self, !Task.isCancelled, !playing else { return }
            stop()
        }
    }

    private func start() -> Bool {
        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: BeatDrum.rate, channels: 1) else { return false }
        let source = AVAudioSourceNode(format: format, renderBlock: Self.renderer(clock))
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.prepare()
        do { try engine.start() } catch {
            failed = true
            return false
        }
        failed = false
        self.engine = engine
        // Headphones coming or going stop the engine. Pick the beat up again on the new output.
        changes = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                                         queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.playing { self.play() } else { self.stop() }
            }
        }
        return true
    }

    /// Built outside the main actor, because the audio thread calls it.
    private nonisolated static func renderer(_ clock: BeatClock) -> AVAudioSourceNodeRenderBlock {
        { _, _, count, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard let output = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            clock.render(into: output, count: Int(count))
            return noErr
        }
    }
}

struct BeatBoxCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var beat = BeatBox.shared
    private let chalk = CardArtwork.color(0xf4efe6)

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(BeatDrum.allCases, id: \.self) { drum in
                        Text(drum.name).font(.system(size: 11, weight: .medium)).frame(maxHeight: .infinity)
                    }
                }
                .frame(width: 34, alignment: .leading)
                .accessibilityHidden(true)
                pads.overlay { playhead }
            }
            controls.frame(height: 21)
        }
        .foregroundStyle(chalk)
        .buttonStyle(.card)
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    private func row<Pad: View>(@ViewBuilder _ pad: @escaping (Int) -> Pad) -> some View {
        // Two equal halves keep every pad the same width beside the wider gap.
        HStack(spacing: 5.5) {
            ForEach(0..<2, id: \.self) { half in
                HStack(spacing: 2.5) {
                    ForEach(0..<(BeatBox.steps / 2), id: \.self) { step in pad(half * BeatBox.steps / 2 + step) }
                }
            }
        }
    }

    private var pads: some View {
        VStack(spacing: 3) {
            ForEach(BeatDrum.allCases, id: \.self) { drum in
                row { step in
                    let on: Bool = BeatBox.isOn(beat.pattern, drum.rawValue, step)
                    Button { beat.toggle(drum, step) } label: { BeatPad(drum: drum, on: on, early: step < BeatBox.steps / 2) }
                        .accessibilityLabel("\(drum.name), step \(step + 1)")
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    /// Outlines the step that is sounding.
    private var playhead: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !beat.playing)) { _ in
            let now: Int = beat.playing ? beat.clock.step : -1
            row { step in
                RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(step == now ? 0.95 : 0), lineWidth: 1.5)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private var controls: some View {
        HStack(spacing: 6) {
            Button { beat.toggle() } label: {
                Text(beat.failed ? "No sound" : beat.playing ? "Stop" : "Play").font(.system(size: 11, weight: .bold))
                    .frame(width: 54, height: 21).foregroundStyle(CardArtwork.color(0x1c1a18))
                    .background(CardArtwork.color(beat.playing ? 0xff9d2e : 0xf4efe6), in: RoundedRectangle(cornerRadius: 6))
            }
            .help(beat.failed ? "The beat couldn’t be played. Check your sound output and try again."
                  : "Keeps playing when the card is out of sight. You can also stop it from the menu bar.")
            Slider(value: Binding(get: { Double(beat.tempo) }, set: { beat.set(tempo: Int($0.rounded())) }),
                   in: Double(BeatBox.tempos.lowerBound)...Double(BeatBox.tempos.upperBound)) { editing in
                interaction(editing)
                if !editing { beat.saveTempo() }
            }
            .controlSize(.mini).tint(CardArtwork.color(0xff9d2e))
            .keyAdjustable { step in
                beat.set(tempo: beat.tempo + step)
                beat.saveTempo()
            }
            .help("Tempo in beats per minute").accessibilityLabel("Tempo")
            .accessibilityValue("\(beat.tempo) beats per minute")
            Text("\(beat.tempo)").font(.system(size: 11, weight: .bold)).monospacedDigit()
                .frame(width: 24, alignment: .trailing).accessibilityHidden(true)
            Button { beat.clear() } label: {
                Image(systemName: "trash").font(.system(size: 10, weight: .semibold)).frame(width: 16, height: 21)
                    .contentShape(Rectangle())
            }
            .disabled(beat.pattern == 0).opacity(beat.pattern == 0 ? 0.4 : 0.85)
            .help("Clear every pad").accessibilityLabel("Clear every pad")
        }
    }
}

private struct BeatPad: View {
    let drum: BeatDrum
    let on: Bool
    let early: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3.5)
        // The two halves of the bar differ a little, which makes the third beat easy to find.
        shape.fill(CardArtwork.color(on ? drum.color : early ? 0x57524d : 0x45413d))
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.3), .black.opacity(0.35)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}
