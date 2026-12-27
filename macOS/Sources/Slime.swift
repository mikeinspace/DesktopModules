import SwiftUI

/// Soft matter: points held together by springs, each drawn back to its own place. `web/js/cards/slime.js` works the same way.
struct SlimeBody {
    struct Point {
        let homeX: Float, homeY: Float
        var x: Float, y: Float
        var vx: Float = 0, vy: Float = 0
        /// How firmly the pointer holds it, and where from.
        var grip: Float = 0, offX: Float = 0, offY: Float = 0
    }

    private struct Link {
        let a: Int, b: Int
        let rest: Float
    }

    struct Dent {
        var x: Float, y: Float
        var depth: Float = 0
    }

    private(set) var points: [Point] = []
    private var links: [Link] = []
    private(set) var dents: [Dent] = []
    private var finger: (x: Float, y: Float)?
    private var start: (x: Float, y: Float) = (0, 0)
    /// How far the pointer has pulled.
    private(set) var pulled: Float = 0
    var held: Bool { finger != nil }

    init() {
        for row in -7...7 {
            for column in -12...12 {
                let x = Float(column) * 13 + (row % 2 == 0 ? 0 : 6.5), y = Float(row) * 11.3
                let turn = atan2(y, x)
                let edge: Float = 1 + 0.07 * sin(3 * turn + 1) + 0.05 * sin(5 * turn)
                if hypot(x / 132, y / 78) < edge { points.append(Point(homeX: 224 + x, homeY: 168 + y, x: 224 + x, y: 168 + y)) }
            }
        }
        for a in points.indices {
            for b in (a + 1)..<max(a + 1, points.count) {
                let far = hypot(points[a].x - points[b].x, points[a].y - points[b].y)
                if far < 16 { links.append(Link(a: a, b: b, rest: far)) }
            }
        }
    }

    /// Takes hold of the slime near a place, if there is any there.
    mutating func grab(_ point: CGPoint) -> Bool {
        let x = Float(point.x), y = Float(point.y)
        guard points.contains(where: { hypot($0.x - x, $0.y - y) < 24 }) else { return false }
        finger = (x, y)
        start = (x, y)
        pulled = 0
        // The held dent is always the last one.
        dents.append(Dent(x: x, y: y))
        for index in points.indices {
            let far = hypot(points[index].x - x, points[index].y - y)
            points[index].grip = far < 44 ? pow(1 - far / 44, 0.7) : 0
            points[index].offX = (points[index].x - x) * 1.06
            points[index].offY = (points[index].y - y) * 1.06
        }
        return true
    }

    mutating func pull(_ point: CGPoint) {
        guard finger != nil else { return }
        finger = (Float(point.x), Float(point.y))
        pulled = hypot(Float(point.x) - start.x, Float(point.y) - start.y)
    }

    mutating func letGo() {
        finger = nil
        for index in points.indices { points[index].grip = 0 }
    }

    mutating func poke(_ point: CGPoint) { dents.insert(Dent(x: Float(point.x), y: Float(point.y), depth: 1), at: 0) }

    /// False once it has settled.
    mutating func step(_ time: Double) -> Bool {
        let time = Float(time)
        for _ in 0..<3 { spring(time / 3) }
        for index in dents.indices {
            if let finger, index == dents.count - 1 {
                dents[index].x = finger.x
                dents[index].y = finger.y
                dents[index].depth += (max(0.25, 1 - pulled / 70) - dents[index].depth) * min(1, time * 14)
            } else {
                dents[index].depth *= exp(-2.2 * time)
            }
        }
        let last = dents.last
        dents.removeAll { $0.depth <= 0.01 }
        if held, let last, last.depth <= 0.01 { dents.append(last) }
        return held || !dents.isEmpty || points.contains { point in
            abs(point.vx) + abs(point.vy) > 0.6 || abs(point.x - point.homeX) + abs(point.y - point.homeY) > 0.5
        }
    }

    private mutating func spring(_ time: Float) {
        let slow = exp(-3.2 * time)
        let finger = finger, links = links
        points.withUnsafeMutableBufferPointer { points in
            for index in points.indices {
                points[index].vx += (points[index].homeX - points[index].x) * 13 * time
                points[index].vy += (points[index].homeY - points[index].y) * 13 * time
            }
            for _ in 0..<2 {
                for link in links {
                    let x = points[link.b].x - points[link.a].x, y = points[link.b].y - points[link.a].y
                    let far = max(0.01, (x * x + y * y).squareRoot())
                    let stiff: Float = far < link.rest ? 300 : 170
                    let pull: Float = (far - link.rest) / far * stiff * time / 2
                    let dx: Float = x * pull + (points[link.b].vx - points[link.a].vx) * 0.1
                    let dy: Float = y * pull + (points[link.b].vy - points[link.a].vy) * 0.1
                    points[link.a].vx += dx
                    points[link.a].vy += dy
                    points[link.b].vx -= dx
                    points[link.b].vy -= dy
                }
            }
            for index in points.indices {
                var point = points[index]
                point.vx *= slow
                point.vy *= slow
                if let finger, point.grip > 0 {
                    let hold = min(1, point.grip * time * 28)
                    point.vx += ((finger.x + point.offX - point.x) * 16 - point.vx) * hold
                    point.vy += ((finger.y + point.offY - point.y) * 16 - point.vy) * hold
                }
                point.x = max(24, min(424, point.x + point.vx * time))
                point.y = max(72, min(255, point.y + point.vy * time))
                points[index] = point
            }
        }
    }

    mutating func rest() {
        letGo()
        dents = []
        for index in points.indices {
            points[index].x = points[index].homeX
            points[index].y = points[index].homeY
            points[index].vx = 0
            points[index].vy = 0
        }
    }
}

/// Turns the points into a lit surface. Its thickness is worked out on a grid of whole card points, then lit at three times that.
struct SlimeSurface {
    static let across = 224, down = 140
    private static let fine = 3, ball = 256
    private(set) var amount = [Float](repeating: 0, count: SlimeSurface.across * SlimeSurface.down)
    private var thick = [Float](repeating: 0, count: SlimeSurface.across * SlimeSurface.down)
    private var spare = [Float](repeating: 0, count: SlimeSurface.across * SlimeSurface.down)

    /// Grid points, up to and including the far edges.
    private struct Box {
        var left = SlimeSurface.across, top = SlimeSurface.down, right = 0, bottom = 0
    }

    struct Picture {
        let image: CGImage
        /// Where it goes, in the toy's units.
        let place: CGRect
    }

    /// The light on a ball of slime from every side, with a window's reflection. Each slope of the surface looks its color up here.
    private static let light: [SIMD4<Float>] = {
        func pane(_ value: Float, _ half: Float) -> Float { max(0, min(1, (half - abs(value)) * 22)) }
        let front = SIMD4<Float>(95, 120, 30, 0), through = SIMD4<Float>(90, 110, 20, 0), rim = SIMD4<Float>(30, 60, 50, 0)
        let base = SIMD4<Float>(26, 112, 14, 0), white = SIMD4<Float>(255, 255, 250, 0)
        return (0..<ball * ball).map { index -> SIMD4<Float> in
            let x: Float = (Float(index % ball) - 127.5) / 127.5, y: Float = (Float(index / ball) - 127.5) / 127.5
            let out: Float = min(1, x * x + y * y), z: Float = (1 - out).squareRoot()
            let facing: Float = max(0, -0.45 * x - 0.55 * y + 0.7 * z)
            let behind: Float = max(0, 0.5 * x + 0.62 * y) * pow(out, 1.2)
            let edge: Float = (1 - z) * (1 - z) * (1 - z)
            let u: Float = x + 0.42, v: Float = y + 0.5
            let a: Float = u * 0.88 + v * 0.47, b: Float = v * 0.88 - u * 0.47
            let bars: Float = max(0, 1 - 0.75 * pane(a, 0.022) - 0.75 * pane(b, 0.022))
            let glass: Float = pane(a, 0.17) * pane(b, 0.19) * bars
            let glint: Float = max(0, 1 - hypot(x - 0.58, y - 0.52) * 7)
            let bright: Float = min(1, glass * 0.95 + glint * 0.7)
            var color = base + front * facing
            color += through * behind
            color += rim * edge
            return color + (white - color) * bright
        }
    }()

    mutating func picture(_ slime: SlimeBody) -> Picture? {
        gather(slime.points)
        let box = swell()
        for dent in slime.dents { press(dent) }
        smooth()
        smooth()
        return shade(box)
    }

    private mutating func gather(_ points: [SlimeBody.Point]) {
        let reach: Float = 15
        let across = Self.across, down = Self.down
        amount.withUnsafeMutableBufferPointer { amount in
            for index in amount.indices { amount[index] = 0 }
            for point in points {
                let x = point.x / 2, y = point.y / 2
                let left = max(0, Int((x - reach).rounded(.up))), right = min(across - 1, Int(x + reach))
                let top = max(0, Int((y - reach).rounded(.up))), bottom = min(down - 1, Int(y + reach))
                guard left <= right, top <= bottom else { continue }
                for row in top...bottom {
                    let dy = Float(row) - y
                    for column in left...right {
                        let dx = Float(column) - x
                        let near: Float = max(0, 1 - (dx * dx + dy * dy) / (reach * reach))
                        amount[row * across + column] += near * near * near
                    }
                }
            }
        }
    }

    /// Rounds the edge and gives the top slow waves. Returns the part the slime covers.
    private mutating func swell() -> Box {
        var box = Box()
        for index in thick.indices { thick[index] = 0 }
        for row in 1..<(Self.down - 1) {
            for column in 1..<(Self.across - 1) {
                let index = row * Self.across + column
                let over = amount[index] - 0.9
                guard over > -0.25 else { continue }
                box.left = min(box.left, column)
                box.top = min(box.top, row)
                box.right = max(box.right, column)
                box.bottom = max(box.bottom, row)
                guard over > 0 else { continue }
                let full: Float = 1 - exp(-0.62 * over)
                let i = Float(column), j = Float(row)
                let wave: Float = sin(i * 0.105 + 1.3) * cos(j * 0.13 + i * 0.03)
                thick[index] = 21 * full.squareRoot() + 1.5 * full * wave
            }
        }
        return box
    }

    /// A finger's hollow, with a low ridge around it.
    private mutating func press(_ dent: SlimeBody.Dent) {
        let x = dent.x / 2, y = dent.y / 2
        let top = max(1, Int(y - 19)), bottom = min(Self.down - 1, Int(y + 19))
        let left = max(1, Int(x - 19)), right = min(Self.across - 1, Int(x + 19))
        guard top < bottom, left < right else { return }
        for row in top..<bottom {
            for column in left..<right {
                let index = row * Self.across + column
                guard thick[index] > 0 else { continue }
                let far = hypot(Float(column) - x, Float(row) - y)
                let hollow: Float = 15 * exp(-far * far / 42), ridge: Float = 3.5 * exp(-(far - 12) * (far - 12) / 14)
                thick[index] = max(1.5, thick[index] - dent.depth * (hollow - ridge))
            }
        }
    }

    private mutating func smooth() {
        let across = Self.across
        thick.withUnsafeBufferPointer { from in
            spare.withUnsafeMutableBufferPointer { to in
                for index in across..<(across * (Self.down - 1)) {
                    guard from[index] > 0 else {
                        to[index] = 0
                        continue
                    }
                    let sides: Float = from[index - 1] + from[index + 1] + from[index - across] + from[index + across]
                    let above: Float = from[index - across - 1] + from[index - across + 1]
                    let below: Float = from[index + across - 1] + from[index + across + 1]
                    to[index] = (from[index] * 4 + sides * 2 + above + below) / 16
                }
            }
        }
        swap(&thick, &spare)
    }

    private func shade(_ box: Box) -> Picture? {
        let across = Self.across, fine = Self.fine, ball = Self.ball
        let left = max(1, box.left - 1), top = max(1, box.top - 1)
        let right = min(across - 2, box.right + 2), bottom = min(Self.down - 2, box.bottom + 2)
        guard left < right, top < bottom else { return nil }
        let wide = (right - left) * fine, high = (bottom - top) * fine
        var pixels = [UInt32](repeating: 0, count: wide * high)
        pixels.withUnsafeMutableBufferPointer { pixels in
            amount.withUnsafeBufferPointer { amount in
                thick.withUnsafeBufferPointer { thick in
                    Self.light.withUnsafeBufferPointer { light in
                        for y in 0..<high {
                            let row = top + y / fine, v = Float(y % fine) / Float(fine)
                            for x in 0..<wide {
                                let u = Float(x % fine) / Float(fine)
                                let k = row * across + left + x / fine
                                // The four grid points around this pixel, and how near each is.
                                let share = SIMD4<Float>((1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v)
                                func blend(_ map: UnsafeBufferPointer<Float>, _ at: Int) -> Float {
                                    let four = SIMD4<Float>(map[at], map[at + 1], map[at + across], map[at + across + 1])
                                    return (four * share).sum()
                                }
                                let solid: Float = min(1, (blend(amount, k) - 0.8) * 5.5)
                                guard solid > 0 else { continue }
                                let depth = blend(thick, k)
                                let nx: Float = -0.62 * (blend(thick, k + 1) - blend(thick, k - 1))
                                let ny: Float = -0.62 * (blend(thick, k + across) - blend(thick, k - across))
                                let flat: Float = 127 / (1 + nx * nx + ny * ny).squareRoot()
                                let color = light[Int(ny * flat + 127.5) * ball + Int(nx * flat + 127.5)]
                                let alpha: Float = solid * (208 + min(47, depth * 3))
                                let lit = color * ((0.8 + min(0.24, depth * 0.011)) * alpha / 255)
                                let red = UInt32(min(alpha, lit.x)), green = UInt32(min(alpha, lit.y)), blue = UInt32(min(alpha, lit.z))
                                pixels[y * wide + x] = red | green << 8 | blue << 16 | UInt32(alpha) << 24
                            }
                        }
                    }
                }
            }
        }
        guard let image = Bitmap.image(pixels, width: wide, height: high, alpha: .premultipliedLast) else { return nil }
        let place = CGRect(x: 2 * left, y: 2 * top, width: 2 * (right - left), height: 2 * (bottom - top))
        return Picture(image: image, place: place)
    }
}

/// One blob for the whole app.
@MainActor
final class SlimeToy: FidgetToy {
    static let shared = SlimeToy()
    private(set) var slime = SlimeBody()
    private var surface = SlimeSurface()
    private var kept: SlimeSurface.Picture?

    /// Air caught in the slime.
    struct Air {
        let point: Int
        let x: CGFloat, y: CGFloat
        let radius: CGFloat
    }

    let air: [Air]

    override init() {
        let count = SlimeBody().points.count
        air = (1...26).map { index in
            func part(_ by: Double) -> Double { (Double(index) * by).truncatingRemainder(dividingBy: 1) }
            let size = part(0.414)
            return Air(point: Int(part(0.618) * Double(count)), x: part(0.755) * 10 - 5, y: part(0.57) * 10 - 5, radius: 0.8 + size * size * 3)
        }
    }

    var picture: SlimeSurface.Picture? {
        if kept == nil { kept = surface.picture(slime) }
        return kept
    }

    /// Where the slime is thick enough to show a bubble of air.
    func holds(_ point: CGPoint) -> Bool {
        let column = Int(point.x / 2), row = Int(point.y / 2)
        guard (0..<SlimeSurface.across).contains(column), (0..<SlimeSurface.down).contains(row) else { return false }
        return surface.amount[row * SlimeSurface.across + column] >= 2.2
    }

    func press(_ point: CGPoint) {
        guard slime.grab(point) else { return }
        FidgetSound.squish.play()
        hold(true)
    }

    func move(_ point: CGPoint) {
        guard slime.held else { return }
        let before = Int(slime.pulled / 45)
        slime.pull(point)
        if Int(slime.pulled / 45) > before { FidgetSound.squish.play(0.4) }
        wake()
    }

    func letGo() {
        guard slime.held else { return }
        (slime.pulled > 30 ? FidgetSound.snap : .settle).play()
        slime.letGo()
        hold(false)
    }

    func poke() {
        slime.poke(CGPoint(x: .random(in: 190...260), y: .random(in: 150...186)))
        FidgetSound.squish.play()
        wake()
    }

    override func advance(_ time: Double) -> Bool {
        kept = nil
        return slime.step(time)
    }

    override func settle() {
        slime.rest()
        kept = nil
    }
}

struct SlimeCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var toy = SlimeToy.shared

    var body: some View {
        FidgetScene(toy, press: { _ in
            FidgetPress(active: interaction, down: { toy.press($0) }, moved: { toy.move($0) }, up: { toy.letGo() })
        }, draw: draw)
        .keyStop { toy.poke() }
        .help("Poke the slime, or grab an edge and pull")
        .accessibilityElement(children: .ignore).accessibilityLabel("A blob of green slime")
        .accessibilityAction(named: "Poke it") { toy.poke() }
    }

    private func draw(_ context: GraphicsContext) {
        guard let picture = toy.picture else { return }
        var raised = context
        raised.addFilter(.shadow(color: CardArtwork.color(0x0e0228).opacity(0.62), radius: 7, x: 6, y: 8.7))
        raised.draw(Image(decorative: picture.image, scale: 1), in: picture.place)
        for bubble in toy.air {
            let point = toy.slime.points[bubble.point]
            let place = CGPoint(x: CGFloat(point.x) + bubble.x, y: CGFloat(point.y) + bubble.y), r = bubble.radius
            guard toy.holds(place) else { continue }
            let ball = Path(ellipseIn: CGRect(x: place.x - r, y: place.y - r, width: 2 * r, height: 2 * r))
            context.fill(ball, with: .color(CardArtwork.color(0x145a08).opacity(0.28)))
            var edge = Path()
            edge.addArc(center: place, radius: r, startAngle: .radians(0.2), endAngle: .radians(1.9), clockwise: false)
            context.stroke(edge, with: .color(CardArtwork.color(0xebffbe).opacity(0.55)), lineWidth: 0.8)
            context.fill(Path(CGRect(x: place.x - r * 0.45, y: place.y - r * 0.45, width: 0.8, height: 0.8)), with: .color(.white.opacity(0.7)))
        }
    }
}
