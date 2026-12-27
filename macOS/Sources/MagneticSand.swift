import SwiftUI

/// Iron filings around a bar magnet. `web/js/cards/filings.js` works the same way.
struct FilingBed {
    struct Filing {
        var x: Float, y: Float
        var angle: Float
        let size: Float
        let shade: Int
    }

    struct Magnet: Equatable {
        var x: Float = 196, y: Float = 172
        var upright = false
    }

    static let count = 2600
    static let pole: Float = 70
    private static let top: Float = 58, bottom: Float = 277, cell: Float = 3
    private static let columns = 150, rows = 94
    /// Half the magnet's length and width, with a little room.
    private static let long: Float = 78, thick: Float = 20

    private(set) var filings: [Filing] = []
    private(set) var magnet = Magnet()
    private var seed = 7

    init() { scatter() }

    private static func chance(_ seed: inout Int) -> Float {
        seed = seed * 16_807 % 2_147_483_647
        return Float(Double(seed) / 2_147_483_647)
    }

    mutating func scatter() {
        filings = (0..<Self.count).map { _ in
            let x = 8 + Self.chance(&seed) * 432, y = 60 + Self.chance(&seed) * 212
            let angle = Self.chance(&seed) * Float.pi, size = 2.2 + Self.chance(&seed) * 2.6
            return Filing(x: x, y: y, angle: angle, size: size, shade: min(3, Int(Self.chance(&seed) * 4)))
        }
    }

    mutating func put(_ point: CGPoint) {
        let tall = magnet.upright
        magnet.x = max(tall ? 26 : 84, min(tall ? 422 : 364, Float(point.x)))
        magnet.y = max(tall ? 140 : 82, min(tall ? 196 : 254, Float(point.y)))
    }

    mutating func turn() {
        magnet.upright.toggle()
        put(CGPoint(x: CGFloat(magnet.x), y: CGFloat(magnet.y)))
    }

    func covers(_ point: CGPoint) -> Bool {
        let across = abs(Float(point.x) - magnet.x), down = abs(Float(point.y) - magnet.y)
        return magnet.upright ? across < 32 && down < 90 : across < 90 && down < 32
    }

    private static func slot(_ x: Float, _ y: Float) -> Int { Int(y / cell) * columns + Int(x / cell) }

    /// Turns each filing along the field and draws it toward the nearer pole, unless another is in the way. Returns how many moved.
    mutating func step() -> Int {
        var moved = 0
        var taken = [Bool](repeating: false, count: Self.columns * Self.rows)
        for filing in filings { taken[Self.slot(filing.x, filing.y)] = true }
        let magnet = magnet
        var seed = seed
        filings.withUnsafeMutableBufferPointer { filings in
            taken.withUnsafeMutableBufferPointer { taken in
                for index in filings.indices where Self.move(&filings[index], magnet, taken, &seed) { moved += 1 }
            }
        }
        self.seed = seed
        return moved
    }

    /// True if it visibly moved or turned.
    private static func move(_ filing: inout Filing, _ magnet: Magnet, _ taken: UnsafeMutableBufferPointer<Bool>, _ seed: inout Int) -> Bool {
        let ux: Float = magnet.upright ? 0 : 1, uy: Float = magnet.upright ? 1 : 0
        let ax = filing.x - (magnet.x - ux * pole), ay = filing.y - (magnet.y - uy * pole)
        let bx = filing.x - (magnet.x + ux * pole), by = filing.y - (magnet.y + uy * pole)
        let a: Float = ax * ax + ay * ay + 60, b: Float = bx * bx + by * by + 60
        let pushA: Float = 1 / (a * a.squareRoot()), pushB: Float = 1 / (b * b.squareRoot())
        let fx: Float = ax * pushA - bx * pushB, fy: Float = ay * pushA - by * pushB
        let field: Float = (fx * fx + fy * fy).squareRoot()
        var moved = false
        if field > 1.5e-5 {
            var turn: Float = atan2(fy, fx) - filing.angle
            turn -= Float.pi * (turn / Float.pi).rounded()
            turn *= min(0.45, field * 2600)
            filing.angle += turn
            moved = abs(turn) > 0.02
        }
        // One under the magnet comes out at the nearest side.
        let along: Float = (filing.x - magnet.x) * ux + (filing.y - magnet.y) * uy
        let side: Float = (filing.x - magnet.x) * uy + (filing.y - magnet.y) * ux
        let inLong = long - abs(along), inThick = thick - abs(side)
        if inLong > 0, inThick > 0 {
            if inThick < inLong {
                let out: Float = (side < 0 ? -1 : 1) * (inThick + 1)
                filing.x += uy * out
                filing.y += ux * out
            } else {
                let out: Float = (along < 0 ? -1 : 1) * (inLong + 1)
                filing.x += ux * out
                filing.y += uy * out
            }
            filing.x = max(3, min(445, filing.x))
            filing.y = max(top, min(bottom, filing.y))
            return true
        }
        let first = a < b
        let square = first ? a : b
        let force: Float = 5200 / square
        guard force >= 0.16 else { return moved }
        let far = square.squareRoot()
        let px: Float = -(first ? ax : bx) / far, py: Float = -(first ? ay : by) / far
        let reach = min(9, force * 2.2)
        let from = slot(filing.x, filing.y)
        for go in 0..<4 {
            let bend: Float = go == 0 ? 0 : (chance(&seed) - 0.5) * 3.7
            let turned = (cos: cos(bend), sin: sin(bend))
            let by: Float = go == 0 ? reach : min(reach, 3.2)
            let nx: Float = filing.x + (px * turned.cos - py * turned.sin) * by
            let ny: Float = filing.y + (px * turned.sin + py * turned.cos) * by
            guard nx >= 3, nx <= 445, ny >= top, ny <= bottom else { continue }
            let nextAlong: Float = (nx - magnet.x) * ux + (ny - magnet.y) * uy, nextSide: Float = (nx - magnet.x) * uy + (ny - magnet.y) * ux
            if abs(nextAlong) < long, abs(nextSide) < thick { continue }
            let to = slot(nx, ny)
            if to != from, taken[to] { continue }
            taken[from] = false
            taken[to] = true
            filing.x = nx
            filing.y = ny
            return moved || (to != from && go == 0)
        }
        return moved
    }

    /// Long enough for the pattern to form.
    mutating func rest() { for _ in 0..<70 { _ = step() } }
}

/// One magnet for the whole app.
@MainActor
final class MagneticSand: FidgetToy {
    static let shared = MagneticSand()
    private(set) var bed: FilingBed
    private var grip: Grip?
    private var quiet = 0
    private var hissed = Date.distantPast
    /// Time not yet spent. The filings move in steps of a sixtieth of a second.
    private var due = 0.0

    private struct Grip {
        let start: CGPoint
        let off: CGPoint
        let on: Bool
        var far = 0.0
    }

    override init() {
        var fresh = FilingBed()
        fresh.rest()
        bed = fresh
    }

    func press(_ point: CGPoint) {
        let on = bed.covers(point)
        let off = on ? CGPoint(x: CGFloat(bed.magnet.x) - point.x, y: CGFloat(bed.magnet.y) - point.y) : .zero
        grip = Grip(start: point, off: off, on: on)
        if !on { bed.put(point) }
        quiet = 0
        hold(true)
    }

    func move(_ point: CGPoint) {
        guard var grip else { return }
        grip.far = max(grip.far, hypot(point.x - grip.start.x, point.y - grip.start.y))
        self.grip = grip
        if grip.far > 5 { bed.put(CGPoint(x: point.x + grip.off.x, y: point.y + grip.off.y)) }
        wake()
    }

    func letGo() {
        guard let grip else { return }
        self.grip = nil
        if grip.on, grip.far <= 5 { turn() }
        hold(false)
    }

    func turn() {
        bed.turn()
        FidgetSound.turn.play()
        stir()
    }

    func slide(_ way: Int) {
        bed.put(CGPoint(x: CGFloat(bed.magnet.x) + 20 * CGFloat(way), y: CGFloat(bed.magnet.y)))
        stir()
    }

    func scatter() {
        bed.scatter()
        FidgetSound.scatter.play()
        stir()
    }

    private func stir() {
        quiet = 0
        wake()
    }

    override func advance(_ time: Double) -> Bool {
        due = min(0.05, due + time)
        while due >= 1 / 60.0 {
            due -= 1 / 60.0
            let moved = bed.step()
            if grip != nil, moved > 420, Date().timeIntervalSince(hissed) > 0.045 {
                hissed = Date()
                FidgetSound.sand.play(Double(moved) / 1400)
            }
            // A few near the poles never quite settle.
            quiet = moved < 25 ? quiet + 1 : 0
        }
        return quiet < 20
    }

    override func settle() { bed.rest() }
}

struct ScatterButton: View {
    var body: some View {
        FidgetKey(title: "Scatter", back: 0x22262a, ink: 0xffffff) { MagneticSand.shared.scatter() }
            .frame(width: 50, height: 21).help("Shake the filings loose")
    }
}

struct MagneticSandCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var toy = MagneticSand.shared
    private static let flat = ScenePicture.image("MagnetFlat")
    private static let upright = ScenePicture.image("MagnetUpright")
    private static let shades = [CardArtwork.color(0x16181a), CardArtwork.color(0x26292c), CardArtwork.color(0x3a3e42), CardArtwork.color(0x4d5257)]

    var body: some View {
        FidgetScene(toy, press: { _ in
            FidgetPress(active: interaction, down: { toy.press($0) }, moved: { toy.move($0) }, up: { toy.letGo() })
        }, draw: draw)
        .keyAdjustable { toy.slide($0) }
        .help("Drag the magnet, or click it to turn it")
        .accessibilityElement(children: .ignore).accessibilityLabel("Iron filings around a bar magnet")
        .accessibilityAction(named: "Turn the magnet") { toy.turn() }
        .accessibilityAdjustableAction { toy.slide($0 == .increment ? 1 : -1) }
    }

    private func draw(_ context: GraphicsContext) {
        let magnet = toy.bed.magnet
        let px: Float = magnet.upright ? 0 : FilingBed.pole, py: Float = magnet.upright ? FilingBed.pole : 0
        var shadow = Path(), glint = Path(), faint = Path()
        var bodies = [Path](repeating: Path(), count: 4)
        for filing in toy.bed.filings {
            let first = hypot(filing.x - magnet.x + px, filing.y - magnet.y + py)
            let second = hypot(filing.x - magnet.x - px, filing.y - magnet.y - py)
            // They stand up near the poles, so they look longer.
            let reach: Float = filing.size * (1 + 1.1 * max(0, 1 - min(first, second) / 62))
            let dx = CGFloat(cos(filing.angle) * reach), dy = CGFloat(sin(filing.angle) * reach)
            let x = CGFloat(filing.x), y = CGFloat(filing.y)
            Self.add(&shadow, x + 1.3, y + 1.7, dx, dy)
            Self.add(&bodies[filing.shade], x, y, dx, dy)
            if filing.shade == 2 { Self.add(&glint, x - 0.3, y - 0.35, dx * 0.55, dy * 0.55) }
            if filing.shade == 0 { Self.add(&faint, x - 0.3, y - 0.35, dx * 0.4, dy * 0.4) }
        }
        func stroke(_ path: Path, _ color: Color, _ width: CGFloat) {
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        stroke(shadow, CardArtwork.color(0x282218).opacity(0.2), 1.9)
        for shade in 0..<4 { stroke(bodies[shade], Self.shades[shade], 1.5) }
        stroke(glint, CardArtwork.color(0xe1e8ee).opacity(0.75), 0.45)
        stroke(faint, CardArtwork.color(0xe1e8ee).opacity(0.5), 0.4)
        guard let picture = magnet.upright ? Self.upright : Self.flat else { return }
        let half = magnet.upright ? CGSize(width: 44, height: 103) : CGSize(width: 103, height: 44)
        context.draw(picture, in: CGRect(x: CGFloat(magnet.x) - half.width, y: CGFloat(magnet.y) - half.height, width: 2 * half.width, height: 2 * half.height))
    }

    private static func add(_ path: inout Path, _ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat) {
        path.move(to: CGPoint(x: x - dx, y: y - dy))
        path.addLine(to: CGPoint(x: x + dx, y: y + dy))
    }
}
