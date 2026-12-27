import AVFoundation
import SwiftUI

/// What the eight fidget cards share. Every toy works in units of half a point, as the web app's `js/fidget.js` does.
@MainActor
class FidgetToy: ObservableObject {
    static let size = CGSize(width: 448, height: 280)
    /// Off once everything has come to rest, so a still toy takes no work.
    @Published private(set) var moving = false
    @Published private(set) var held = false
    @Published private(set) var touches = 0
    private var clock = CalmClock()

    /// Moves the toy on. False once nothing moves any more.
    func advance(_ time: Double) -> Bool { false }
    /// Puts the toy where it would come to rest.
    func settle() {}
    /// Its card came into view.
    func appeared(still: Bool) {}

    func wake() {
        touches += 1
        if !moving { moving = true }
    }

    func hold(_ on: Bool) {
        if held != on { held = on }
        wake()
    }

    /// Moves to a date, which is the time of the next drawing.
    func frame(at date: Date) {
        let time = clock.step(to: date)
        guard moving, time > 0 else { return }
        guard !advance(time), !held else { return }
        // Not during the drawing that found out, and not if something touched the toy since.
        let touch = touches
        DispatchQueue.main.async { [weak self] in
            guard let self, touches == touch, !held else { return }
            moving = false
        }
    }

    /// Ends the motion at once.
    func finish() {
        guard moving, !held else { return }
        settle()
        moving = false
    }
}

/// A toy's picture and the controls that lie on it. The controls get the fit, to place themselves.
struct FidgetScene<Controls: View>: View {
    @ObservedObject var toy: FidgetToy
    let backdrop: Image?
    let draw: @MainActor (GraphicsContext) -> Void
    let controls: (SceneFit) -> Controls
    private var press: ((SceneFit) -> FidgetPress)?
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    init(_ toy: FidgetToy, backdrop: Image? = nil, press: ((SceneFit) -> FidgetPress)? = nil,
         draw: @escaping @MainActor (GraphicsContext) -> Void, @ViewBuilder controls: @escaping (SceneFit) -> Controls) {
        self.toy = toy
        self.backdrop = backdrop
        self.press = press
        self.draw = draw
        self.controls = controls
    }

    private var still: Bool { !motion || reducedMotion }

    var body: some View {
        GeometryReader { proxy in
            let fit = SceneFit(FidgetToy.size, filling: proxy.size)
            ZStack {
                pressable(fit)
                controls(fit)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .onAppear { toy.appeared(still: still) }
        .task(id: toy.touches) {
            guard still, toy.touches > 0 else { return }
            // With motion off, a toy moves for a moment after a touch. Then it goes straight to where it would stop.
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled { toy.finish() }
        }
        .behindHeader()
    }

    @ViewBuilder private func pressable(_ fit: SceneFit) -> some View {
        if let press {
            let on = press(fit)
            picture(fit).pressing(active: on.active, down: { on.down(fit.scene($0)) }, moved: { on.moved(fit.scene($0)) }, up: on.up)
        } else {
            picture(fit).allowsHitTesting(false)
        }
    }

    private func picture(_ fit: SceneFit) -> some View {
        CalmTimeline(touches: toy.touches, running: toy.moving, held: toy.held) { date in
            let _ = toy.frame(at: date)
            Canvas { context, _ in
                var scene = context
                fit.apply(to: &scene)
                draw(scene)
            }
        }
        // What never moves is drawn only once.
        .background {
            if let backdrop {
                Canvas { context, _ in
                    var scene = context
                    fit.apply(to: &scene)
                    scene.draw(backdrop, in: CGRect(origin: .zero, size: FidgetToy.size))
                }
            }
        }
    }
}

extension FidgetScene where Controls == EmptyView {
    init(_ toy: FidgetToy, backdrop: Image? = nil, press: ((SceneFit) -> FidgetPress)? = nil, draw: @escaping @MainActor (GraphicsContext) -> Void) {
        self.init(toy, backdrop: backdrop, press: press, draw: draw) { _ in EmptyView() }
    }
}

/// What a press on a toy does, in the toy's units.
struct FidgetPress {
    let active: (Bool) -> Void
    let down: (CGPoint) -> Void
    var moved: (CGPoint) -> Void = { _ in }
    var up: () -> Void = {}
}

extension View {
    /// Lies over a part of a toy's picture.
    func covering(_ part: CGRect, _ fit: SceneFit) -> some View {
        frame(width: part.width * fit.scale, height: part.height * fit.scale)
            .position(x: fit.origin.x + part.midX * fit.scale, y: fit.origin.y + part.midY * fit.scale)
    }
}

extension GraphicsContext {
    func line(_ from: CGPoint, _ to: CGPoint, _ color: Color, _ width: CGFloat, cap: CGLineCap = .butt) {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: cap))
    }
}

extension IslandDashboardModule {
    var isFidget: Bool { CardCategory.fidget.cards.contains(self) }
}

/// What a fidget card adds to its header: the sound switch and, on two of them, a count or a button.
struct FidgetHeader: View {
    let card: IslandDashboardModule
    let ink: Color

    var body: some View {
        HStack(spacing: 5) {
            if card == .bubbleWrap { BubbleCount() }
            if card == .magneticSand { ScatterButton() }
            GameSoundButton()
        }
        .foregroundStyle(ink)
    }
}

/// White or dark buttons on the fidget cards.
struct FidgetKey: View {
    let title: String
    let back: UInt32
    let ink: UInt32
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.85)
                .foregroundStyle(CardArtwork.color(ink))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CardArtwork.color(back), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.card)
    }
}

// MARK: - Sounds

/// Short clicks, pops and squishes made on the Mac. The web app's `js/fidget.js` has the same ones.
enum FidgetSound: String, CaseIterable {
    case pop, sheet, clack, flick, toggleOn, toggleOff, keyOn, keyOff, rockerOn, rockerOff, detent, buttonDown, buttonUp
    case pins, bed, bead, sand, scatter, turn, squish, settle, snap
    /// The spinner's bearing. Its versions rise in pitch, and each swells and fades so that they overlap into a whir.
    case whir

    enum Shape { case sine, triangle, square, noise }

    /// A falling tone, or noise near one pitch.
    struct Part {
        var shape = Shape.sine
        let from: Double
        var to = 0.0
        /// How closely noise keeps to its pitch.
        var narrow = 1.0
        let length: Double
        let loud: Double
        var wait = 0.0
    }

    struct Recipe {
        /// The loudest point.
        let peak: Double
        /// How many versions there are, and how far they differ in pitch.
        let versions: Int
        let spread: Double
        let parts: [Part]
    }

    static let whirLength = 0.5
    private static let rate = 22_050.0

    private static func tone(_ from: Double, _ to: Double, _ length: Double, _ loud: Double, _ shape: Shape = .sine) -> Part {
        Part(shape: shape, from: from, to: to, length: length, loud: loud)
    }

    private static func hiss(_ from: Double, _ narrow: Double, _ length: Double, _ loud: Double, wait: Double = 0) -> Part {
        Part(shape: .noise, from: from, narrow: narrow, length: length, loud: loud, wait: wait)
    }

    /// Many short ticks, like pins or filings.
    private static func ticks(_ count: Int, _ low: Double, _ high: Double, over spread: Double) -> [Part] {
        (0..<count).map { index in
            let part: Double = (Double(index) * 0.618).truncatingRemainder(dividingBy: 1)
            return hiss(low + (high - low) * part, 5, 0.02, 0.5, wait: spread * Double(index) / Double(count))
        }
    }

    var recipe: Recipe {
        typealias Sound = FidgetSound
        func recipe(_ peak: Double, _ versions: Int, _ spread: Double, _ parts: [Part]) -> Recipe {
            Recipe(peak: peak, versions: versions, spread: spread, parts: parts)
        }
        func single(_ peak: Double, _ parts: [Part]) -> Recipe { recipe(peak, 1, 0, parts) }
        switch self {
        case .pop: return recipe(0.34, 5, 0.25, [Sound.hiss(2600, 0.9, 0.035, 0.9), Sound.tone(620, 150, 0.05, 0.35)])
        case .sheet: return single(0.09, [Sound.hiss(900, 0.5, 0.5, 1)])
        case .clack:
            return recipe(0.26, 3, 0.02, [Sound.tone(3900, 3900, 0.07, 0.16), Sound.tone(6350, 6350, 0.045, 0.1), Sound.hiss(5200, 2, 0.012, 0.4)])
        case .flick: return recipe(0.2, 3, 0.08, [Sound.hiss(1800, 1, 0.05, 1)])
        case .toggleOn: return single(0.3, [Sound.hiss(3200, 1.4, 0.02, 0.8), Sound.tone(310, 90, 0.04, 0.3, .triangle)])
        case .toggleOff: return single(0.3, [Sound.hiss(2500, 1.4, 0.02, 0.8), Sound.tone(240, 90, 0.04, 0.3, .triangle)])
        case .keyOn, .keyOff:
            let pitch: Double = self == .keyOn ? 900 : 700
            return single(0.24, [Sound.hiss(4200, 2, 0.012, 0.5), Sound.tone(pitch, 300, 0.025, 0.12, .square), Sound.hiss(2600, 2, 0.012, 0.3, wait: 0.05)])
        case .rockerOn: return single(0.34, [Sound.hiss(1600, 1, 0.03, 0.9), Sound.tone(190, 60, 0.07, 0.5, .triangle)])
        case .rockerOff: return single(0.34, [Sound.hiss(1600, 1, 0.03, 0.9), Sound.tone(150, 60, 0.07, 0.5, .triangle)])
        case .detent: return recipe(0.2, 3, 0.04, [Sound.hiss(3600, 3, 0.01, 0.7), Sound.tone(1200, 500, 0.015, 0.12, .square)])
        case .buttonDown: return single(0.4, [Sound.tone(120, 45, 0.14, 0.7), Sound.hiss(700, 1, 0.05, 0.8)])
        case .buttonUp: return single(0.22, [Sound.tone(200, 90, 0.06, 0.3), Sound.hiss(1500, 1, 0.03, 0.4)])
        case .pins: return recipe(0.12, 4, 0.1, Sound.ticks(5, 5000, 8500, over: 0.05))
        case .bed: return single(0.16, Sound.ticks(30, 4200, 8700, over: 0.26))
        case .bead:
            return recipe(0.3, 4, 0.06, [Sound.tone(1750, 1300, 0.05, 0.42), Sound.tone(3100, 3100, 0.025, 0.22), Sound.hiss(2800, 1.5, 0.012, 0.65)])
        case .sand: return recipe(0.09, 5, 0.2, [Sound.hiss(6200, 1.2, 0.05, 1)])
        case .scatter: return single(0.14, [Sound.hiss(4200, 0.6, 0.25, 1)])
        case .turn: return single(0.2, [Sound.tone(300, 120, 0.05, 1, .triangle)])
        case .squish:
            return recipe(0.34, 4, 0.18, [Sound.tone(170, 70, 0.16, 0.4), Sound.hiss(620, 3, 0.12, 0.7), Sound.hiss(1300, 4, 0.05, 0.35, wait: 0.05)])
        case .settle: return single(0.28, [Sound.tone(110, 200, 0.18, 0.35), Sound.hiss(900, 3, 0.07, 0.3)])
        case .snap: return single(0.28, [Sound.tone(110, 320, 0.18, 0.35), Sound.hiss(900, 3, 0.07, 0.3)])
        case .whir: return recipe(0.12, 7, 0, [])
        }
    }

    // MARK: Playing

    @MainActor private static var players: [String: [AVAudioPlayer]] = [:]
    @MainActor private static var turns: [String: Int] = [:]
    /// For the self-test.
    @MainActor static var silent = false

    /// Plays at up to its full loudness, in a version picked by chance unless one is given.
    @MainActor func play(_ loud: Double = 1, version: Int? = nil) {
        guard !Self.silent, UserDefaults.standard.object(forKey: GameSound.preference) as? Bool ?? true else { return }
        let version = version ?? Int.random(in: 0..<recipe.versions)
        let key = "\(rawValue)\(version)"
        if Self.players[key] == nil {
            // Enough for a quick run of the same sound to overlap.
            let data = GameSound.wave(samples(version: version))
            Self.players[key] = (0..<3).compactMap { _ in try? AVAudioPlayer(data: data) }
        }
        guard let players = Self.players[key], !players.isEmpty else { return }
        let turn = Self.turns[key, default: 0]
        Self.turns[key] = (turn + 1) % players.count
        let player = players[turn % players.count]
        player.volume = Float(min(1, max(0, loud)))
        player.currentTime = 0
        player.play()
    }

    func samples(version: Int) -> [Int16] {
        let rate = Self.rate
        let recipe = recipe
        var mix: [Double]
        if self == .whir {
            mix = [Double](repeating: 0, count: Int(Self.whirLength * rate))
            var seed = UInt32(7 + version)
            let bearing = Self.hiss(260 + 250 * Double(version), 2.5, Self.whirLength, 1)
            Self.add(bearing, to: &mix, seed: &seed) { time in
                let swell = sin(Double.pi * time / Self.whirLength)
                return swell * swell
            }
        } else {
            let last = Double(max(1, recipe.versions - 1))
            let pitch: Double = recipe.versions > 1 ? 1 + recipe.spread * (2 * Double(version) / last - 1) : 1
            let length = recipe.parts.map { $0.wait + $0.length }.max() ?? 0
            mix = [Double](repeating: 0, count: Int((length + 0.01) * rate) + 1)
            var seed = UInt32(7 + version)
            for part in recipe.parts {
                let fade: (Double) -> Double = { exp(-7 * $0 / part.length) }
                if part.shape == .noise {
                    let shifted = Part(shape: .noise, from: part.from * pitch, narrow: part.narrow, length: part.length, loud: part.loud, wait: part.wait)
                    Self.add(shifted, to: &mix, seed: &seed, fade: fade)
                } else {
                    var turn = 0.0
                    for frame in 0..<min(mix.count, Int(part.length * rate)) {
                        let time = Double(frame) / rate
                        turn += part.from * pitch * pow(part.to / part.from, time / part.length) / rate
                        mix[frame] += Self.wave(part.shape, turn) * part.loud * min(1, time * 500) * fade(time)
                    }
                }
            }
        }
        let most = mix.reduce(0) { max($0, abs($1)) }
        let scale: Double = recipe.peak / max(most, 0.000_1) * 32_767
        return mix.map { Int16(max(-32_767, min(32_767, $0 * scale))) }
    }

    private static func wave(_ shape: Shape, _ turn: Double) -> Double {
        switch shape {
        case .triangle: 1 - 4 * abs((turn + 0.25).truncatingRemainder(dividingBy: 1) - 0.5)
        case .square: turn.truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : -1
        default: sin(2 * Double.pi * turn)
        }
    }

    private static func add(_ part: Part, to mix: inout [Double], seed: inout UInt32, fade: (Double) -> Double) {
        let start = Int(part.wait * rate)
        let turn: Double = 2 * Double.pi * min(part.from, rate * 0.45) / rate
        let width: Double = sin(turn) / (2 * part.narrow)
        let whole: Double = 1 + width
        let gain: Double = width / whole, bend: Double = -2 * cos(turn) / whole, tail: Double = (1 - width) / whole
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        for frame in 0..<Int(part.length * rate) where start + frame < mix.count {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let x: Double = Double(seed) / 2_147_483_648 - 1
            let y: Double = (x - x2) * gain - bend * y1 - tail * y2
            x2 = x1
            x1 = x
            y2 = y1
            y1 = y
            mix[start + frame] += y * part.loud * fade(Double(frame) / rate)
        }
    }
}
