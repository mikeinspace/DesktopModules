import AVFoundation
import os
import SwiftUI

enum SynthVoice: String, CaseIterable {
    case chip = "Chip", bells = "Bells", organ = "Organ", bass = "Bass"
    /// How quickly a note dies away once its key is up.
    var fade: Double { self == .bells ? 0.4 : 0.08 }
}

/// One note, made from plain waves a sample at a time.
struct SynthNote {
    static let rate = 44_100.0
    let voice: SynthVoice
    let pitch: Double
    private var frame = 0
    private var phase = 0.0
    private var second = 0.0
    private var low = 0.0
    private var band = 0.0
    private var level = 0.0
    private var releasedAt: Int?

    init(_ voice: SynthVoice, pitch: Double) {
        self.voice = voice
        self.pitch = pitch
    }

    /// Too quiet to hear any more.
    var finished: Bool {
        if let releasedAt { return Double(frame - releasedAt) > voice.fade * 7 * Self.rate }
        return voice == .bells && frame > Int(6 * Self.rate)
    }

    mutating func release() { if releasedAt == nil { releasedAt = frame } }

    /// Rounds off the jump in a square or saw wave, which would otherwise ring at high pitches.
    private static func smooth(_ phase: Double, _ step: Double) -> Double {
        if phase < step {
            let part = phase / step
            return part + part - part * part - 1
        }
        if phase > 1 - step {
            let part = (phase - 1) / step
            return part * part + part + part + 1
        }
        return 0
    }

    private static func square(_ phase: Double, _ step: Double) -> Double {
        (phase < 0.5 ? 1 : -1) + smooth(phase, step) - smooth((phase + 0.5).truncatingRemainder(dividingBy: 1), step)
    }

    private static func turn(_ phase: inout Double, _ step: Double) { phase = (phase + step).truncatingRemainder(dividingBy: 1) }

    /// A low-pass filter. A smaller `damping` rings more.
    private mutating func filter(_ input: Double, at cutoff: Double, damping: Double) -> Double {
        let g = tan(.pi * min(cutoff, Self.rate * 0.4) / Self.rate)
        let high = (input - (damping + g) * band - low) / (1 + g * (damping + g))
        let middle = g * high + band
        band = g * high + middle
        let out = g * middle + low
        low = g * middle + out
        return out
    }

    mutating func next() -> Double {
        let time = Double(frame) / Self.rate
        var value: Double
        var loudness: Double
        switch voice {
        case .chip:
            let sway = min(1, max(0, (time - 0.25) / 0.35)) * 0.012
            let step = pitch * (1 + sway * sin(2 * .pi * 6 * time)) / Self.rate
            Self.turn(&phase, step)
            value = filter(Self.square(phase, step) * 0.16, at: 3800, damping: 1.4)
            loudness = 0.7 + 0.3 * exp(-time / 0.1)
        case .bells:
            let depth = pitch * max(0.02, 3 * exp(-time * 4.18))
            Self.turn(&second, pitch * 3.5 / Self.rate)
            phase += (pitch + depth * sin(2 * .pi * second)) / Self.rate
            value = sin(2 * .pi * phase) * 0.34
            loudness = exp(-time / 0.7)
        case .organ:
            Self.turn(&phase, pitch * 0.5 / Self.rate)
            value = 0
            for (multiple, amount) in [(1.0, 0.1), (2, 0.16), (4, 0.09), (6, 0.06), (8, 0.04)] where pitch * multiple < Self.rate {
                value += sin(2 * .pi * phase * multiple) * amount
            }
            loudness = 1
        case .bass:
            let step = pitch * 0.5 / Self.rate
            Self.turn(&phase, step)
            Self.turn(&second, step / 2)
            let saw = (2 * phase - 1 - Self.smooth(phase, step)) * 0.22
            let cutoff = 260 + (2200 - 260) * exp(-time / 0.12)
            value = filter(saw + Self.square(second, step / 2) * 0.12, at: cutoff, damping: 0.45)
            loudness = 1
        }
        if let releasedAt { loudness *= exp(-Double(frame - releasedAt) / Self.rate / voice.fade) }
        // A few milliseconds in, and out of any jump in loudness, keep the key from clicking.
        level += (loudness - level) * (voice == .organ ? 0.003 : 0.008)
        frame += 1
        return value * level
    }
}

/// Plays notes on the audio thread and remembers the last of the sound for the card's screen.
final class SynthDesk: @unchecked Sendable {
    static let shown = 1024
    private struct State {
        var held: (id: Int, note: SynthNote)?
        var fading: [SynthNote] = []
        var wave = [Float](repeating: 0, count: SynthDesk.shown)
        var at = 0
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func press(_ id: Int, _ note: SynthNote) {
        state.withLock { state in
            Self.letGo(&state)
            state.held = (id, note)
        }
    }

    func release() { state.withLock { Self.letGo(&$0) } }

    private static func letGo(_ state: inout State) {
        guard var note = state.held?.note else { return }
        note.release()
        state.held = nil
        state.fading.append(note)
        if state.fading.count > 8 { state.fading.removeFirst() }
    }

    var silent: Bool { state.withLock { $0.held == nil && $0.fading.isEmpty } }

    /// The latest sound, oldest first.
    var wave: [Float] { state.withLock { Array($0.wave[$0.at...] + $0.wave[..<$0.at]) } }

    func reset() { state.withLock { $0 = State() } }

    func render(into output: UnsafeMutablePointer<Float>, count: Int) {
        state.withLockUnchecked { state in
            for index in 0..<count {
                var mix = 0.0
                if state.held != nil { mix += state.held!.note.next() }
                for note in state.fading.indices { mix += state.fading[note].next() }
                // Leans on loud overlaps instead of clipping them.
                let sample = Float(tanh(mix * 1.1))
                output[index] = sample
                state.wave[state.at] = sample
                state.at = (state.at + 1) % Self.shown
            }
            state.fading.removeAll(where: \.finished)
        }
    }
}

/// One synth for the whole app. It plays along with the mixer, radio and beat box.
@MainActor
final class PocketSynth: ObservableObject {
    static let shared = PocketSynth()
    static let octaves = -2...2
    static let whites = [0, 2, 4, 5, 7, 9, 11, 12]
    /// Black keys, each with the white key it stands before.
    static let blacks: [(key: Int, before: Int)] = [(1, 1), (3, 2), (6, 4), (8, 5), (10, 6)]
    static let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

    @Published private(set) var voice: SynthVoice
    @Published private(set) var octave: Int
    @Published private(set) var down: Int?
    @Published private(set) var sounding = false
    @Published private(set) var failed = false
    let desk = SynthDesk()
    /// The key that arrow keys step from.
    private var step = -1
    private var engine: AVAudioEngine?
    private var rest: Task<Void, Never>?
    private var tapped: Task<Void, Never>?
    private var changes: NSObjectProtocol?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        voice = defaults.string(forKey: "PocketSynthVoice").flatMap(SynthVoice.init(rawValue:)) ?? .chip
        octave = min(Self.octaves.upperBound, max(Self.octaves.lowerBound, defaults.integer(forKey: "PocketSynthOctave")))
    }

    nonisolated static func pitch(_ key: Int, octave: Int) -> Double { 261.63 * pow(2, Double(key) / 12 + Double(octave)) }

    /// The key under a point, given as fractions of the keyboard.
    static func key(at x: Double, _ y: Double) -> Int {
        if y < 0.6, let black = blacks.first(where: { abs(x - Double($0.before) / 8) < 0.04 }) { return black.key }
        return whites[min(7, max(0, Int((x * 8).rounded(.down))))]
    }

    func choose(_ next: SynthVoice) {
        voice = next
        defaults.set(next.rawValue, forKey: "PocketSynthVoice")
    }

    func shift(_ change: Int) {
        let next = octave + change
        guard Self.octaves.contains(next) else { return }
        octave = next
        defaults.set(next, forKey: "PocketSynthOctave")
    }

    func press(_ key: Int) {
        tapped?.cancel()
        guard down != key else { return }
        down = key
        step = key
        rest?.cancel()
        guard engine != nil || start() else { return }
        desk.press(key, SynthNote(voice, pitch: Self.pitch(key, octave: octave)))
        if !sounding { sounding = true }
    }

    func release() {
        guard down != nil else { return }
        down = nil
        desk.release()
        // Let go of the sound output once the last note has died away.
        rest?.cancel()
        rest = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, !Task.isCancelled else { return }
                if self.desk.silent { return self.stop() }
            }
        }
    }

    /// Plays a short note without a pointer, up or down from the last one.
    func tap(_ change: Int) {
        let key = min(12, max(0, step + change))
        release()
        press(key)
        tapped = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled { self?.release() }
        }
    }

    func stop() {
        rest?.cancel()
        rest = nil
        tapped?.cancel()
        tapped = nil
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        engine?.stop()
        engine = nil
        desk.reset()
        if down != nil { down = nil }
        if sounding { sounding = false }
    }

    private func start() -> Bool {
        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: SynthNote.rate, channels: 1) else { return false }
        let source = AVAudioSourceNode(format: format, renderBlock: Self.renderer(desk))
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.prepare()
        do { try engine.start() } catch {
            failed = true
            return false
        }
        failed = false
        self.engine = engine
        // Headphones coming or going stop the engine. The next key starts it on the new output.
        changes = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                                         queue: .main) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
        return true
    }

    /// Built outside the main actor, because the audio thread calls it.
    private nonisolated static func renderer(_ desk: SynthDesk) -> AVAudioSourceNodeRenderBlock {
        { _, _, count, list in
            let buffers = UnsafeMutableAudioBufferListPointer(list)
            guard let output = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            desk.render(into: output, count: Int(count))
            return noErr
        }
    }
}

struct PocketSynthCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var synth = PocketSynth.shared
    private let dark = CardArtwork.color(0x3a372f)
    /// The case is pale unless the card has its own dark surface.
    private var ink: Color { CardLayout.override(.pocketSynth)?.usesPanelStyle != false ? CardArtwork.color(0x25231e) : .white }

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 7) {
                screen
                octaves
            }
            .frame(height: 24)
            voices.frame(height: 21)
            SynthKeys(down: synth.down)
                .overlay { keyboard }
        }
        .padding(.horizontal, 9).padding(.bottom, 7)
        .onDisappear { synth.stop() }
    }

    private var screen: some View {
        HStack(spacing: 4) {
            Text(label).font(.system(size: 11, weight: .bold, design: .monospaced)).lineLimit(1).fixedSize()
            CalmTimeline(running: synth.sounding) { _ in SynthScope(wave: synth.sounding ? synth.desk.wave : SynthScope.resting) }
        }
        .padding(.leading, 7).padding(.trailing, 2)
        .foregroundStyle(CardArtwork.color(0x1f2b12))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CardArtwork.color(0xb9cf7e), in: RoundedRectangle(cornerRadius: 4))
        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.black.opacity(0.25), lineWidth: 1) }
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
        .help(synth.failed ? "The note couldn’t be played. Check your sound output and try again." : "")
    }

    private var label: String {
        if synth.failed { return "No sound" }
        return synth.down.map { PocketSynth.names[$0 % 12] } ?? synth.voice.rawValue
    }

    private var octaves: some View {
        HStack(spacing: 4) {
            octaveButton("minus", "Octave down", -1)
            Text("Octave \(synth.octave + 4)").font(.system(size: 11, weight: .semibold)).foregroundStyle(ink).monospacedDigit().fixedSize()
            octaveButton("plus", "Octave up", 1)
        }
        .buttonStyle(.card)
    }

    private func octaveButton(_ icon: String, _ label: String, _ change: Int) -> some View {
        let enabled: Bool = PocketSynth.octaves.contains(synth.octave + change)
        return Button { synth.shift(change) } label: {
            Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(dark, in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }
        .disabled(!enabled).opacity(enabled ? 1 : 0.5).help(label).accessibilityLabel(label)
    }

    private var voices: some View {
        HStack(spacing: 3) {
            ForEach(SynthVoice.allCases, id: \.self) { voice in
                let chosen: Bool = voice == synth.voice
                Button { synth.choose(voice) } label: {
                    Text(voice.rawValue).font(.system(size: 11, weight: .bold))
                        .foregroundStyle(chosen ? .white : CardArtwork.color(0x25231e))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(chosen ? CardArtwork.color(0xc9431d) : CardArtwork.color(0xf4f1e9), in: RoundedRectangle(cornerRadius: 4))
                        .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.black.opacity(chosen ? 0 : 0.2), lineWidth: 0.8) }
                        .contentShape(Rectangle())
                }
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .buttonStyle(.card)
    }

    private func play(_ point: CGPoint, in size: CGSize) {
        synth.press(PocketSynth.key(at: point.x / max(1, size.width), point.y / max(1, size.height)))
    }

    private var keyboard: some View {
        GeometryReader { proxy in
            Color.clear.pressing(active: interaction, down: { play($0, in: proxy.size) }, moved: { play($0, in: proxy.size) }, up: { synth.release() })
        }
        .keyAdjustable { synth.tap($0) }
        .help("Press a key, or drag across them")
        .accessibilityElement().accessibilityLabel("Keyboard")
        .accessibilityValue(synth.down.map { PocketSynth.names[$0 % 12] } ?? "")
        .accessibilityAdjustableAction { synth.tap($0 == .increment ? 1 : -1) }
    }
}

private struct SynthScope: View {
    let wave: [Float]
    static let resting: [Float] = (0..<SynthDesk.shown).map { sin(Float($0) / 19) < 0 ? -0.16 : 0.16 }

    var body: some View {
        Canvas { context, size in
            // Starting where the wave crosses zero keeps the picture still.
            let start = (0..<500).first { wave[$0] <= 0 && wave[$0 + 1] > 0 } ?? 0
            let line = Path { path in
                for column in 0...120 {
                    let height = CGFloat(max(-0.24, min(0.24, wave[start + column * 4]))) * size.height * 1.8
                    let point = CGPoint(x: CGFloat(column) / 120 * size.width, y: size.height / 2 - height)
                    if column == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            context.stroke(line, with: .color(CardArtwork.color(0x1f2b12).opacity(0.6)), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
        }
    }
}

private struct SynthKeys: View {
    let down: Int?

    var body: some View {
        Canvas { context, size in
            context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 4), with: .color(CardArtwork.color(0x17161a)))
            let wide = (size.width - 1.2) / 8
            for (index, key) in PocketSynth.whites.enumerated() {
                let pressed = key == down
                let area = CGRect(x: 1.2 + CGFloat(index) * wide, y: 1.2, width: wide - 1.2, height: size.height - 2.4)
                context.fill(Path(roundedRect: area, cornerRadius: 3), with: .color(CardArtwork.color(pressed ? 0xd99a55 : 0xc9c9c4)))
                let top = CGRect(x: area.minX, y: area.minY, width: area.width, height: area.height - (pressed ? 1 : 3))
                context.fill(Path(roundedRect: top, cornerRadius: 3), with: .color(CardArtwork.color(pressed ? 0xffd9a8 : 0xfcfcfa)))
            }
            for black in PocketSynth.blacks {
                let pressed = black.key == down
                let area = CGRect(x: size.width * CGFloat(black.before) / 8 - size.width * 0.038, y: 0, width: size.width * 0.076, height: size.height * 0.6)
                context.fill(Path(roundedRect: area.offsetBy(dx: 0, dy: 1), cornerRadius: 2.5), with: .color(.black.opacity(0.35)))
                context.fill(Path(roundedRect: area, cornerRadius: 2.5), with: .color(CardArtwork.color(pressed ? 0xa8330f : 0x050506)))
                let top = CGRect(x: area.minX, y: 0, width: area.width, height: area.height - (pressed ? 1 : 2.5))
                context.fill(Path(roundedRect: top, cornerRadius: 2.5), with: .color(CardArtwork.color(pressed ? 0xe4572e : 0x2a2a30)))
            }
        }
        .accessibilityHidden(true)
    }
}
