import SwiftUI

/// Five balls on strings. Angles are from straight down, to the right. `web/js/cards/cradle.js` works the same way.
struct CradleSwing {
    static let pivot = 74.0, long = 114.0, most = 0.95
    private static let apart = 44.8
    var angles = [Double](repeating: 0, count: 5)
    private(set) var speeds = [Double](repeating: 0, count: 5)
    private(set) var held: Int?
    private var goal = 0.0

    static func middle(_ index: Int) -> Double { 224 + Double(index - 2) * apart }

    func place(_ index: Int) -> CGPoint {
        CGPoint(x: Self.middle(index) + Self.long * sin(angles[index]), y: Self.pivot + Self.long * cos(angles[index]))
    }

    /// Takes the nearest ball, if one is under the pointer.
    mutating func grab(_ point: CGPoint) -> Bool {
        let far = angles.indices.map { index -> Double in
            let ball = place(index)
            return hypot(ball.x - point.x, ball.y - point.y)
        }
        guard let near = far.min(), near <= 34 else { return false }
        held = far.firstIndex(of: near)
        pull(point)
        return true
    }

    mutating func pull(_ point: CGPoint) {
        guard let held else { return }
        let angle = atan2(Double(point.x) - Self.middle(held), max(20, Double(point.y) - Self.pivot))
        goal = max(-Self.most, min(Self.most, angle))
    }

    mutating func letGo() {
        if let held { speeds[held] *= 0.3 }
        held = nil
    }

    /// The hardest knock in this time, and whether anything still swings.
    mutating func step(_ time: Double) -> (knock: Double, moving: Bool) {
        let parts = 10, part = time / 10
        var knock = 0.0
        for _ in 0..<parts {
            for index in 0..<5 {
                if index == held {
                    speeds[index] = max(-14, min(14, (goal - angles[index]) / 0.03))
                } else {
                    speeds[index] += (-42 * sin(angles[index]) - 0.09 * speeds[index]) * part
                }
                angles[index] += speeds[index] * part
            }
            // A knock passes along the row, so go over the pairs until it has reached the end.
            for pass in 0..<5 {
                for pair in 0..<4 {
                    knock = max(knock, meet(speeds[0] > 0 || pass % 2 == 1 ? pair : 3 - pair))
                }
            }
        }
        let moving = held != nil || (0..<5).contains { abs(angles[$0]) > 0.006 || abs(speeds[$0]) > 0.03 }
        return (knock, moving)
    }

    /// Parts two neighbors that overlap, and returns how hard they met.
    private mutating func meet(_ left: Int) -> Double {
        let right = left + 1
        let over = angles[left] - angles[right]
        guard over >= 0 else { return 0 }
        let closing = speeds[left] - speeds[right]
        if closing > 0 {
            if left == held {
                speeds[right] = speeds[left]
            } else if right == held {
                speeds[left] = speeds[right]
            } else {
                let mean = (speeds[left] + speeds[right]) / 2, bounce = closing * 0.994 / 2
                speeds[left] = mean - bounce
                speeds[right] = mean + bounce
            }
        }
        if left == held {
            angles[right] = angles[left]
        } else if right == held {
            angles[left] = angles[right]
        } else {
            angles[left] -= over / 2
            angles[right] += over / 2
        }
        return max(0, closing)
    }

    mutating func rest() { self = CradleSwing() }
}

/// One cradle for the whole app.
@MainActor
final class NewtonsCradle: FidgetToy {
    static let shared = NewtonsCradle()
    private(set) var swing = CradleSwing()
    /// It swings quietly until someone uses it.
    private var used = false
    private var shown = false
    private var clacked = Date.distantPast

    func press(_ point: CGPoint) {
        guard swing.grab(point) else { return }
        used = true
        hold(true)
    }

    func move(_ point: CGPoint) {
        guard swing.held != nil else { return }
        swing.pull(point)
        wake()
    }

    func letGo() {
        guard swing.held != nil else { return }
        swing.letGo()
        hold(false)
    }

    /// Lets this many balls fall from the left.
    func drop(_ count: Int = 1, quietly: Bool = false) {
        swing.rest()
        for index in 0..<count { swing.angles[index] = -0.72 }
        if !quietly { used = true }
        wake()
    }

    /// It is already swinging when it first comes into view.
    override func appeared(still: Bool) {
        guard !shown else { return }
        shown = true
        if !still { drop(quietly: true) }
    }

    override func advance(_ time: Double) -> Bool {
        let result = swing.step(time)
        if result.knock > 0.25, used, Date().timeIntervalSince(clacked) > 0.025 {
            clacked = Date()
            FidgetSound.clack.play(result.knock / 5)
        }
        return result.moving
    }

    override func settle() { swing.rest() }
}

struct NewtonsCradleCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var cradle = NewtonsCradle.shared
    private static let wall = ScenePicture.image("CradleWall")
    private static let frame = ScenePicture.image("CradleFrame")
    private static let ball = ScenePicture.image("CradleBall")

    var body: some View {
        FidgetScene(cradle, backdrop: Self.wall, press: { _ in
            FidgetPress(active: interaction, down: { cradle.press($0) }, moved: { cradle.move($0) }, up: { cradle.letGo() })
        }, draw: draw)
        .keyStop { cradle.drop() }
        .help("Pull back one ball or more and let go")
        .accessibilityElement(children: .ignore).accessibilityLabel("Newton's cradle with five steel balls")
        .accessibilityAction(named: "Drop one ball") { cradle.drop() }
        .accessibilityAction(named: "Drop two balls") { cradle.drop(2) }
    }

    private func draw(_ context: GraphicsContext) {
        for index in 0..<5 { shadow(index, context) }
        for index in 0..<5 { string(index, from: 71, CardArtwork.color(0xbed7d7).opacity(0.5), 0.9, context) }
        for index in 0..<5 { ball(index, context) }
        if let frame = Self.frame { context.draw(frame, in: CGRect(origin: .zero, size: FidgetToy.size)) }
        for index in 0..<5 { string(index, from: 79, CardArtwork.color(0xe8f4f4).opacity(0.85), 1, context) }
    }

    /// The shadow on the base fades as its ball rises.
    private func shadow(_ index: Int, _ context: GraphicsContext) {
        let place = cradle.swing.place(index)
        let low: Double = 1 - min(1, (188 - Double(place.y)) / 60)
        var base = context
        base.translateBy(x: place.x + 4, y: 227)
        base.scaleBy(x: 1, y: 0.16)
        let dark = Gradient(colors: [.black.opacity(0.3 + 0.4 * low), .clear])
        base.fill(Path(CGRect(x: -26, y: -26, width: 52, height: 52)), with: .radialGradient(dark, center: .zero, startRadius: 2, endRadius: 25))
    }

    private func string(_ index: Int, from top: CGFloat, _ color: Color, _ width: CGFloat, _ context: GraphicsContext) {
        let place = cradle.swing.place(index), angle = cradle.swing.angles[index]
        let end = CGPoint(x: place.x - 24 * sin(angle), y: place.y - 24 * cos(angle))
        context.line(CGPoint(x: CradleSwing.middle(index), y: top), end, color, width)
    }

    private func ball(_ index: Int, _ context: GraphicsContext) {
        let place = cradle.swing.place(index)
        var here = context
        here.translateBy(x: place.x, y: place.y)
        var hook = here
        hook.rotate(by: .radians(-cradle.swing.angles[index]))
        hook.fill(Path(CGRect(x: -2.2, y: -25.5, width: 4.4, height: 5)), with: .color(CardArtwork.color(0x8d979d)))
        hook.fill(Path(CGRect(x: -1.6, y: -25.5, width: 1.4, height: 5)), with: .color(CardArtwork.color(0xe8eef0)))
        here.clip(to: Path(ellipseIn: CGRect(x: -22.3, y: -22.3, width: 44.6, height: 44.6)))
        if let ball = Self.ball { here.draw(ball, in: CGRect(x: -28, y: -28, width: 56, height: 56)) }
    }
}
