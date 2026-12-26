import AVFoundation
import CoreImage
import SwiftUI

/// Rain on a fogged window over a street at dusk. Wiping the glass clears it for a while.
struct RainGlass {
    struct Drop: Equatable {
        var x: Double, y: Double
        var radius: Double
        var speed = 0.0
        /// Seconds until it grows or starts to run.
        var rest: Double
    }

    struct Wipe: Equatable {
        let from: CGPoint, to: CGPoint
        let width: Double
        var strength = 1.0
    }

    static let width = 224.0, height = 140.0
    static let size = CGSize(width: width, height: height)
    private(set) var drops: [Drop] = (0..<110).map { _ in RainGlass.fresh() }
    private(set) var streaks: [(x: Double, y: Double, speed: Double)] = (0..<46).map { _ in
        (.random(in: 0...224), .random(in: 0...140), .random(in: 150...240))
    }

    private static func fresh(down: ClosedRange<Double> = 0...140) -> Drop {
        Drop(x: .random(in: 2...222), y: .random(in: down), radius: .random(in: 0.7...2), rest: .random(in: 0...9))
    }

    /// Moves the rain on and returns the trails that running drops leave in the fog.
    mutating func advance(_ time: Double, heavy: Bool) -> [Wipe] {
        guard time > 0 else { return [] }
        let height = Self.height
        var trails: [Wipe] = []
        for index in drops.indices {
            var drop = drops[index]
            drop.rest -= time * (heavy ? 2.6 : 1)
            if drop.rest < 0, drop.radius < 1.5 {
                drop.radius += 0.5
                drop.rest = .random(in: 1...8)
            }
            if drop.rest < 0 {
                drop.speed += (.random(in: 10...55) - drop.speed) * time * 3
                let start = CGPoint(x: drop.x, y: drop.y)
                drop.y += drop.speed * time * drop.radius / 2
                drop.x += sin(drop.y / 6) * 0.05
                trails.append(Wipe(from: start, to: CGPoint(x: drop.x, y: drop.y), width: drop.radius * 1.2, strength: 0.45))
                // It takes in the still drops on its way.
                for other in drops.indices where other != index && drops[other].rest > 0 {
                    guard abs(drops[other].x - drop.x) < drop.radius + 0.6, abs(drops[other].y - drop.y) < 3 else { continue }
                    drop.radius = min(3.4, drop.radius + 0.25)
                    drops[other] = Self.fresh()
                    drops[other].radius = 0.7
                }
                if .random(in: 0..<1) < time * 0.35 {
                    drop.rest = .random(in: 0.4...3)
                    drop.speed = 0
                }
                if drop.y > height + 5 { drop = Self.fresh(down: 0...(height * 0.7)) }
            }
            drops[index] = drop
        }
        for index in streaks.indices where heavy || index.isMultiple(of: 2) {
            streaks[index].y += streaks[index].speed * time
            if streaks[index].y > height { streaks[index] = (.random(in: 0...244), -14, streaks[index].speed) }
        }
        return trails
    }

    /// Water gathers at the end of a wipe and runs down.
    mutating func gather(at point: CGPoint) {
        for shift in [-5.0, 4] {
            let index = Int.random(in: drops.indices)
            drops[index] = Drop(x: Double(point.x) + shift, y: Double(point.y) + 8, radius: 2.4, speed: 6, rest: -0.1)
        }
    }
}

/// One window for the whole app.
@MainActor
final class RainSession {
    struct Frame {
        let glass: RainGlass
        let fog: CGImage?
    }

    static let shared = RainSession()
    private static let fine: CGFloat = 3
    private(set) var glass = RainGlass()
    private let fog = Bitmap.context(672, 420)
    private var clock = CalmClock()
    private var sinceFog = 0.0
    private var finger: CGPoint?

    init() {
        fog?.scaleBy(x: Self.fine, y: Self.fine)
        fog?.setLineCap(.round)
        breathe(1)
        // A first wipe shows what the pointer does.
        let curve = (0..<30).map { CGPoint(x: 34 + Double($0) * 5.2, y: 82 + sin(Double($0) / 4.6) * 17) }
        for (from, to) in zip(curve, curve.dropFirst()) { erase(RainGlass.Wipe(from: from, to: to, width: 21)) }
    }

    func frame(at date: Date, heavy: Bool) -> Frame {
        let time = clock.step(to: date)
        for trail in glass.advance(time, heavy: heavy) { erase(trail) }
        sinceFog += time
        if sinceFog > (heavy ? 0.25 : 0.5) {
            sinceFog = 0
            breathe(0.02)
        }
        return Frame(glass: glass, fog: fog?.makeImage())
    }

    func press(_ point: CGPoint) {
        finger = point
        erase(RainGlass.Wipe(from: point, to: CGPoint(x: point.x + 0.1, y: point.y), width: 19))
    }

    func wipe(to point: CGPoint) {
        if let finger { erase(RainGlass.Wipe(from: finger, to: point, width: 19)) }
        finger = point
    }

    func release() {
        if let finger { glass.gather(at: finger) }
        finger = nil
    }

    /// Fogs the glass over a little, or all at once.
    private func breathe(_ amount: CGFloat) {
        guard let fog, let steam = Self.steam else { return }
        fog.saveGState()
        // Pictures are drawn upright only in Core Graphics' own direction.
        fog.translateBy(x: 0, y: RainGlass.size.height)
        fog.scaleBy(x: 1, y: -1)
        fog.setAlpha(amount)
        fog.draw(steam, in: CGRect(origin: .zero, size: RainGlass.size))
        fog.restoreGState()
    }

    private func erase(_ wipe: RainGlass.Wipe) {
        guard let fog else { return }
        fog.setBlendMode(.destinationOut)
        for (spread, opacity) in [(1.25, 0.35), (1, 1)] {
            fog.setStrokeColor(CGColor(gray: 0, alpha: opacity * wipe.strength))
            fog.setLineWidth(wipe.width * spread)
            fog.beginPath()
            fog.move(to: wipe.from)
            fog.addLine(to: wipe.to)
            fog.strokePath()
        }
        fog.setBlendMode(.normal)
    }

    // MARK: Scenery

    static let street: CGImage? = {
        guard let context = Bitmap.context(672, 420) else { return nil }
        context.scaleBy(x: fine, y: fine)
        let width = RainGlass.width, height = RainGlass.height
        let sky = [Bitmap.color(0x16213f), Bitmap.color(0x4b4a78), Bitmap.color(0xb0677a), Bitmap.color(0x3a2b46)]
        if let gradient = CGGradient(colorsSpace: Bitmap.space, colors: sky as CFArray, locations: [0, 0.55, 0.8, 1]) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: height), options: [])
        }
        /// The same buildings every time, without a list of them.
        func chance(_ value: Double) -> Double {
            let wave = sin(value) * 43758.5
            return wave - wave.rounded(.down)
        }
        func row(_ shade: UInt32, top: Double, seed: Double, lit: Double) {
            var x = -6.0
            var number = 1.0
            while x < width {
                let wide = 18 + chance(number * 3.1 * seed) * 20, high = top + chance(number * 7.7 * seed) * 34
                context.setFillColor(Bitmap.color(shade))
                context.fill(CGRect(x: x, y: high, width: wide, height: height - high))
                if chance(number * 5.3 * seed) > 0.6 { context.fill(CGRect(x: x + wide / 2, y: high - 9, width: 1.2, height: 9)) }
                for y in stride(from: high + 5, to: height - 22, by: 7) {
                    for across in stride(from: x + 3.5, to: x + wide - 5, by: 6) {
                        let on = chance(across * 12.9 + y * 78.2)
                        guard on < lit else { continue }
                        context.setFillColor(Bitmap.color(on < lit / 4 ? 0xbfe3ff : on < lit / 1.6 ? 0xffd27a : 0xffb259))
                        context.fill(CGRect(x: across, y: y, width: 3, height: 4))
                    }
                }
                x += wide + 1
                number += 1
            }
        }
        row(0x3b3a62, top: 34, seed: 1.7, lit: 0.25)
        row(0x1c1c38, top: 62, seed: 2.9, lit: 0.42)
        context.setFillColor(Bitmap.color(0x12122a))
        context.fill(CGRect(x: 0, y: height - 16, width: width, height: 16))
        let lights: [(Double, Double, Double, UInt32)] = [
            (24, 104, 6, 0xffbe5a), (66, 110, 5, 0xff5a50), (79, 111, 5, 0xff5a50), (118, 98, 7, 0xffcd78),
            (152, 110, 5, 0xebf0ff), (166, 111, 5, 0xebf0ff), (204, 101, 7, 0x6eebbe)
        ]
        for (x, y, radius, color) in lights {
            let glow = [Bitmap.color(color), Bitmap.color(color, 0.75), Bitmap.color(color, 0)]
            if let gradient = CGGradient(colorsSpace: Bitmap.space, colors: glow as CFArray, locations: [0, 0.25, 1]) {
                let center = CGPoint(x: x, y: y)
                context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius * 3, options: [])
            }
            context.setFillColor(Bitmap.color(color, 0.28))
            context.fill(CGRect(x: x - 1.5, y: height - 15, width: 3, height: 15))
        }
        return context.makeImage()
    }()

    /// The street through fog: blurred, then paler.
    private static let steam: CGImage? = {
        guard let street, let context = Bitmap.context(672, 420, flipped: false) else { return nil }
        let whole = CGRect(x: 0, y: 0, width: 672, height: 420)
        // The edges carry on outward, so the blur doesn't darken them.
        let soft: CIImage = CIImage(cgImage: street).clampedToExtent().applyingGaussianBlur(sigma: 14).cropped(to: whole)
        let painter = CIContext(options: [.useSoftwareRenderer: true, .workingColorSpace: Bitmap.space])
        guard let blurred = painter.createCGImage(soft, from: whole, format: .RGBA8, colorSpace: Bitmap.space) else { return nil }
        context.draw(blurred, in: whole)
        context.setFillColor(Bitmap.color(0xc4d0e2, 0.4))
        context.fill(whole)
        return context.makeImage()
    }()
}

// MARK: - Sound

/// Rain made on the Mac: soft noise and a patter of short drops. Like the mixer, it plays on when its card is out of sight.
@MainActor
final class RainSound: ObservableObject {
    static let shared = RainSound()
    nonisolated static let rate = 22_050.0
    @Published private(set) var playing = false
    @Published private(set) var failed = false
    private var heavy = false
    private var engine: AVAudioEngine?
    private var wash: AVAudioPlayerNode?
    private var patter: AVAudioPlayerNode?
    private var loading: Task<Void, Never>?
    private var changes: NSObjectProtocol?

    func toggle(heavy: Bool) {
        self.heavy = heavy
        playing ? stop() : play()
    }

    func set(heavy: Bool) {
        self.heavy = heavy
        wash?.volume = heavy ? 0.5 : 0.2
        patter?.volume = heavy ? 0.5 : 0.32
    }

    func play() {
        stop()
        SoundMixer.shared.stop()
        RadioTuner.shared.turnOff()
        BeatBox.shared.stop()
        playing = true
        failed = false
        loading = Task { [weak self] in
            let loops = await Task.detached(priority: .userInitiated) { (Self.washLoop(), Self.patterLoop()) }.value
            guard let self, !Task.isCancelled else { return }
            if !start(loops.0, loops.1) {
                stop()
                failed = true
            }
        }
    }

    func stop() {
        loading?.cancel()
        loading = nil
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        engine?.stop()
        engine = nil
        wash = nil
        patter = nil
        if playing { playing = false }
    }

    private func start(_ noise: [Float], _ drops: [Float]) -> Bool {
        let engine = AVAudioEngine(), wash = AVAudioPlayerNode(), patter = AVAudioPlayerNode()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 1),
              let low = Self.buffer(noise, format), let high = Self.buffer(drops, format) else { return false }
        for node in [wash, patter] {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
        engine.prepare()
        do { try engine.start() } catch { return false }
        self.engine = engine
        self.wash = wash
        self.patter = patter
        set(heavy: heavy)
        for (node, sound) in [(wash, low), (patter, high)] {
            node.scheduleBuffer(sound, at: nil, options: .loops)
            node.play()
        }
        // Headphones coming or going stop the engine. Carry on through the new output.
        changes = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                                         queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.playing else { return }
                self.play()
            }
        }
        return true
    }

    private static func buffer(_ samples: [Float], _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let out = buffer.floatChannelData?[0] else { return nil }
        for (index, sample) in samples.enumerated() { out[index] = sample }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        return buffer
    }

    nonisolated static func washLoop() -> [Float] {
        let count = Int(rate) * 6, seam = 4000
        var low: Float = 0
        var samples: [Float] = (0..<(count + seam)).map { _ in
            low = low * 0.93 + Float.random(in: -1...1) * 0.07
            return low * 2.2
        }
        // The end fades into the start, so the loop has no click.
        for index in 0..<seam {
            let part = Float(index) / Float(seam)
            samples[index] = samples[index] * part + samples[count + index] * (1 - part)
        }
        return samples.prefix(count).map { max(-1, min(1, $0)) }
    }

    nonisolated static func patterLoop() -> [Float] {
        let count = Int(rate) * 6
        var samples = [Float](repeating: 0, count: count)
        for _ in 0..<420 {
            let start = Int.random(in: 0..<(count - 900))
            let turn = Double.random(in: 900...3200) * 2 * .pi / rate
            let strength = pow(Double.random(in: 0...1), 3) * 0.5
            for index in 0..<800 {
                samples[start + index] += Float(sin(Double(index) * turn) * exp(-Double(index) / 90) * strength)
            }
        }
        return samples.map { max(-1, min(1, $0)) }
    }
}

// MARK: - Card

struct RainWindowCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var sound = RainSound.shared
    @AppStorage("RainHeavy") private var heavy = false
    @State private var touches = 0

    var body: some View {
        GeometryReader { proxy in
            let fit = SceneFit(RainGlass.size, filling: proxy.size)
            CalmTimeline(touches: touches) { date in
                RainScene(frame: RainSession.shared.frame(at: date, heavy: heavy), heavy: heavy, fit: fit)
            }
            .pressing(active: interaction, down: { point in
                RainSession.shared.press(fit.scene(point))
                touches += 1
            }, moved: { point in
                RainSession.shared.wipe(to: fit.scene(point))
                touches += 1
            }, up: { RainSession.shared.release() })
        }
        .help("Drag to wipe the glass")
        .accessibilityElement().accessibilityLabel("Fogged window in the rain")
        .overlay(alignment: .bottom) { controls }
        .behindHeader()
    }

    private var controls: some View {
        HStack {
            Button { sound.toggle(heavy: heavy) } label: {
                pill(sound.failed ? "No sound" : "Sound", icon: sound.playing ? "speaker.wave.2.fill" : "speaker.slash.fill")
            }
            .help(sound.failed ? "The rain couldn’t be played. Check your sound output and try again."
                  : "Keeps playing when the card is out of sight. You can also stop it from the menu bar.")
            .accessibilityLabel("Rain sound").accessibilityValue(sound.playing ? "On" : "Off")
            Spacer(minLength: 0)
            Button {
                heavy.toggle()
                sound.set(heavy: heavy)
                touches += 1
            } label: { pill(heavy ? "Downpour" : "Drizzle") }
            .help(heavy ? "Change to a drizzle" : "Change to a downpour")
        }
        .buttonStyle(.card)
        .padding(8)
    }

    private func pill(_ title: String, icon: String? = nil) -> some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)).frame(width: 14) }
            Text(title).font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(.white).padding(.horizontal, 10).frame(height: 24)
        .background(CardArtwork.color(0x0a1024).opacity(0.72), in: Capsule())
        .contentShape(Capsule())
    }
}

private struct RainScene: View {
    let frame: RainSession.Frame
    let heavy: Bool
    let fit: SceneFit

    var body: some View {
        Canvas { context, _ in
            fit.apply(to: &context)
            let whole = CGRect(origin: .zero, size: RainGlass.size)
            if let street = RainSession.street { context.draw(Image(decorative: street, scale: 1), in: whole) }
            var rain = Path()
            for (index, streak) in frame.glass.streaks.enumerated() where heavy || index.isMultiple(of: 2) {
                rain.move(to: CGPoint(x: streak.x, y: streak.y))
                rain.addLine(to: CGPoint(x: streak.x - 2, y: streak.y + 13))
            }
            context.stroke(rain, with: .color(CardArtwork.color(0xdfe9ff).opacity(heavy ? 0.4 : 0.24)), lineWidth: 0.5)
            if let fog = frame.fog { context.draw(Image(decorative: fog, scale: 1), in: whole) }
            // Each drop shows the street upside down, so its light is at the bottom.
            var bodies = Path(), lights = Path(), glints = Path()
            for drop in frame.glass.drops {
                let r = drop.radius, tall = r * (1.1 + min(0.7, drop.speed / 60))
                bodies.addEllipse(in: CGRect(x: drop.x - r, y: drop.y - tall, width: 2 * r, height: 2 * tall))
                lights.addEllipse(in: CGRect(x: drop.x - r * 0.68, y: drop.y - tall * 0.15, width: r * 1.36, height: tall))
                glints.addEllipse(in: CGRect(x: drop.x - r * 0.54, y: drop.y - tall * 0.45 - r * 0.24, width: r * 0.48, height: r * 0.48))
            }
            context.fill(bodies, with: .color(CardArtwork.color(0x10142c).opacity(0.4)))
            context.fill(lights, with: .color(CardArtwork.color(0xffe9cf).opacity(0.55)))
            context.fill(glints, with: .color(.white.opacity(0.88)))
        }
    }
}
