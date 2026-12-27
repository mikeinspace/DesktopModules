import SwiftUI

struct FishTank {
    struct Kind {
        /// The name of its picture in `Resources/Scenes`.
        let picture: String
        let size: Double
    }

    struct Fish {
        let kind: Int
        /// From 0 at the back to 1 at the glass.
        let near: Double
        var x = Double.random(in: 30...194), y = Double.random(in: 45...105)
        var vx = Double.random(in: -8...8), vy = 0.0
        /// Degrees turned: 0 facing right, 180 facing left.
        var turn = Bool.random() ? 0.0 : 180
        var fat = 0.0
        var wag = Double.random(in: 0...9)
        var goal: CGPoint?
        /// Seconds left of a startled dash.
        var dash = 0.0
        var size: Double { FishTank.kinds[kind].size }
        var face: Double { turn < 90 ? 1 : -1 }

        init(place: Int) {
            kind = place % FishTank.kinds.count
            near = FishTank.depths[place % FishTank.depths.count]
        }
    }

    struct Flake {
        var x: Double, y: Double
        let radius: Double, color: UInt32
        var age = 0.0
    }

    struct Bubble { var x: Double, y: Double; let radius: Double }

    /// The order is what a saved tank counts on.
    static let kinds = [
        Kind(picture: "Clownfish", size: 12),
        Kind(picture: "YellowTang", size: 11.5),
        Kind(picture: "BlueTang", size: 11),
        Kind(picture: "Anthias", size: 11),
        Kind(picture: "Chromis", size: 7.5)
    ]
    /// How near the glass each fish keeps.
    private static let depths = [1, 0.62, 0.2, 0.8, 0.4, 0.1, 0.9, 0.5]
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

    init(count: Int) { fish = (0..<min(Self.most, max(1, count))).map { Fish(place: $0) } }

    mutating func add() { if fish.count < Self.most { fish.append(Fish(place: fish.count)) } }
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
                              radius: .random(in: 1...1.8), color: [0xd9742c, 0xe6b352, 0xb8402c][index % 3]))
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
            bubbles.append(Bubble(x: 171 + .random(in: -1.5...1.5), y: 104, radius: .random(in: 0.8...2.1)))
        }
        for index in bubbles.indices {
            bubbles[index].y -= (14 + bubbles[index].radius * 7) * step
            bubbles[index].x += sin(bubbles[index].y / 5) * 3 * step
        }
        bubbles.removeAll { $0.y <= 3 }
        return eaten
    }

    private mutating func swim(_ index: Int, _ step: Double) -> Bool {
        var one = fish[index]
        var ate = false
        var speed = 9.0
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
        if abs(one.vx) > 1.5 {
            let left = (one.vx > 0 ? 0 : 180) - one.turn, most = step * (one.dash > 0 ? 560 : 260)
            one.turn += min(most, max(-most, left))
        }
        one.wag += step * (5 + hypot(one.vx, one.vy) * 0.34)
        one.fat = max(0, one.fat - step * 0.012)
        if .random(in: 0..<1) < step * 0.06 {
            bubbles.append(Bubble(x: one.x + one.face * one.size, y: one.y, radius: .random(in: 0.6...1.2)))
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
    private static let dusk = CardArtwork.color(0x031e34)

    var body: some View {
        GeometryReader { proxy in
            let fit = SceneFit(FishTank.size, filling: proxy.size)
            CalmTimeline(touches: touches) { date in
                TankScene(tank: session.scene(at: date), fit: fit)
            }
            // What never moves is drawn only once.
            .background { TankBackdrop(fit: fit) }
            .overlay {
                // Darker at the top, so the title stays easy to read.
                LinearGradient(stops: [.init(color: Self.dusk.opacity(0.55), location: 0), .init(color: Self.dusk.opacity(0), location: 34 / FishTank.height)],
                               startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
            }
            .pressing(active: interaction, down: { point in
                session.tap(fit.scene(point))
                touches += 1
            })
        }
        .overlay(alignment: .bottom) {
            Text(caption).font(.system(size: 11, weight: .semibold)).foregroundStyle(CardArtwork.color(0x2c1a06))
                .shadow(color: CardArtwork.color(0xfff0cd).opacity(0.9), radius: 1)
                .shadow(color: CardArtwork.color(0xfff0cd).opacity(0.95), radius: 2)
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

/// The light in the water, worked out point by point as clear pictures. Drawing it with blend modes takes far longer.
private enum TankLight {
    /// The size of the picture of the sand's light.
    static let width = 512, height = 34
    /// The rays are soft enough for one point in four.
    private static let rayWidth = 112, rayHeight = 70
    private static let slants: [(x: Double, width: Double, light: Double)] = [(18, 20, 0.16), (66, 34, 0.12), (128, 16, 0.17), (176, 28, 0.11)]
    private static let side = 256

    /// Rays that slant down from the surface and fade out above the sand.
    static func rays(at time: Double) -> CGImage? {
        var pixels = [UInt32](repeating: 0, count: rayWidth * rayHeight)
        let beams = slants.map { ray in
            (left: ray.x, right: ray.x + ray.width, sway: sin(time * 0.35 + ray.x) * 7, spread: ray.width * 0.7 + 26,
             light: 3 * ray.light * (0.4 + 0.14 * sin(time * 0.8 + ray.x * 2)))
        }
        for row in 0..<rayHeight {
            let down = (Double(row) + 0.5) * 2 / 118
            guard down < 1 else { break }
            for column in 0..<rayWidth {
                let x = (Double(column) + 0.5) * 2
                var dark = 1.0
                for beam in beams {
                    let near = (x - beam.left - down * (20 + beam.sway)) / 9, far = (beam.right + down * (beam.spread + beam.sway) - x) / 9
                    guard near > 0, far > 0 else { continue }
                    dark *= 1 - beam.light * (1 - down) * min(1, near) * min(1, far)
                }
                let light = 1 - dark
                pixels[row * rayWidth + column] = UInt32(170 * light) | UInt32(235 * light) << 8 | UInt32(245 * light) << 16 | UInt32(255 * light) << 24
            }
        }
        return Bitmap.image(pixels, width: rayWidth, height: rayHeight, alpha: .premultipliedLast)
    }

    // MARK: Ripples on the sand

    /// It repeats without a seam.
    private static let net: [Float] = {
        (0..<side * side).map { index in
            let px = Double(index % side) / Double(side) * 2 * .pi - 250, py = Double(index / side) / Double(side) * 2 * .pi - 250
            var a = px, b = py, sum = 1.0
            for turn in 1...5 {
                let t = 3 * (1 - 3.5 / Double(turn))
                let next = px + cos(t - a) + sin(t + b)
                b = py + sin(t - b) + cos(t + a)
                a = next
                sum += 1 / hypot(px / (sin(a + t) / 0.005), py / (cos(b + t) / 0.005))
            }
            return Float(min(1, pow(abs(1.17 - pow(sum / 5, 1.4)), 8)))
        }
    }()

    /// Two bright nets drift across each other, and light shows where both are bright. They shrink toward the back.
    static func ripples(at time: Double) -> CGImage? {
        var pixels = [UInt32](repeating: 0, count: width * height)
        let sides = Double(side)
        func wrap(_ value: Double) -> Float { Float(value - (value / sides).rounded(.down) * sides) }
        net.withUnsafeBufferPointer { net in
            func light(_ x: Float, _ y: Float) -> Float {
                let left = Int(x), top = Int(y), dx = x - Float(left), dy = y - Float(top)
                let x0 = left & 255, x1 = (left + 1) & 255, y0 = (top & 255) << 8, y1 = ((top + 1) & 255) << 8
                let above: Float = net[y0 + x0] * (1 - dx) + net[y0 + x1] * dx
                let below: Float = net[y1 + x0] * (1 - dx) + net[y1 + x1] * dx
                return above * (1 - dy) + below * dy
            }
            let firstX = wrap(-time * 7), firstY = wrap(-time * 5)
            let secondX = wrap(time * 6 - 90), secondY = wrap(-40 - time * 8)
            for row in 0..<height {
                let step = Float(side) * (0.5 + Float(row) / 40) / Float(width), down = Float(row * 6 % 250 + 1)
                let cover = min(1, Float(row) / 14)
                for column in 0..<width {
                    let across = Float(column - width / 2) * step + Float(side)
                    let value = min(light(across + firstX, down + firstY), light(across + secondX, down + secondY))
                    // White where it is bright, and a thin shade between.
                    let bright = max(0, 2 * value - 1) * 0.5 * cover, shade = max(0, 1 - 2 * value) * 0.17 * cover
                    let white = UInt32(255 * bright), opacity = UInt32(255 * (bright + shade))
                    pixels[row * width + column] = white | white << 8 | white << 16 | opacity << 24
                }
            }
        }
        return Bitmap.image(pixels, width: width, height: height, alpha: .premultipliedLast)
    }
}

/// The reef, which stays as it is behind the water.
private struct TankBackdrop: View {
    let fit: SceneFit
    private static let reef = ScenePicture.image("Reef")

    var body: some View {
        Canvas { context, _ in
            fit.apply(to: &context)
            let whole = CGRect(origin: .zero, size: FishTank.size)
            if let reef = Self.reef {
                context.draw(reef, in: whole)
            } else {
                let water = Gradient(colors: [CardArtwork.color(0x1b87ad), CardArtwork.color(0x0a4a72)])
                context.fill(Path(whole), with: .linearGradient(water, startPoint: .zero, endPoint: CGPoint(x: 0, y: FishTank.height)))
            }
        }
    }
}

private struct TankScene: View {
    let tank: FishTank
    let fit: SceneFit

    /// A plant that sways in strips, more toward the top. Its place matches the reef's picture.
    private struct Plant {
        let place: CGRect
        let sway: Double
        let strips: [ScenePicture.Piece]

        init(_ name: String, _ place: CGRect, sway: Double, strips: Int) {
            self.place = place
            self.sway = sway
            self.strips = ScenePicture.pieces(name, across: 1, down: strips, overlap: 1)
        }
    }

    private static let anemone = Plant("Anemone", CGRect(x: 56.17, y: 82.67, width: 50.17, height: 21.83), sway: 1.5, strips: 20)
    private static let grass = [Plant("GrassLeft", CGRect(x: 1.17, y: 59.5, width: 56.17, height: 68), sway: 3.4, strips: 40),
                                Plant("GrassRight", CGRect(x: 167.17, y: 56, width: 56.83, height: 72.17), sway: 3.4, strips: 40)]
    /// Each fish has eight strokes of the tail across and seven angles down, from side on to head on.
    private static let strokes = 8, angles = 7
    private static let swimmers = FishTank.kinds.map { ScenePicture.pieces($0.picture, across: strokes, down: angles) }
    /// Gradients take long to draw, so bubbles and shadows are pictures too.
    private static let bubble = round([(0xffffff, 0.28, 0), (0xbeebfa, 0.1, 0.7), (0xebfcff, 0.75, 0.93), (0xebfcff, 0.1, 1)], glint: true)
    private static let shadow = round([(0x141e28, 1, 0), (0x141e28, 0, 1)], glint: false)

    private static func round(_ stops: [(color: UInt32, opacity: CGFloat, place: CGFloat)], glint: Bool) -> Image? {
        let side = 64, middle = CGPoint(x: 32, y: 32)
        let colors = stops.map { Bitmap.color($0.color, $0.opacity) } as CFArray
        guard let context = Bitmap.context(side, side),
              let gradient = CGGradient(colorsSpace: Bitmap.space, colors: colors, locations: stops.map(\.place)) else { return nil }
        context.drawRadialGradient(gradient, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: 32, options: [])
        if glint {
            context.setFillColor(Bitmap.color(0xffffff, 0.95))
            context.fillEllipse(in: CGRect(x: 13.5, y: 12, width: 13, height: 13))
        }
        return context.makeImage().map { Image(decorative: $0, scale: 1) }
    }

    var body: some View {
        Canvas { context, _ in
            fit.apply(to: &context)
            light(in: context)
            let order = tank.fish.sorted { $0.near < $1.near }
            for one in order { shadow(one, in: context) }
            draw(Self.anemone, in: context)
            for one in order where one.near < 0.5 { draw(one, in: context) }
            for plant in Self.grass { draw(plant, in: context) }
            for bubble in tank.bubbles { draw(bubble, in: context) }
            for one in order where one.near >= 0.5 { draw(one, in: context) }
            for flake in tank.food { draw(flake, in: context) }
        }
    }

    private func light(in context: GraphicsContext) {
        if let ripples = TankLight.ripples(at: tank.time) {
            context.draw(Image(decorative: ripples, scale: 1), in: CGRect(x: 0, y: 106, width: FishTank.width, height: 34))
        }
        if let rays = TankLight.rays(at: tank.time) {
            context.draw(Image(decorative: rays, scale: 1), in: CGRect(origin: .zero, size: FishTank.size))
        }
    }

    /// A soft shadow on the sand, fainter as the fish swims higher.
    private func shadow(_ one: FishTank.Fish, in context: GraphicsContext) {
        guard let picture = Self.shadow else { return }
        let high = max(0, (FishTank.floor + 5 * one.near - one.y) / 80), radius = one.size * (1 + high * 0.6)
        var context = context
        context.opacity = max(0, 0.34 * (1 - high * 0.75))
        context.draw(picture, in: CGRect(x: one.x + 5 - radius, y: 112 + 12 * one.near - radius * 0.2, width: 2 * radius, height: radius * 0.4))
    }

    private func draw(_ plant: Plant, in context: GraphicsContext) {
        let place = plant.place, x = Double(place.minX)
        for strip in plant.strips {
            let up = 1 - Double(strip.top)
            let wave = sin(tank.time * 0.9 + x + up * 1.6) + 0.4 * sin(tank.time * 1.7 + x * 2 + up * 3)
            context.draw(strip.image, in: CGRect(x: x + plant.sway * pow(up, 1.5) * wave, y: place.minY + place.height * strip.top,
                                                 width: place.width, height: place.height * strip.height))
        }
    }

    private func draw(_ one: FishTank.Fish, in context: GraphicsContext) {
        let frames = Self.swimmers[one.kind], mirrored = one.turn > 90
        let row = min(Self.angles - 1, Int(((mirrored ? 180 - one.turn : one.turn) / 15).rounded()))
        let stroke = Int(one.wag / (2 * .pi) * Double(Self.strokes)) % Self.strokes
        let index = row * Self.strokes + stroke
        guard frames.indices.contains(index) else { return }
        var context = context
        context.translateBy(x: one.x, y: one.y)
        if mirrored { context.scaleBy(x: -1, y: 1) }
        let tilt = max(-0.45, min(0.45, one.vy / (abs(one.vx) + 14))) * abs(cos(one.turn * .pi / 180))
        context.rotate(by: .radians(tilt))
        context.scaleBy(x: 1, y: 1 + one.fat * 0.14)
        let across = one.size * 3.55 * (0.86 + 0.2 * one.near), down = across * 172 / 240
        context.draw(frames[index].image, in: CGRect(x: -across / 2, y: -down / 2, width: across, height: down))
    }

    private func draw(_ bubble: FishTank.Bubble, in context: GraphicsContext) {
        guard let picture = Self.bubble else { return }
        let radius = bubble.radius
        context.draw(picture, in: CGRect(x: bubble.x - radius, y: bubble.y - radius, width: 2 * radius, height: 2 * radius))
    }

    /// A ragged flake that tumbles as it sinks.
    private func draw(_ flake: FishTank.Flake, in context: GraphicsContext) {
        var context = context
        context.opacity = max(0, min(1, (FishTank.shelfLife - flake.age) / 3))
        context.translateBy(x: flake.x, y: flake.y)
        context.rotate(by: .radians(flake.age * 1.3 + flake.radius * 9))
        context.scaleBy(x: 1, y: 0.35 + 0.6 * abs(sin(flake.age * 2 + flake.radius * 5)))
        let shape = Path { path in
            path.addLines((0..<7).map { corner in
                let angle = Double(corner) * 0.9, far = flake.radius * (0.75 + 0.35 * sin(Double(corner) * 2.4 + flake.radius * 20))
                return CGPoint(x: cos(angle) * far, y: sin(angle) * far)
            })
            path.closeSubpath()
        }
        context.fill(shape, with: .color(CardArtwork.color(flake.color)))
    }
}
