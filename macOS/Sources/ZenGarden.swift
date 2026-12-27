import SwiftUI

/// A tray of sand: what was raked, in order, and the stones on it.
struct ZenTray: Codable, Equatable {
    struct Stone: Codable, Equatable {
        var x: Double, y: Double
        var radius: Double
        var look: Int
        var center: CGPoint { CGPoint(x: x, y: y) }
    }

    /// Either a rake's path or the rings around a stone.
    struct Mark: Codable, Equatable {
        var wide = true
        var path: [CGPoint] = []
        var ring: Stone?
    }

    static let size = CGSize(width: 156, height: 102)
    static let mostStones = 7
    static let mostPoints = 6000
    var marks: [Mark] = []
    var stones: [Stone] = []

    static var sample: ZenTray {
        let first = Stone(x: 45, y: 42, radius: 15, look: 0), second = Stone(x: 114, y: 68, radius: 11, look: 1)
        let rows: [Mark] = [8, 25, 42, 59, 76, 93].map { (y: Double) in
            Mark(path: (0..<44).map { CGPoint(x: Double($0) * 4 - 6, y: y + sin(Double($0) / 7) * 3) })
        }
        return ZenTray(marks: rows + [Mark(ring: first), Mark(ring: second)], stones: [first, second])
    }

    /// The oldest rakings are mostly raked over, so they go first.
    mutating func trim() {
        var points = marks.reduce(0) { $0 + $1.path.count + 1 }
        var drop = 0
        while points > Self.mostPoints, drop < marks.count - 1 {
            points -= marks[drop].path.count + 1
            drop += 1
        }
        marks.removeFirst(drop)
    }
}

/// Sand as a height at every point, lit from the upper left. `web/js/cards/zen.js` works the same way.
struct SandBed {
    /// A rake on its way across the sand.
    struct Rake {
        let wide: Bool
        var from: CGPoint
        var side: CGVector?
    }

    /// A part of the sand in pixels, up to but not including its far edges.
    struct Box { var left: Int, top: Int, right: Int, bottom: Int }

    static let fine: CGFloat = 6
    static let width = Int(ZenTray.size.width * fine), height = Int(ZenTray.size.height * fine)
    static let whole = Box(left: 0, top: 0, right: width, bottom: height)
    private static let gap: Float = 3.4, deep: Float = 0.5

    private static let grain: [Float] = {
        var seed: UInt32 = 7
        return (0..<width * height).map { _ in
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(seed) / Float(UInt32.max)
        }
    }()

    /// Smooth sand, with the faint swells a hand leaves.
    private static let level: [Float] = {
        var sand = [Float](repeating: 0, count: width * height)
        for y in 0..<height {
            let down = Float(y) / Float(height)
            for x in 0..<width {
                let across = Float(x) / Float(width)
                sand[y * width + x] = 0.16 * sin(across * 7 + down * 3) * cos(down * 6 - across * 2)
            }
        }
        return sand
    }()

    private(set) var heights = SandBed.level
    private var pixels = [UInt32](repeating: 0, count: SandBed.width * SandBed.height)

    /// The pixels within `reach` of a line, kept on the tray.
    private static func box(_ a: CGPoint, _ b: CGPoint, reach: CGFloat) -> Box {
        func pixel(_ value: CGFloat, _ most: Int) -> Int { min(most, max(0, Int(value.rounded(.down)))) }
        return Box(left: pixel((min(a.x, b.x) - reach) * fine, width), top: pixel((min(a.y, b.y) - reach) * fine, height),
                   right: pixel((max(a.x, b.x) + reach) * fine + 1, width), bottom: pixel((max(a.y, b.y) + reach) * fine + 1, height))
    }

    private static func ease(_ t: Float) -> Float { t * t * (3 - 2 * t) }

    /// Rakes on to a point. Returns what changed, or nothing until the rake has gone far enough to leave a mark.
    mutating func pull(_ rake: inout Rake, to point: CGPoint) -> Box? {
        let dx = Float(point.x - rake.from.x), dy = Float(point.y - rake.from.y)
        let far = hypot(dx, dy)
        guard far >= 1.5 else { return nil }
        let straight = CGVector(dx: CGFloat(-dy / far), dy: CGFloat(dx / far))
        let old = rake.side ?? straight
        var side = straight
        if rake.side != nil {
            // The rake turns with a little drag.
            side = CGVector(dx: old.dx * 0.55 + side.dx * 0.45, dy: old.dy * 0.55 + side.dy * 0.45)
            let length = hypot(side.dx, side.dy)
            side = length > 0.001 ? CGVector(dx: side.dx / length, dy: side.dy / length) : old
        }
        let tines = rake.wide ? 5 : 3
        let half = Float(tines) * Self.gap / 2, edge = half + 1.6
        let shift: Float = tines % 2 == 0 ? 0.5 : 0
        let earliest: Float = rake.side == nil ? -0.25 : -0.06
        let ox = Float(old.dx), oy = Float(old.dy), nx = Float(side.dx), ny = Float(side.dy)
        let ax = Float(rake.from.x), ay = Float(rake.from.y), fine = Float(Self.fine), width = Self.width
        let area = Self.box(rake.from, point, reach: CGFloat(edge))
        heights.withUnsafeMutableBufferPointer { sand in
            for y in area.top..<max(area.top, area.bottom) {
                let uy = Float(y) / fine - ay
                for x in area.left..<max(area.left, area.right) {
                    let ux = Float(x) / fine - ax
                    var t = (ux * dx + uy * dy) / (far * far)
                    guard t >= earliest, t <= 1.05 else { continue }
                    t = max(0, min(1, t))
                    let across = (ux - dx * t) * (ox + (nx - ox) * t) + (uy - dy * t) * (oy + (ny - oy) * t)
                    let off = abs(across)
                    guard off <= edge else { continue }
                    let groove: Float = off < half ? -Self.deep * cos(2 * .pi * (across / Self.gap + shift)) : Self.deep
                    let pull: Float = off < half ? 1 : Self.ease(1 - (off - half) / 1.6)
                    sand[y * width + x] += (groove - sand[y * width + x]) * pull
                }
            }
        }
        rake.from = point
        rake.side = side
        return area
    }

    /// Four rings round a stone. Returns what changed.
    mutating func ring(_ stone: ZenTray.Stone) -> Box {
        let cx = Float(stone.x), cy = Float(stone.y), radius = Float(stone.radius)
        let end = radius + Self.gap * 4, edge = radius + 15.2, fine = Float(Self.fine), width = Self.width
        let area = Self.box(stone.center, stone.center, reach: CGFloat(edge))
        heights.withUnsafeMutableBufferPointer { sand in
            for y in area.top..<max(area.top, area.bottom) {
                for x in area.left..<max(area.left, area.right) {
                    let far = hypot(Float(x) / fine - cx, Float(y) / fine - cy)
                    guard far <= edge else { continue }
                    let groove: Float = far < radius - 1 ? -0.4 : -Self.deep * cos(2 * .pi * (far - radius - 1.6) / Self.gap)
                    let pull: Float = far < end ? 1 : Self.ease(1 - (far - end) / (edge - end))
                    sand[y * width + x] += (groove - sand[y * width + x]) * pull
                }
            }
        }
        return area
    }

    /// Lights a part of the sand again.
    mutating func light(_ box: Box) {
        // The light on a pixel depends on its neighbors too.
        let left = max(0, box.left - 2), top = max(0, box.top - 2)
        let right = min(Self.width, box.right + 2), bottom = min(Self.height, box.bottom + 2)
        guard left < right, top < bottom else { return }
        let width = Self.width, height = Self.height, slope = Float(Self.fine) * 0.5
        heights.withUnsafeBufferPointer { sand in
            Self.grain.withUnsafeBufferPointer { grain in
                pixels.withUnsafeMutableBufferPointer { pixels in
                    for y in top..<bottom {
                        for x in left..<right {
                            let here = y * width + x
                            let west = x > 0 ? here - 1 : here, east = x < width - 1 ? here + 1 : here
                            let north = y > 0 ? here - width : here, south = y < height - 1 ? here + width : here
                            let sx: Float = (sand[east] - sand[west]) * slope + (grain[east] - grain[west]) * 0.42
                            let sy: Float = (sand[south] - sand[north]) * slope + (grain[south] - grain[north]) * 0.42
                            let facing: Float = max(0, 0.6 * sx + 0.52 * sy + 0.62)
                            let lit: Float = facing / (1 + sx * sx + sy * sy).squareRoot()
                            let open: Float = min(1, max(0, sand[here] + 0.7))
                            let shade: Float = (0.42 + 0.74 * lit) * (0.8 + 0.2 * open)
                            // A few dark and pale grains among the rest.
                            let speck = grain[(here * 7 + 13) % grain.count]
                            let tone: Float = speck > 0.985 ? 0.62 : speck > 0.95 ? 0.82 : speck < 0.05 ? 1.1 : 0.95 + 0.08 * grain[here]
                            let red = UInt32(min(255, (243 * shade + 10) * tone))
                            let green = UInt32(min(255, (219 * shade + 9) * tone))
                            let blue = UInt32(min(255, (174 * shade + 14) * tone))
                            pixels[here] = red | green << 8 | blue << 16 | 0xff00_0000
                        }
                    }
                }
            }
        }
    }

    mutating func smooth() { heights = Self.level }

    var picture: CGImage? { Bitmap.image(pixels, width: Self.width, height: Self.height) }
}

@MainActor
final class ZenGarden: ObservableObject {
    static let shared = ZenGarden()

    @Published private(set) var tray: ZenTray
    @Published private(set) var sand: CGImage?
    @Published private(set) var held: Int?
    /// The rakings before Smooth, until something else changes the sand.
    @Published private(set) var smoothed: [ZenTray.Mark]?
    private let defaults: UserDefaults
    private var bed = SandBed()
    private var rake: SandBed.Rake?
    private var path: [CGPoint] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: "ZenGarden").flatMap { try? JSONDecoder().decode(ZenTray.self, from: $0) }
        tray = saved ?? .sample
        redraw()
    }

    // MARK: Pointer

    func press(_ point: CGPoint, wide: Bool) {
        held = tray.stones.lastIndex { hypot($0.x - point.x, $0.y - point.y) < $0.radius + 4 }
        guard held == nil else { return }
        rake = SandBed.Rake(wide: wide, from: point)
        path = [point]
    }

    func move(to point: CGPoint) {
        if let held {
            tray.stones[held].x = point.x
            tray.stones[held].y = point.y
        } else if rake != nil, pull(to: point) {
            path.append(CGPoint(x: (point.x * 10).rounded() / 10, y: (point.y * 10).rounded() / 10))
        }
    }

    func release() {
        if let held {
            let stone = tray.stones[held]
            self.held = nil
            if CGRect(origin: .zero, size: ZenTray.size).insetBy(dx: -4, dy: -4).contains(stone.center) {
                settle(stone)
            } else {
                tray.stones.remove(at: held)
                save()
            }
        } else if let rake, path.count > 1 {
            tray.marks.append(ZenTray.Mark(wide: rake.wide, path: path))
            smoothed = nil
            save()
        }
        rake = nil
        path = []
    }

    // MARK: Buttons

    var hasRoom: Bool { tray.stones.count < ZenTray.mostStones }

    func addStone() {
        guard hasRoom else { return }
        let stone = ZenTray.Stone(x: .random(in: 25...131), y: .random(in: 22...80),
                                  radius: .random(in: 7...14), look: tray.stones.count)
        tray.stones.append(stone)
        settle(stone)
    }

    /// Smooths the sand, or brings back what was raked if that was the last change.
    func smooth() {
        if let smoothed {
            tray.marks = smoothed
            self.smoothed = nil
        } else {
            smoothed = tray.marks
            tray.marks = []
        }
        redraw()
        save()
    }

    private func settle(_ stone: ZenTray.Stone) {
        tray.marks.append(ZenTray.Mark(ring: stone))
        smoothed = nil
        bed.light(bed.ring(stone))
        sand = bed.picture
        save()
    }

    private func save() {
        tray.trim()
        if let data = try? JSONEncoder().encode(tray) { defaults.set(data, forKey: "ZenGarden") }
    }

    // MARK: Drawing

    private func redraw() {
        bed.smooth()
        for mark in tray.marks {
            if let stone = mark.ring {
                _ = bed.ring(stone)
            } else if let first = mark.path.first {
                var rake = SandBed.Rake(wide: mark.wide, from: first)
                for point in mark.path.dropFirst() { _ = bed.pull(&rake, to: point) }
            }
        }
        bed.light(SandBed.whole)
        sand = bed.picture
    }

    /// Rakes on to a point. False until the pointer has gone far enough to leave a mark.
    private func pull(to point: CGPoint) -> Bool {
        guard var run = rake, let changed = bed.pull(&run, to: point) else { return false }
        rake = run
        bed.light(changed)
        sand = bed.picture
        return true
    }
}

struct ZenGardenCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var garden = ZenGarden.shared
    @AppStorage("ZenRakeWide") private var wide = true
    private static let lip: CGFloat = 4

    var body: some View {
        HStack(spacing: 5) {
            // The sand comes first. The buttons take the width that is left.
            bed.layoutPriority(1)
            VStack(spacing: 4) {
                key(wide ? "Wide" : "Narrow", icon: "line.3.horizontal", help: wide ? "Change to the narrow rake" : "Change to the wide rake") { wide.toggle() }
                key("Stone", icon: "plus", help: garden.hasRoom ? "Add a stone" : "Drag a stone off the sand to make room") { garden.addStone() }
                    .disabled(!garden.hasRoom).opacity(garden.hasRoom ? 1 : 0.5)
                key(garden.smoothed == nil ? "Smooth" : "Undo", icon: garden.smoothed == nil ? "wind" : "arrow.uturn.backward",
                    help: garden.smoothed == nil ? "Smooth the sand" : "Bring back what you raked") { garden.smooth() }
            }
            .frame(minWidth: 48, maxWidth: 80)
        }
        .foregroundStyle(CardArtwork.color(0xf7ead0))
        .padding(.leading, 7).padding(.trailing, 6).padding(.bottom, 7)
    }

    private func key(_ title: String, icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold)).frame(height: 12)
                    .rotationEffect(.degrees(icon == "line.3.horizontal" ? 90 : 0))
                Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .shadow(color: .black.opacity(0.6), radius: 0.5, y: 0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                let wood = LinearGradient(colors: [CardArtwork.color(0x60422c).opacity(0.92), CardArtwork.color(0x3e281a).opacity(0.94)],
                                          startPoint: .top, endPoint: .bottom)
                let edge = LinearGradient(colors: [CardArtwork.color(0xffe1be).opacity(0.3), .clear], startPoint: .top, endPoint: .center)
                RoundedRectangle(cornerRadius: 5).fill(wood)
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(edge, lineWidth: 0.5) }
                    .shadow(color: .black.opacity(0.5), radius: 1, y: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.card).help(help).accessibilityLabel(help)
    }

    private var bed: some View {
        sand
            .padding(Self.lip)
            .background {
                let light = LinearGradient(colors: [CardArtwork.color(0xffdcb4).opacity(0.4), .clear, .black.opacity(0.4)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                PocketRadioCard.surface
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(light, lineWidth: 0.7) }
                    .shadow(color: .black.opacity(0.6), radius: 2, y: 1.5)
            }
    }

    private var sand: some View {
        GeometryReader { proxy in
            let fit = SceneFit(ZenTray.size, filling: proxy.size)
            Canvas { context, _ in
                fit.apply(to: &context)
                let whole = CGRect(origin: .zero, size: ZenTray.size)
                if let sand = garden.sand { context.draw(Image(decorative: sand, scale: 1), in: whole) }
                for (index, stone) in garden.tray.stones.enumerated() { draw(stone, lifted: index == garden.held, in: context) }
            }
            .pressing(active: interaction, down: { garden.press(fit.scene($0), wide: wide) },
                      moved: { garden.move(to: fit.scene($0)) }, up: { garden.release() })
        }
        .aspectRatio(ZenTray.size, contentMode: .fit)
        .overlay { TrayShadow().allowsHitTesting(false) }
        .clipShape(RoundedRectangle(cornerRadius: 1.5))
        .help("Drag to rake the sand, or drag a stone. Drag a stone off the edge to take it out.")
        .accessibilityElement().accessibilityLabel("Sand garden with \(garden.tray.stones.count) stones")
    }

    /// The pictures hold each stone's shadow too, so they reach past the stone.
    private static let reach: CGFloat = 2.4
    private static let stones: [Image?] = (0..<4).map { ScenePicture.image("Stone\($0)") }

    private func draw(_ stone: ZenTray.Stone, lifted: Bool, in context: GraphicsContext) {
        guard let picture = Self.stones[max(0, stone.look) % Self.stones.count] else {
            let plain = CGRect(x: stone.x - stone.radius, y: stone.y - stone.radius, width: 2 * stone.radius, height: 2 * stone.radius)
            return context.fill(Path(ellipseIn: plain), with: .color(CardArtwork.color(0x5d6467)))
        }
        let half = stone.radius * Self.reach * (lifted ? 1.06 : 1)
        context.draw(picture, in: CGRect(x: stone.x - half, y: stone.y - half - (lifted ? 2 : 0), width: 2 * half, height: 2 * half))
    }
}

/// The shadow that a tray's upper and left sides cast on what is in it.
private struct TrayShadow: View {
    var body: some View {
        Canvas { context, size in
            let hole = CGRect(origin: .zero, size: size)
            let frame = Path { path in
                path.addRect(hole.insetBy(dx: -30, dy: -30))
                path.addRect(hole)
            }
            var soft = context
            soft.addFilter(.shadow(color: CardArtwork.color(0x321c08).opacity(0.75), radius: 2.5, x: 2, y: 2.5))
            soft.fill(frame, with: .color(CardArtwork.color(0x1e1006)), style: FillStyle(eoFill: true))
            context.stroke(Path(hole), with: .color(CardArtwork.color(0x1e1006).opacity(0.7)), lineWidth: 1)
        }
    }
}
