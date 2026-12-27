import SwiftUI

/// Six beads on a cord that sags in the middle. `web/js/cards/beads.js` works the same way.
struct BeadCord {
    struct Bead {
        var x: Double
        var speed = 0.0
    }

    static let wide = 47.5, left = 49.0, right = 399.0
    let top: Double
    var beads: [Bead]
    private(set) var held: Int?
    var goal = 0.0
    private var knock = 0.0

    init(top: Double, _ places: [Double]) {
        self.top = top
        beads = places.map { Bead(x: $0) }
    }

    static let pair = [BeadCord(top: 112, [60, 108, 156, 300, 348, 396]), BeadCord(top: 206, [52, 100, 244, 292, 340, 388])]

    func y(_ x: Double) -> Double {
        let off = (x - 224) / 224
        return top + 13 * (1 - off * off)
    }

    mutating func grab(_ index: Int) {
        held = index
        goal = beads[index].x
    }

    mutating func letGo() { held = nil }

    /// The hardest knock in this time, and whether anything still slides.
    mutating func step(_ time: Double) -> (knock: Double, moving: Bool) {
        knock = 0
        for _ in 0..<4 {
            slide(time / 4)
            if let held { pushAhead(of: held) }
            for _ in 0..<3 {
                for index in 0..<(beads.count - 1) { meet(index) }
                stopAtEnds()
            }
        }
        return (knock, held != nil || beads.contains { abs($0.speed) > 1 })
    }

    private mutating func slide(_ time: Double) {
        let last = beads.count - 1
        for index in beads.indices {
            if index == held {
                let low = Self.left + Self.wide * Double(index), high = Self.right - Self.wide * Double(last - index)
                let place = max(low, min(high, goal))
                beads[index].speed = max(-2600, min(2600, (place - beads[index].x) / 0.02))
            } else {
                let speed = beads[index].speed * exp(-2.6 * time)
                let slower = max(0, abs(speed) - 60 * time)
                beads[index].speed = speed < 0 ? -slower : slower
            }
            beads[index].x += beads[index].speed * time
        }
    }

    /// The held bead pushes the others ahead of it.
    private mutating func pushAhead(of held: Int) {
        for index in (held + 1)..<max(held + 1, beads.count) where beads[index].x < beads[index - 1].x + Self.wide {
            knock = max(knock, beads[index - 1].speed - beads[index].speed)
            beads[index].x = beads[index - 1].x + Self.wide
            beads[index].speed = max(beads[index].speed, beads[index - 1].speed)
        }
        for index in (0..<held).reversed() where beads[index].x > beads[index + 1].x - Self.wide {
            knock = max(knock, beads[index].speed - beads[index + 1].speed)
            beads[index].x = beads[index + 1].x - Self.wide
            beads[index].speed = min(beads[index].speed, beads[index + 1].speed)
        }
    }

    private mutating func meet(_ index: Int) {
        let next = index + 1
        let over = beads[index].x + Self.wide - beads[next].x
        guard over > 0, index != held, next != held else { return }
        beads[index].x -= over / 2
        beads[next].x += over / 2
        let closing = beads[index].speed - beads[next].speed
        guard closing > 0 else { return }
        let mean = (beads[index].speed + beads[next].speed) / 2
        beads[index].speed = mean - closing * 0.36
        beads[next].speed = mean + closing * 0.36
        knock = max(knock, closing)
    }

    private mutating func stopAtEnds() {
        let last = beads.count - 1
        if beads[0].x < Self.left {
            beads[0].x = Self.left
            if beads[0].speed < 0 {
                knock = max(knock, -beads[0].speed)
                beads[0].speed *= -0.35
            }
            for index in 1...last { beads[index].x = max(beads[index].x, beads[index - 1].x + Self.wide) }
        }
        if beads[last].x > Self.right {
            beads[last].x = Self.right
            if beads[last].speed > 0 {
                knock = max(knock, beads[last].speed)
                beads[last].speed *= -0.35
            }
            for index in (0..<last).reversed() { beads[index].x = min(beads[index].x, beads[index + 1].x - Self.wide) }
        }
    }

    mutating func rest() {
        held = nil
        for index in beads.indices { beads[index].speed = 0 }
    }
}

/// One pair of cords for the whole app.
@MainActor
final class WorryBeads: FidgetToy {
    static let shared = WorryBeads()
    private(set) var cords = BeadCord.pair
    private var grip: (cord: Int, off: Double)?
    private var clicked = Date.distantPast

    func press(_ point: CGPoint) {
        var near = 40.0
        var found: (cord: Int, bead: Int)?
        for (row, cord) in cords.enumerated() {
            for (index, bead) in cord.beads.enumerated() {
                let far = hypot(bead.x - Double(point.x), cord.y(bead.x) - Double(point.y))
                if far < near {
                    near = far
                    found = (row, index)
                }
            }
        }
        guard let found else { return }
        cords[found.cord].grab(found.bead)
        grip = (found.cord, cords[found.cord].goal - Double(point.x))
        hold(true)
    }

    func move(_ point: CGPoint) {
        guard let grip else { return }
        cords[grip.cord].goal = Double(point.x) + grip.off
        wake()
    }

    func letGo() {
        guard let grip else { return }
        cords[grip.cord].letGo()
        self.grip = nil
        hold(false)
    }

    /// Sends one bead across the gap, for the keyboard and VoiceOver.
    func flick(_ way: Int) {
        for row in cords.indices {
            let beads = cords[row].beads, last = beads.count - 1
            let free = beads.indices.filter { index in
                if way > 0 { return (index == last ? BeadCord.right - beads[index].x : beads[index + 1].x - beads[index].x - BeadCord.wide) > 3 }
                return (index == 0 ? beads[index].x - BeadCord.left : beads[index].x - beads[index - 1].x - BeadCord.wide) > 3
            }
            guard let index = way > 0 ? free.last : free.first else { continue }
            cords[row].beads[index].speed = 480 * Double(way)
            return wake()
        }
    }

    override func advance(_ time: Double) -> Bool {
        var moves = false
        var knock = 0.0
        for row in cords.indices {
            let result = cords[row].step(time)
            moves = moves || result.moving
            knock = max(knock, result.knock)
        }
        if knock > 25, Date().timeIntervalSince(clicked) > 0.022 {
            clicked = Date()
            FidgetSound.bead.play(0.25 + knock / 900)
        }
        return moves
    }

    override func settle() { for row in cords.indices { cords[row].rest() } }
}

struct WorryBeadsCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var toy = WorryBeads.shared
    private static let cloth = ScenePicture.image("BeadCloth")
    private static let cap = ScenePicture.image("BeadCap")
    private static let stones = ["BeadAmber", "BeadTurquoise"].map { name in (0..<3).map { ScenePicture.image("\(name)\($0)") } }

    var body: some View {
        FidgetScene(toy, backdrop: Self.cloth, press: { _ in
            FidgetPress(active: interaction, down: { toy.press($0) }, moved: { toy.move($0) }, up: { toy.letGo() })
        }, draw: draw)
        .keyAdjustable { toy.flick($0) }
        .help("Slide a bead along its cord, or give it a flick")
        .accessibilityElement(children: .ignore).accessibilityLabel("Amber and turquoise beads on two cords")
        .accessibilityAction(named: "Flick a bead right") { toy.flick(1) }
        .accessibilityAction(named: "Flick a bead left") { toy.flick(-1) }
    }

    private func draw(_ context: GraphicsContext) {
        for (row, cord) in toy.cords.enumerated() {
            drawCord(cord, context)
            let ends = [13.0, 435]
            for x in ends { shadow(cord, x, 13, warm: false, context) }
            for bead in cord.beads { shadow(cord, bead.x, 26, warm: row == 0, context) }
            for x in ends { stone(Self.cap, cord, x, context) }
            for (index, bead) in cord.beads.enumerated() { stone(Self.stones[row][index % 3], cord, bead.x, context) }
        }
    }

    private func drawCord(_ cord: BeadCord, _ context: GraphicsContext) {
        func line(_ dx: Double, _ dy: Double, _ color: Color, _ width: CGFloat) {
            var path = Path()
            path.move(to: CGPoint(x: dx - 10, y: cord.y(-10) + dy))
            for x in stride(from: 0.0, through: 460, by: 10) { path.addLine(to: CGPoint(x: x + dx, y: cord.y(x) + dy)) }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        line(5, 8, .black.opacity(0.28), 7)
        line(0, 0, CardArtwork.color(0x4d1010), 5.5)
        line(-0.3, -0.6, CardArtwork.color(0x8e2420), 3.6)
        var twist = Path()
        for x in stride(from: -6.0, to: 456, by: 4.5) {
            let y = cord.y(x)
            twist.move(to: CGPoint(x: x - 1.5, y: y + 1.8))
            twist.addLine(to: CGPoint(x: x + 1.5, y: y - 2.2))
        }
        context.stroke(twist, with: .color(CardArtwork.color(0xffb096).opacity(0.55)), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
    }

    /// Light through the amber warms its shadow.
    private func shadow(_ cord: BeadCord, _ x: Double, _ radius: CGFloat, warm: Bool, _ context: GraphicsContext) {
        let middle: Color = warm ? CardArtwork.color(0x280e00).opacity(0.38) : .black.opacity(0.36)
        let dark = Gradient(stops: [.init(color: .black.opacity(0.6), location: 0), .init(color: middle, location: 0.6), .init(color: .clear, location: 1)])
        let place = CGPoint(x: x + 7, y: cord.y(x) + 11)
        context.fill(Path(CGRect(x: place.x - 34, y: place.y - 34, width: 68, height: 68)),
                     with: .radialGradient(dark, center: place, startRadius: radius * 0.45, endRadius: radius * 1.15))
    }

    private func stone(_ picture: Image?, _ cord: BeadCord, _ x: Double, _ context: GraphicsContext) {
        guard let picture else { return }
        var here = context
        here.translateBy(x: x, y: cord.y(x))
        here.rotate(by: .radians(atan(-26 * (x - 224) / (224 * 224))))
        here.draw(picture, in: CGRect(x: -36, y: -36, width: 72, height: 72))
    }
}
