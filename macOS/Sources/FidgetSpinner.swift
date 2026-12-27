import SwiftUI

/// A spinner on a low-friction bearing. Angles are in degrees, clockwise. `web/js/cards/spinner.js` works the same way.
struct SpinnerSpin {
    /// Its pictures turn it a third of the way round. It looks the same again after that.
    static let frames = 30
    static let fastest = 9000.0
    static let middle = CGPoint(x: 124, y: 166)
    private(set) var angle = 14.0
    /// Degrees a second.
    private(set) var speed = 0.0
    /// How long this spin has lasted.
    private(set) var time = 0.0
    private(set) var held = false
    private var trail: [Turn] = []

    private struct Turn {
        let at: Double
        let by: Double
    }

    var turnsAMinute: Int { Int((abs(speed) / 6).rounded()) }

    mutating func hold() {
        held = true
        time = 0
        trail = []
    }

    /// Turns it by hand. `now` is in seconds.
    mutating func turn(_ by: Double, at now: Double) {
        angle += by
        trail.removeAll { now - $0.at >= 0.09 }
        trail.append(Turn(at: now, by: by))
    }

    /// It keeps the speed of the pointer, times three to make a flick worthwhile.
    mutating func letGo(at now: Double) {
        held = false
        trail.removeAll { now - $0.at >= 0.09 }
        if trail.count > 1, let first = trail.first {
            let total = trail.reduce(0) { $0 + $1.by }
            push(total / max(0.02, now - first.at) * 3)
        }
        trail = []
    }

    private mutating func push(_ next: Double) { speed = max(-Self.fastest, min(Self.fastest, next)) }

    mutating func flick() {
        if abs(speed) < 300 { time = 0 }
        push((abs(speed) + 4200) * (speed < 0 ? -1 : 1))
    }

    mutating func stop() { speed = 0 }

    /// False once it has stopped.
    mutating func step(_ passed: Double) -> Bool {
        if held {
            speed *= exp(-9 * passed)
            return true
        }
        let quick = abs(speed)
        let slower = max(0, quick - (26 + quick * 0.055) * passed)
        speed = speed < 0 ? -slower : slower
        angle = (angle + speed * passed).truncatingRemainder(dividingBy: 360)
        if quick > 40 { time += passed }
        if slower < 1 { speed = 0 }
        return speed != 0
    }

    /// The pictures to lay over each other, as a fast spinner blurs, and how far to turn them all.
    func blur(shutter: Double) -> (turn: Double, frames: [Int]) {
        let count = max(1, min(Self.frames, Int((abs(speed) * shutter / 4).rounded())))
        let third = (angle.truncatingRemainder(dividingBy: 120) + 120).truncatingRemainder(dividingBy: 120)
        let first = Int((third / 4).rounded())
        let back = speed < 0 ? -1 : 1
        let list = (0..<count).map { index -> Int in
            let frame = (first - back * index) % Self.frames
            return frame < 0 ? frame + Self.frames : frame
        }
        return (third - Double(first) * 4, list)
    }
}

/// The spinner's pictures, averaged for motion blur.
final class SpinnerPictures {
    static let side = 440
    private static let across = 6
    private let sheet: CFData
    private let row: Int
    private var kept: (frames: [Int], image: CGImage)?

    init?() {
        guard let picture = ScenePicture.load("Spinner"), picture.width == Self.across * Self.side, picture.height == 5 * Self.side,
              picture.bitsPerPixel == 32, let data = picture.dataProvider?.data, CFDataGetLength(data) >= picture.bytesPerRow * picture.height else { return nil }
        sheet = data
        row = picture.bytesPerRow
    }

    func image(_ frames: [Int]) -> CGImage? {
        // A full turn looks the same from any start.
        let wanted = frames.count == SpinnerSpin.frames ? Array(0..<SpinnerSpin.frames) : frames
        if let kept, kept.frames == wanted { return kept.image }
        guard !wanted.isEmpty, let bytes = CFDataGetBytePtr(sheet) else { return nil }
        let wide = Self.side * 4
        var sums = [UInt16](repeating: 0, count: wide)
        var result = Data(count: wide * Self.side)
        let share = UInt32(65_536 / wanted.count)
        result.withUnsafeMutableBytes { (out: UnsafeMutableRawBufferPointer) in
            sums.withUnsafeMutableBufferPointer { sums in
                for y in 0..<Self.side {
                    for index in 0..<wide { sums[index] = 0 }
                    for frame in wanted {
                        let start = bytes + (frame / Self.across * Self.side + y) * row + frame % Self.across * wide
                        for index in 0..<wide { sums[index] &+= UInt16(start[index]) }
                    }
                    let line = y * wide
                    for index in 0..<wide { out[line + index] = UInt8(truncatingIfNeeded: (UInt32(sums[index]) &* share &+ 32_768) >> 16) }
                }
            }
        }
        guard let image = Bitmap.image(result, width: Self.side, height: Self.side, alpha: .premultipliedLast) else { return nil }
        kept = (wanted, image)
        return image
    }
}

/// One spinner for the whole app.
@MainActor
final class FidgetSpinner: FidgetToy {
    struct Reading: Equatable {
        var turns = 0
        var seconds = 0
        var best = 0
    }

    static let shared = FidgetSpinner()
    @Published private(set) var reading: Reading
    private(set) var spin = SpinnerSpin()
    private var finger = 0.0
    private var whirred = Date.distantPast
    private var read = Date.distantPast
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        reading = Reading(best: max(0, defaults.integer(forKey: "FidgetSpinnerBest")))
    }

    static func clock(_ seconds: Int) -> String { String(format: "%d:%02d", seconds / 60, seconds % 60) }

    private func angle(_ point: CGPoint) -> Double {
        atan2(Double(point.y - SpinnerSpin.middle.y), Double(point.x - SpinnerSpin.middle.x)) * 180 / .pi
    }

    func press(_ point: CGPoint) {
        guard hypot(point.x - SpinnerSpin.middle.x, point.y - SpinnerSpin.middle.y) <= 108 else { return }
        finger = angle(point)
        spin.hold()
        hold(true)
    }

    func move(_ point: CGPoint) {
        guard spin.held else { return }
        let next = angle(point), by = next - finger
        finger = next
        spin.turn(by - 360 * (by / 360).rounded(), at: Date().timeIntervalSinceReferenceDate)
        wake()
    }

    func letGo() {
        guard spin.held else { return }
        spin.letGo(at: Date().timeIntervalSinceReferenceDate)
        hold(false)
    }

    func flick() {
        spin.flick()
        FidgetSound.flick.play()
        wake()
    }

    override func advance(_ time: Double) -> Bool {
        let moves = spin.step(time)
        let now = Date(), quick = abs(spin.speed)
        if quick > 150, now.timeIntervalSince(whirred) > FidgetSound.whirLength / 2 {
            whirred = now
            FidgetSound.whir.play(0.15 + quick / 5000, version: min(6, Int(quick / 5000 * 7)))
        }
        if !moves || now.timeIntervalSince(read) > 0.1 {
            read = now
            // Not during the drawing that found out.
            DispatchQueue.main.async { [weak self] in self?.show() }
        }
        return moves
    }

    func show() {
        let seconds = Int(spin.time)
        let next = Reading(turns: spin.turnsAMinute, seconds: seconds, best: max(reading.best, seconds))
        if next.best > reading.best { defaults.set(next.best, forKey: "FidgetSpinnerBest") }
        if next != reading { reading = next }
    }

    override func settle() {
        spin.stop()
        show()
    }
}

struct FidgetSpinnerCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var spinner = FidgetSpinner.shared
    private static let table = ScenePicture.image("SpinnerTable")
    private static let pictures = SpinnerPictures()

    var body: some View {
        FidgetScene(spinner, backdrop: Self.table, press: { _ in
            FidgetPress(active: interaction, down: { spinner.press($0) }, moved: { spinner.move($0) }, up: { spinner.letGo() })
        }, draw: draw, controls: { fit in
            reading.covering(CGRect(x: 262, y: 60, width: 168, height: 144), fit).allowsHitTesting(false)
            FidgetKey(title: "Flick", back: 0x2b1a02, ink: 0xffe9b8) { spinner.flick() }
                .help("Spin it, or make it faster").covering(CGRect(x: 262, y: 218, width: 168, height: 44), fit)
        })
        .help("Drag around the spinner and let go to flick it. Hold it to stop it.")
        .accessibilityElement(children: .contain)
    }

    private var reading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(spinner.reading.turns.formatted()).font(.system(size: 25, weight: .bold)).monospacedDigit()
            Text("turns a minute").font(.system(size: 11, weight: .semibold))
            Spacer(minLength: 0)
            row("This spin", spinner.reading.seconds)
            row("Longest", spinner.reading.best)
        }
        .foregroundStyle(CardArtwork.color(0x2b1a02))
        .accessibilityElement(children: .combine)
    }

    private func row(_ name: String, _ seconds: Int) -> some View {
        HStack(spacing: 0) {
            Text(name)
            Spacer(minLength: 4)
            Text(FidgetSpinner.clock(seconds)).monospacedDigit()
        }
        .font(.system(size: 11, weight: .semibold)).frame(height: 14)
    }

    private func draw(_ context: GraphicsContext) {
        // The shutter is open for most of the time between two drawings.
        let blur = spinner.spin.blur(shutter: 0.7 / 30)
        guard let picture = Self.pictures?.image(blur.frames) else { return }
        var here = context
        here.translateBy(x: SpinnerSpin.middle.x, y: SpinnerSpin.middle.y)
        here.rotate(by: .degrees(blur.turn))
        here.draw(Image(decorative: picture, scale: 1), in: CGRect(x: -110, y: -110, width: 220, height: 220))
    }
}
