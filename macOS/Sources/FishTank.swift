import SwiftUI

struct FishTank {
    struct Kind {
        let body: UInt32, back: UInt32, stripe: UInt32
        let size: Double
    }

    struct Fish {
        let kind: Int
        var x = Double.random(in: 30...194), y = Double.random(in: 45...105)
        var vx = Double.random(in: -8...8), vy = 0.0
        /// 1 facing right, -1 facing left and in between while turning.
        var face = 1.0
        var fat = 0.0
        var wag = Double.random(in: 0...9)
        var goal: CGPoint?
        /// Seconds left of a startled dash.
        var dash = 0.0
        var size: Double { FishTank.kinds[kind].size }
    }

    struct Flake {
        var x: Double, y: Double
        let radius: Double, color: UInt32
        var age = 0.0
    }

    struct Bubble { var x: Double, y: Double; let radius: Double }

    static let kinds = [
        Kind(body: 0xff8a2b, back: 0xe2571b, stripe: 0xfff4e2, size: 12),
        Kind(body: 0xffd83d, back: 0xf0a51f, stripe: 0x3c3a66, size: 10),
        Kind(body: 0x5fb4ff, back: 0x2b62d9, stripe: 0xd9f3ff, size: 9),
        Kind(body: 0xff7fa8, back: 0xcf3f7a, stripe: 0xffd9e6, size: 11),
        Kind(body: 0xb9f06a, back: 0x55b04a, stripe: 0xf6ffd9, size: 7)
    ]
    static let width = 224.0, height = 140.0
    static let size = CGSize(width: width, height: height)
    static let floor = 119.0
    static let most = 8
    /// How long a flake lasts.
    static let shelfLife = 24.0
    private(set) var fish: [Fish]
    private(set) var food: [Flake] = []
    private(set) var bubbles: [Bubble] = []
    private(set) var time = 0.0

    init(count: Int) { fish = (0..<min(Self.most, max(1, count))).map { Fish(kind: $0 % Self.kinds.count) } }

    mutating func add() { if fish.count < Self.most { fish.append(Fish(kind: fish.count % Self.kinds.count)) } }
    mutating func remove() { if fish.count > 1 { fish.removeLast() } }

    /// Startles a fish, or drops food where there is only water.
    mutating func tap(_ point: CGPoint) {
        let x = Double(point.x), y = Double(point.y)
        if let hit = fish.indices.first(where: { hypot(fish[$0].x - x, fish[$0].y - y) < fish[$0].size }) {
            fish[hit].dash = 0.6
            fish[hit].goal = CGPoint(x: x < Self.width / 2 ? Self.width - 20 : 20, y: Double.random(in: 40...105))
            return
        }
        guard food.count <= 40 else { return }
        for index in 0..<5 {
            food.append(Flake(x: min(Self.width - 6, max(6, x + Double.random(in: -9...9))),
                              y: max(30, min(y, 100)) + Double.random(in: -4...4),
                              radius: .random(in: 1...1.7), color: [0xff9f43, 0xffd66b, 0xe2553d][index % 3]))
        }
    }

    /// Returns how many flakes were eaten.
    mutating func advance(_ step: Double) -> Int {
        guard step > 0 else { return 0 }
        time += step
        var eaten = 0
        for index in fish.indices { if swim(index, step) { eaten += 1 } }
        for index in food.indices {
            food[index].age += step
            if food[index].y < Self.floor - 1 {
                food[index].y += 9 * step
                food[index].x += sin(food[index].age * 3 + food[index].radius * 9) * 4 * step
            }
        }
        food.removeAll { $0.age >= Self.shelfLife }
        // The air stone sits behind the pot.
        if .random(in: 0..<1) < step * 1.6 {
            bubbles.append(Bubble(x: 168 + .random(in: -1...1), y: Self.floor - 8, radius: .random(in: 0.7...1.8)))
        }
        for index in bubbles.indices {
            bubbles[index].y -= (14 + bubbles[index].radius * 7) * step
            bubbles[index].x += sin(bubbles[index].y / 5) * 3 * step
        }
        bubbles.removeAll { $0.y <= 6 }
        return eaten
    }

    private mutating func swim(_ index: Int, _ step: Double) -> Bool {
        var one = fish[index]
        var ate = false
        var speed = 11.0
        let near = food.indices.map { ($0, hypot(food[$0].x - one.x, food[$0].y - one.y)) }.min { $0.1 < $1.1 }
        if let near, near.1 < 130, one.dash <= 0 {
            // Swim so that the mouth meets the food.
            one.goal = CGPoint(x: food[near.0].x - one.face * one.size * 0.8, y: food[near.0].y)
            speed = 46
            if near.1 < one.size * 1.15 {
                food.remove(at: near.0)
                one.fat = min(1, one.fat + 0.22)
                ate = true
            }
        } else {
            let arrived: Bool = one.goal.map { hypot(Double($0.x) - one.x, Double($0.y) - one.y) < 8 } ?? true
            if arrived || .random(in: 0..<1) < step * 0.12 {
                one.goal = CGPoint(x: Double.random(in: 18...206), y: Double.random(in: 36...107))
            }
        }
        if one.dash > 0 {
            one.dash -= step
            speed = 95
        }
        let goal = one.goal ?? CGPoint(x: one.x, y: one.y)
        let dx = Double(goal.x) - one.x, dy = Double(goal.y) - one.y, far = max(0.001, hypot(dx, dy))
        one.vx += (dx / far * speed - one.vx) * step * 2.2
        one.vy += (dy / far * speed * 0.7 - one.vy) * step * 2.2
        one.x = min(Self.width - 10, max(10, one.x + one.vx * step))
        one.y = min(Self.floor - 6, max(30, one.y + one.vy * step))
        if abs(one.vx) > 1.5 { one.face += ((one.vx > 0 ? 1 : -1) - one.face) * min(1, step * 6) }
        one.wag += step * (4 + hypot(one.vx, one.vy) * 0.28)
        one.fat = max(0, one.fat - step * 0.012)
        if .random(in: 0..<1) < step * 0.12 {
            bubbles.append(Bubble(x: one.x + one.face * one.size, y: one.y, radius: .random(in: 0.8...1.7)))
        }
        fish[index] = one
        return ate
    }
}

/// One tank for the whole app.
@MainActor
final class TankSession: ObservableObject {
    static let shared = TankSession()
    private(set) var tank: FishTank
    @Published private(set) var count: Int
    @Published private(set) var eaten = 0
    private var fedOn: String
    private let defaults: UserDefaults
    private var clock = CalmClock()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let tank = FishTank(count: defaults.object(forKey: "FishTankCount") as? Int ?? 5)
        self.tank = tank
        count = tank.fish.count
        fedOn = defaults.string(forKey: "FishTankFedOn") ?? ""
        eaten = defaults.integer(forKey: "FishTankEaten")
    }

    func fed(on date: Date) -> Int { fedOn == CalendarDay.key(date) ? eaten : 0 }

    func scene(at date: Date) -> FishTank {
        let meals = tank.advance(clock.step(to: date))
        if meals > 0 {
            // Not during the drawing that found out.
            DispatchQueue.main.async { [weak self] in self?.record(meals: meals, on: date) }
        }
        return tank
    }

    func record(meals: Int, on date: Date) {
        eaten = fed(on: date) + meals
        fedOn = CalendarDay.key(date)
        defaults.set(fedOn, forKey: "FishTankFedOn")
        defaults.set(eaten, forKey: "FishTankEaten")
    }

    func tap(_ point: CGPoint) { tank.tap(point) }

    func stock(_ change: Int) {
        if change > 0 { tank.add() } else { tank.remove() }
        count = tank.fish.count
        defaults.set(count, forKey: "FishTankCount")
    }
}

/// A local date as text, such as 2026-12-26.
enum CalendarDay {
    static func key(_ date: Date, in zone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
    }
}

struct FishTankCard: View {
    let now: Date
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var session = TankSession.shared
    @State private var touches = 0

    var body: some View {
        GeometryReader { proxy in
            let fit = SceneFit(FishTank.size, filling: proxy.size)
            CalmTimeline(touches: touches) { date in
                TankScene(tank: session.scene(at: date), fit: fit)
            }
            .pressing(active: interaction, down: { point in
                session.tap(fit.scene(point))
                touches += 1
            })
        }
        .overlay(alignment: .bottom) {
            Text(caption).font(.system(size: 11, weight: .semibold)).foregroundStyle(CardArtwork.color(0x3a2409))
                .padding(.bottom, 3).allowsHitTesting(false)
        }
        .contextMenu {
            Button("Add a Fish") { session.stock(1) }.disabled(session.count >= FishTank.most)
            Button("Take a Fish Out") { session.stock(-1) }.disabled(session.count <= 1)
        }
        .help("Click the water to feed the fish. Right-click to add a fish or take one out.")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fish tank with \(session.count) fish").accessibilityValue(caption)
        .accessibilityAction(named: "Feed the fish") {
            session.tap(CGPoint(x: 112, y: 40))
            touches += 1
        }
        .behindHeader()
    }

    private var caption: String {
        switch session.fed(on: now) {
        case 0: "Click the water to feed them"
        case 1: "1 flake eaten today"
        case let eaten: "\(eaten) flakes eaten today"
        }
    }
}

private struct TankScene: View {
    let tank: FishTank
    let fit: SceneFit

    private static let hills = Path(drawing: "M0 119C40 92 74 118 104 110C140 98 180 122 224 100V140H0z")
    private static let sand = Path(drawing: "M0 121Q60 114 120 120Q180 125 224 117V140H0z")
    private static let pot = Path(drawing: "M128 124L133 104H157L162 124z")
    private static let hole = Path(drawing: "M138 124V120C138 110.500 152 110.500 152 120V124z")
    private static let weeds: [(Double, Double, UInt32)] = [
        (14, 52, 0x1f8a5b), (22, 36, 0x37b36c), (31, 58, 0x1c7a58), (188, 44, 0x2fa565), (197, 66, 0x1b7552), (207, 40, 0x3cbf74)
    ]

    private func ink(_ value: UInt32) -> GraphicsContext.Shading { .color(CardArtwork.color(value)) }

    var body: some View {
        Canvas { context, _ in
            fit.apply(to: &context)
            let width = FishTank.width, height = FishTank.height
            let water = Gradient(colors: [CardArtwork.color(0x2aa7c4), CardArtwork.color(0x0f6f9c), CardArtwork.color(0x0a3d6b)])
            context.fill(Path(CGRect(origin: .zero, size: FishTank.size)),
                         with: .linearGradient(water, startPoint: .zero, endPoint: CGPoint(x: 0, y: height)))
            for x in [20.0, 84, 150] {
                let sway = sin(tank.time * 0.4 + x) * 6
                let ray = Path { path in
                    path.addLines([CGPoint(x: x, y: 0), CGPoint(x: x + 26, y: 0), CGPoint(x: x + 62 + sway, y: height), CGPoint(x: x + 14 + sway, y: height)])
                    path.closeSubpath()
                }
                context.fill(ray, with: .color(.white.opacity(0.07)))
            }
            context.fill(Self.hills, with: ink(0x0b2f55))
            for weed in Self.weeds { leaf(weed, in: context) }
            let sandy = Gradient(colors: [CardArtwork.color(0xf0d49a), CardArtwork.color(0xb98d55)])
            context.fill(Self.sand, with: .linearGradient(sandy, startPoint: CGPoint(x: 0, y: FishTank.floor), endPoint: CGPoint(x: 0, y: height)))
            context.fill(Self.pot, with: ink(0xa8512f))
            context.fill(Path(CGRect(x: 130, y: 100, width: 30, height: 6)), with: ink(0xc96a3f))
            context.fill(Self.hole, with: ink(0x3a1a18))
            for one in tank.fish { draw(one, in: context) }
            for flake in tank.food {
                let fade = min(1, (FishTank.shelfLife - flake.age) / 3)
                context.fill(Path(CGRect(x: flake.x - flake.radius, y: flake.y - flake.radius * 0.6, width: flake.radius * 2, height: flake.radius * 1.2)),
                             with: .color(CardArtwork.color(flake.color).opacity(fade)))
            }
            var bubbles = Path()
            for bubble in tank.bubbles where bubble.x > 0 && bubble.x < width {
                bubbles.addEllipse(in: CGRect(x: bubble.x - bubble.radius, y: bubble.y - bubble.radius, width: 2 * bubble.radius, height: 2 * bubble.radius))
            }
            context.fill(bubbles, with: .color(.white.opacity(0.15)))
            context.stroke(bubbles, with: .color(.white.opacity(0.7)), lineWidth: 0.6)
        }
    }

    private func leaf(_ weed: (Double, Double, UInt32), in context: GraphicsContext) {
        let (x, high, color) = weed
        let sway = sin(tank.time * 1.1 + x) * 5, floor = FishTank.floor
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        let shape = Path { path in
            path.move(to: at(x - 3, floor + 4))
            path.addCurve(to: at(x + sway * 1.6, floor - high), control1: at(x - 7, floor - high * 0.4), control2: at(x + sway - 3, floor - high * 0.6))
            path.addCurve(to: at(x + 3, floor + 4), control1: at(x + sway + 5, floor - high * 0.5), control2: at(x + 6, floor - high * 0.35))
        }
        context.fill(shape, with: ink(color))
    }

    /// Drawn facing right, in units of the fish's size.
    private func draw(_ one: FishTank.Fish, in context: GraphicsContext) {
        let kind = FishTank.kinds[one.kind]
        let wag = sin(one.wag) * 0.32, tall = 0.56 + one.fat * 0.16
        var context = context
        context.translateBy(x: one.x, y: one.y)
        let tilt = max(-0.4, min(0.4, one.vy / 70)) * (one.face < 0 ? -1 : 1)
        context.rotate(by: .radians(tilt))
        // Never so thin that a turning fish vanishes.
        let face: Double = abs(one.face) < 0.15 ? (one.face < 0 ? -0.15 : 0.15) : one.face
        context.scaleBy(x: face * kind.size, y: kind.size)
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        let fins = Path { path in
            path.move(to: at(-0.75, 0))
            path.addQuadCurve(to: at(-1.6, -0.62 - wag * 0.4), control: at(-1.2, -0.2))
            path.addQuadCurve(to: at(-1.6, 0.62 - wag * 0.4), control: at(-1.35, wag * 0.5))
            path.addQuadCurve(to: at(-0.75, 0), control: at(-1.2, 0.2))
            path.closeSubpath()
            path.move(to: at(-0.5, -tall * 0.75))
            path.addQuadCurve(to: at(0.35, -tall * 0.8), control: at(-0.1, -tall - 0.5))
            path.closeSubpath()
            path.move(to: at(-0.25, tall * 0.8))
            path.addQuadCurve(to: at(0.1, tall * 0.85), control: at(-0.35, tall + 0.35))
            path.closeSubpath()
        }
        context.fill(fins, with: ink(kind.back))
        let body = Path { path in
            path.move(to: at(1, 0))
            path.addCurve(to: at(-1, 0), control1: at(0.7, -tall * 1.35), control2: at(-0.5, -tall * 1.25))
            path.addCurve(to: at(1, 0), control1: at(-0.5, tall * 1.25), control2: at(0.7, tall * 1.35))
        }
        let shade = Gradient(stops: [.init(color: CardArtwork.color(kind.back), location: 0), .init(color: CardArtwork.color(kind.body), location: 0.45)])
        context.fill(body, with: .linearGradient(shade, startPoint: at(0, -tall), endPoint: at(0, tall)))
        var stripes = context
        stripes.clip(to: body)
        for x in [0.22, -0.42] {
            stripes.fill(Path(ellipseIn: CGRect(x: x - 0.1, y: -1, width: 0.2, height: 2)), with: ink(kind.stripe))
        }
        var fin = context
        fin.translateBy(x: -0.05, y: 0.14)
        fin.rotate(by: .radians(0.5 + wag))
        fin.fill(Path(ellipseIn: CGRect(x: -0.28, y: -0.14, width: 0.56, height: 0.28)), with: ink(kind.back))
        context.fill(Path(ellipseIn: CGRect(x: 0.43, y: -0.29, width: 0.34, height: 0.34)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: 0.55, y: -0.21, width: 0.18, height: 0.18)), with: ink(0x14172b))
    }
}
