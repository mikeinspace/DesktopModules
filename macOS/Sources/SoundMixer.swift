import AVFoundation
import os
import SwiftUI

/// Original tunes, bundled as stems that loop together. MixStems.py plays and writes them.
enum MixerTune: String, CaseIterable, Identifiable {
    case dusk = "Dusk"
    case strut = "Strut"
    case drift = "Drift"

    static let rate = 44_100
    /// The same loop runs on past both ends of each file, so any decoder padding falls outside the cut.
    static let margin = rate / 2
    private static let beats = 32

    var id: Self { self }
    var beatsPerMinute: Int {
        switch self {
        case .dusk: 75
        case .strut: 100
        case .drift: 80
        }
    }
    var stems: [String] {
        switch self {
        case .dusk: ["Drums", "Bass", "Keys", "Vibes"]
        case .strut: ["Drums", "Bass", "Guitar", "Horns"]
        case .drift: ["Drums", "Bass", "Piano", "Strings"]
        }
    }
    var frames: Int { Self.beats * 60 * Self.rate / beatsPerMinute }

    func url(_ stem: String) -> URL? {
        Bundle.main.url(forResource: "\(rawValue)-\(stem)", withExtension: "m4a", subdirectory: "Stems")
    }

    /// One exact pass of a stem.
    func loop(_ stem: String) throws -> AVAudioPCMBuffer {
        guard let url = url(stem) else { throw CocoaError(.fileNoSuchFile) }
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        let length = AVAudioFrameCount(frames)
        guard Int(format.sampleRate) == Self.rate, Int(file.length) >= frames + Self.margin,
              let whole = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)),
              let loop = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: length) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try file.read(into: whole)
        guard Int(whole.frameLength) >= frames + Self.margin,
              let source = whole.floatChannelData, let target = loop.floatChannelData else {
            throw CocoaError(.fileReadCorruptFile)
        }
        for channel in 0..<Int(format.channelCount) {
            target[channel].update(from: source[channel] + Self.margin, count: frames)
        }
        loop.frameLength = length
        return loop
    }
}

/// The level behind the needle. The audio thread writes it and the card reads it.
final class MixerMeter: @unchecked Sendable {
    private let level = OSAllocatedUnfairLock(initialState: Float(0))

    /// 0 to 1 over the range the needle covers.
    var value: Double {
        let loudest = level.withLock { $0 }
        guard loudest > 0 else { return 0 }
        return Self.position(loudest)
    }

    static func position(_ level: Float) -> Double {
        let decibels = 20 * log10(Double(max(level, 0.000_01)))
        return min(1, max(0, (decibels + 36) / 33))
    }

    func reset() { level.withLock { $0 = 0 } }

    func attach(to node: AVAudioNode) {
        node.installTap(onBus: 0, bufferSize: 2048, format: nil) { [self] buffer, _ in
            guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var sum: Float = 0
            for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
            let loudness = (sum / Float(buffer.frameLength)).squareRoot()
            level.withLock { $0 = max(loudness, $0 * 0.82) }
        }
    }
}

/// One mix for the whole app, so the Island and every desktop module move the same faders.
/// It keeps playing when the Island closes. The menu bar can stop it too.
@MainActor
final class SoundMixer: ObservableObject {
    static let shared = SoundMixer()
    private struct Loops: @unchecked Sendable { let buffers: [AVAudioPCMBuffer] }

    @Published private(set) var tune: MixerTune
    @Published private(set) var levels: [Double]
    @Published private(set) var playing = false
    @Published private(set) var failed = false
    let meter = MixerMeter()
    private let defaults: UserDefaults
    private var engine: AVAudioEngine?
    private var players: [AVAudioPlayerNode] = []
    private var loading: Task<Void, Never>?
    private var changes: NSObjectProtocol?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        tune = defaults.string(forKey: "MixerTune").flatMap(MixerTune.init(rawValue:)) ?? .dusk
        let saved = defaults.array(forKey: "MixerLevels") as? [Double] ?? []
        levels = saved.count == 4 ? saved.map { min(1, max(0, $0)) } : [0.75, 0.75, 0.75, 0.75]
    }

    /// Faders feel even when gain follows the square of their travel.
    static func gain(_ level: Double) -> Float { Float(level * level) }

    func set(_ channel: Int, to level: Double) {
        guard levels.indices.contains(channel) else { return }
        levels[channel] = min(1, max(0, level))
        if players.indices.contains(channel) { players[channel].volume = Self.gain(levels[channel]) }
    }

    func saveLevels() { defaults.set(levels, forKey: "MixerLevels") }

    func choose(_ next: MixerTune) {
        guard next != tune else { return }
        tune = next
        defaults.set(next.rawValue, forKey: "MixerTune")
        if playing { play() }
    }

    func toggle() { playing ? stop() : play() }

    func play() {
        stop()
        CardSound.stopAll(except: .mixer)
        playing = true
        failed = false
        let tune = tune
        loading = Task { [weak self] in
            let loops = await Task.detached(priority: .userInitiated) {
                (try? tune.stems.map { try tune.loop($0) }).map(Loops.init)
            }.value
            guard let self, !Task.isCancelled else { return }
            guard let loops, start(loops.buffers) else {
                stop()
                failed = true
                return
            }
        }
    }

    func stop() {
        loading?.cancel()
        loading = nil
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        players.forEach { $0.stop() }
        players = []
        engine?.mainMixerNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        meter.reset()
        if playing { playing = false }
    }

    private func start(_ loops: [AVAudioPCMBuffer]) -> Bool {
        let engine = AVAudioEngine()
        var nodes: [AVAudioPlayerNode] = []
        for (channel, loop) in loops.enumerated() {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: loop.format)
            node.volume = Self.gain(levels[channel])
            nodes.append(node)
        }
        meter.attach(to: engine.mainMixerNode)
        engine.prepare()
        do { try engine.start() } catch {
            engine.mainMixerNode.removeTap(onBus: 0)
            return false
        }
        // One start time and equal lengths keep the stems together for as long as they play.
        let begin = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.12))
        for (node, loop) in zip(nodes, loops) {
            node.scheduleBuffer(loop, at: nil, options: .loops, completionHandler: nil)
            node.play(at: begin)
        }
        self.engine = engine
        players = nodes
        // Headphones coming or going stop the engine. Pick the tune up again on the new output.
        changes = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                                         queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.playing else { return }
                self.play()
            }
        }
        return true
    }
}

struct SoundMixerCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var mixer = SoundMixer.shared
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.cardExtraHeight) private var extra
    @Environment(\.cardsResting) private var resting

    var body: some View {
        GeometryReader { proxy in
            let narrow: Bool = proxy.size.width < 203
            HStack(spacing: narrow ? 4 : 6) {
                faders
                VStack(spacing: 4) {
                    needle
                    tuneMenu
                    playButton(narrow: narrow)
                }
                .frame(width: narrow ? 40 : 46)
            }
            .padding(.horizontal, narrow ? 7 : 9)
        }
        .padding(.bottom, 8)
    }

    /// The names share one size, the largest at which all of them fit.
    private var faders: some View {
        ViewThatFits(in: .horizontal) {
            faderRow(textSize: 11, shrinks: false)
            faderRow(textSize: 10, shrinks: false)
            faderRow(textSize: 9.5, shrinks: false)
            faderRow(textSize: 8.5, shrinks: false)
            faderRow(textSize: 8.5, shrinks: true)
        }
        .padding(.vertical, 4).padding(.horizontal, 2)
        .background(CardArtwork.color(0x1b1d1f), in: RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.5), lineWidth: 1) }
    }

    private func faderRow(textSize: CGFloat, shrinks: Bool) -> some View {
        ColumnRow(sizing: .natural) {
            ForEach(Array(mixer.tune.stems.enumerated()), id: \.offset) { channel, stem in
                MixerFader(name: stem, textSize: textSize, shrinks: shrinks, level: mixer.levels[channel], set: { mixer.set(channel, to: $0) }) { active in
                    interaction(active)
                    if !active { mixer.saveLevels() }
                }
            }
        }
    }

    private var needle: some View {
        TimelineView(.animation(minimumInterval: 1 / 15, paused: resting || !mixer.playing || !motion || reducedMotion)) { _ in
            MixerNeedle(value: mixer.playing ? mixer.meter.value : 0)
        }
        .accessibilityHidden(true)
    }

    private var tuneMenu: some View {
        Menu {
            ForEach(MixerTune.allCases) { tune in
                Button {
                    mixer.choose(tune)
                } label: {
                    if tune == mixer.tune { Label(tune.rawValue, systemImage: "checkmark") } else { Text(tune.rawValue) }
                }
            }
        } label: {
            Text(mixer.failed ? "No sound" : mixer.tune.rawValue).font(.system(size: 11, weight: .semibold))
        }
        .menuStyle(.borderlessButton).fixedSize()
        .tint(CardArtwork.color(0xe9e6df))
        .help(mixer.failed ? "The tune couldn’t be played. Check your sound output and try again." : "Choose a tune")
        .accessibilityLabel("Tune").accessibilityValue(mixer.tune.rawValue)
    }

    private func playButton(narrow: Bool) -> some View {
        Button { mixer.toggle() } label: {
            HStack(spacing: 3) {
                Image(systemName: mixer.playing ? "stop.fill" : "play.fill").font(.system(size: 9))
                if !narrow { Text(mixer.playing ? "Stop" : "Play").font(.system(size: 11, weight: .bold)) }
            }
            .frame(maxWidth: .infinity, minHeight: 21 + extra / 3)
            .foregroundStyle(CardArtwork.color(0x1b1d1f))
            .background(CardArtwork.color(mixer.playing ? 0xffb454 : 0xe9e6df), in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.card)
        .accessibilityLabel(mixer.playing ? "Stop" : "Play")
        .help("Keeps playing when the card is out of sight. You can also stop it from the menu bar.")
    }
}

private struct MixerNeedle: View {
    let value: Double
    @Environment(\.cardExtraHeight) private var extra

    var body: some View {
        Canvas { context, size in
            let pivot = CGPoint(x: size.width / 2, y: size.height - 5 - extra * 1.2)
            let radius: CGFloat = min(size.width / 2 - 5, size.height - 12)
            func point(_ degrees: Double, _ distance: CGFloat) -> CGPoint {
                let angle = degrees * .pi / 180
                return CGPoint(x: pivot.x + CGFloat(sin(angle)) * distance, y: pivot.y - CGFloat(cos(angle)) * distance)
            }
            func arc(_ from: Double, _ to: Double) -> Path {
                Path { $0.addArc(center: pivot, radius: radius, startAngle: .degrees(from - 90),
                                 endAngle: .degrees(to - 90), clockwise: false) }
            }
            let ink = CardArtwork.color(0x3a2c10)
            context.stroke(arc(-48, 48), with: .color(ink), lineWidth: 1)
            context.stroke(arc(26, 48), with: .color(CardArtwork.color(0xc8321e)), lineWidth: 2.5)
            for degrees in stride(from: -48.0, through: 48, by: 16) {
                context.stroke(Path { $0.move(to: point(degrees, radius)); $0.addLine(to: point(degrees, radius + 3)) },
                               with: .color(ink), lineWidth: 1)
            }
            context.stroke(Path { $0.move(to: pivot); $0.addLine(to: point(-48 + 96 * value, radius - 1)) },
                           with: .color(CardArtwork.color(0x1d1608)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: pivot.x - 3.5, y: pivot.y - 3.5, width: 7, height: 7)),
                         with: .color(CardArtwork.color(0x26282b)))
        }
        .background(LinearGradient(colors: [CardArtwork.color(0xf8e8bf), CardArtwork.color(0xe6cd92)],
                                   startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.black.opacity(0.35), lineWidth: 1) }
    }
}

private struct MixerFader: View {
    let name: String
    let textSize: CGFloat
    let shrinks: Bool
    let level: Double
    let set: (Double) -> Void
    let active: (Bool) -> Void
    @State private var dragging = false
    private let cap = CGSize(width: 18, height: 11)

    var body: some View {
        VStack(spacing: 1) {
            GeometryReader { proxy in
                let travel: CGFloat = max(1, proxy.size.height - cap.height)
                ZStack(alignment: .top) {
                    track(proxy.size)
                    capView.offset(y: travel * CGFloat(1 - level))
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                    if !dragging { dragging = true; active(true) }
                    set(1 - Double((event.location.y - cap.height / 2) / travel))
                }.onEnded { _ in
                    dragging = false
                    active(false)
                })
            }
            Text(name).font(.system(size: textSize, weight: .medium)).foregroundStyle(CardArtwork.color(0xe9e6df))
                .lineLimit(1).minimumScaleFactor(shrinks ? 0.7 : 1)
                .fixedSize(horizontal: !shrinks, vertical: false)
        }
        .frame(maxWidth: .infinity)
        .keyAdjustable { step in
            set(level + Double(step) * 0.1)
            active(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) level")
        .accessibilityValue("\(Int((level * 100).rounded())) percent")
        .accessibilityAdjustableAction { direction in
            set(level + (direction == .increment ? 0.1 : -0.1))
            active(false)
        }
    }

    private func track(_ size: CGSize) -> some View {
        Canvas { context, size in
            let middle = size.width / 2
            let travel = size.height - cap.height
            for step in 0..<5 {
                let y = cap.height / 2 + travel * CGFloat(step) / 4
                let length: CGFloat = step.isMultiple(of: 2) ? 5 : 3
                for x in [middle - 6 - length, middle + 6] {
                    context.fill(Path(CGRect(x: x, y: y - 0.5, width: length, height: 1)),
                                 with: .color(CardArtwork.color(0x6d7276)))
                }
            }
            context.fill(Path(roundedRect: CGRect(x: middle - 1.5, y: 2, width: 3, height: size.height - 4), cornerRadius: 1.5),
                         with: .color(.black))
        }
    }

    private var capView: some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(LinearGradient(colors: [CardArtwork.color(0xf6f6f4), CardArtwork.color(0x9da1a4)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay { Rectangle().fill(CardArtwork.color(0xc8321e)).frame(height: 1.5) }
            .frame(width: cap.width, height: cap.height)
            .shadow(color: .black.opacity(0.6), radius: 1.5, y: 1.5)
    }
}
