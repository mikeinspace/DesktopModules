import AVFoundation
import os
import SwiftUI

/// The card sounds that keep playing. Only one plays at a time.
@MainActor
enum CardSound: CaseIterable {
    case mixer, radio, beatBox, rain, metronome, musicBox

    static func stopAll(except keep: CardSound? = nil) {
        for sound in allCases where sound != keep { sound.stop() }
    }

    private func stop() {
        switch self {
        case .mixer: SoundMixer.shared.stop()
        case .radio: RadioTuner.shared.turnOff()
        case .beatBox: BeatBox.shared.stop()
        case .rain: RainSound.shared.stop()
        case .metronome: Metronome.shared.stop()
        case .musicBox: MusicBox.shared.stop()
        }
    }
}

/// Plays fading notes in step for the metronome and music box. It counts on the audio thread, which keeps time however
/// busy the app is.
final class StepClock: @unchecked Sendable {
    static let rate = 44_100.0
    /// The same note can ring this many times at once.
    private static let echoes = 3

    private struct Orders {
        /// A bit for each sound, for each step.
        var steps: [UInt32] = [0]
        var stepFrames = 1
        var running = false
        var fading = false
        var hits: UInt32 = 0
        var step = -1
        var part = 0.0
    }

    private struct Voice {
        var age = Int.max
    }

    private let orders = OSAllocatedUnfairLock(initialState: Orders())
    private let sounds: [[Float]]
    // Only the audio thread touches these while an engine runs.
    private var voices: [Voice]
    private var turns: [Int]
    private var frame = 0
    private var level: Float = 1

    init(sounds: [[Float]]) {
        self.sounds = sounds
        voices = Array(repeating: Voice(), count: sounds.count * Self.echoes)
        turns = Array(repeating: 0, count: sounds.count)
    }

    /// The step now sounding, or -1, and how much of it has passed.
    var now: (step: Int, part: Double) { orders.withLock { $0.running ? ($0.step, $0.part) : (-1, 0) } }

    func set(steps: [UInt32], tempo: Int) {
        orders.withLock {
            $0.steps = steps.isEmpty ? [0] : steps
            $0.stepFrames = max(1, Int(Self.rate * 60) / max(1, tempo))
        }
    }

    func hit(_ sound: Int) { orders.withLock { $0.hits |= 1 << UInt32(sound) } }

    func run() {
        orders.withLock {
            $0.running = true
            $0.fading = false
            $0.step = -1
        }
    }

    /// Ends the steps and quickly fades what still rings.
    func fade() {
        orders.withLock {
            $0.running = false
            $0.fading = true
            $0.step = -1
        }
    }

    /// Call only while no engine is rendering.
    func reset() {
        for index in voices.indices { voices[index].age = .max }
        frame = 0
        level = 1
        orders.withLock {
            $0.hits = 0
            $0.running = false
            $0.fading = false
            $0.step = -1
        }
    }

    private func strike(_ mask: UInt32) {
        for sound in sounds.indices where mask & (1 << UInt32(sound)) != 0 {
            voices[sound * Self.echoes + turns[sound]].age = 0
            turns[sound] = (turns[sound] + 1) % Self.echoes
        }
    }

    func render(into output: UnsafeMutablePointer<Float>, count: Int) {
        var now = orders.withLock { state in
            let copy = state
            state.hits = 0
            return copy
        }
        let started = now.step
        if now.step < 0 { frame = 0 }
        strike(now.hits)
        for index in 0..<count {
            if now.running {
                // A faster tempo can leave the count past the end of the step.
                if frame >= now.stepFrames { frame = 0 }
                if frame == 0 {
                    now.step = (now.step + 1) % now.steps.count
                    strike(now.steps[now.step])
                }
                frame += 1
            }
            var mix: Float = 0
            for slot in voices.indices {
                let sound = slot / Self.echoes
                let age = voices[slot].age
                guard age < sounds[sound].count else { continue }
                mix += sounds[sound][age]
                voices[slot].age = age + 1
            }
            if now.fading { level *= 0.998 } else if level < 1 { level = min(1, level + 0.002) }
            output[index] = max(-1, min(1, mix * level))
        }
        let step = now.step
        let part = Double(frame) / Double(now.stepFrames)
        // A stop or restart during this buffer wins over the step it reached.
        orders.withLock {
            guard $0.running, $0.step == started else { return }
            $0.step = step
            $0.part = min(1, part)
        }
    }

    /// Sine waves that fade together, each a frequency, a loudness and a length in seconds.
    static func bell(_ tones: [(note: Double, loud: Double, length: Double)]) -> [Float] {
        let frames = Int((tones.map(\.length).max() ?? 0) * rate)
        return (0..<frames).map { frame in
            let time = Double(frame) / rate
            var value = 0.0
            for tone in tones where time < tone.length {
                // Down to a thousandth of its loudness by the end.
                value += sin(2 * .pi * tone.note * time) * tone.loud * exp(-6.9 * time / tone.length)
            }
            return Float(value * min(1, time * 500))
        }
    }
}

/// Runs a step clock. Like the mixer, it plays on when its card is out of sight.
@MainActor
class StepPlayer: ObservableObject {
    @Published private(set) var playing = false
    @Published private(set) var failed = false
    let clock: StepClock
    private let kind: CardSound
    private var engine: AVAudioEngine?
    private var rest: Task<Void, Never>?
    private var changes: NSObjectProtocol?

    init(_ kind: CardSound, sounds: [[Float]]) {
        self.kind = kind
        clock = StepClock(sounds: sounds)
    }

    func toggle() { playing ? stop() : play() }

    func play() {
        CardSound.stopAll(except: kind)
        letGo()
        guard start() else { return }
        clock.run()
        playing = true
    }

    func stop() {
        guard playing else { return }
        playing = false
        clock.fade()
        finish(after: 0.2)
    }

    /// One sound on its own.
    func strike(_ sound: Int) {
        if engine == nil {
            guard start() else { return }
        }
        clock.hit(sound)
        // Let go of the sound output shortly after the last one.
        finish(after: 1.6)
    }

    private func finish(after seconds: Double) {
        rest?.cancel()
        rest = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, !Task.isCancelled, !playing else { return }
            letGo()
        }
    }

    private func letGo() {
        rest?.cancel()
        rest = nil
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        engine?.stop()
        engine = nil
        clock.reset()
        if playing { playing = false }
    }

    private func start() -> Bool {
        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: StepClock.rate, channels: 1) else { return false }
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
                if self.playing { self.play() } else { self.letGo() }
            }
        }
        return true
    }

    /// Built outside the main actor, because the audio thread calls it.
    private nonisolated static func renderer(_ clock: StepClock) -> AVAudioSourceNodeRenderBlock {
        { _, _, count, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard let output = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            clock.render(into: output, count: Int(count))
            return noErr
        }
    }
}
