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

@MainActor
final class ZenGarden: ObservableObject {
    static let shared = ZenGarden()
    private static let fine: CGFloat = 4

    /// A rake on its way across the sand. Each tine carries on from where it was.
    private struct Rake {
        let wide: Bool
        var from: CGPoint
        var tines: [CGPoint] = []
        var side: CGVector?
    }

    @Published private(set) var tray: ZenTray
    @Published private(set) var lines: CGImage?
    @Published private(set) var held: Int?
    /// The rakings before Smooth, until something else changes the sand.
    @Published private(set) var smoothed: [ZenTray.Mark]?
    private let defaults: UserDefaults
    private let sheet: CGContext?
    private var rake: Rake?
    private var path: [CGPoint] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: "ZenGarden").flatMap { try? JSONDecoder().decode(ZenTray.self, from: $0) }
        tray = saved ?? .sample
        sheet = Bitmap.context(Int(ZenTray.size.width * Self.fine), Int(ZenTray.size.height * Self.fine))
        sheet?.scaleBy(x: Self.fine, y: Self.fine)
        sheet?.setLineCap(.round)
        redraw()
    }

    static let sand: CGImage? = {
        let width = Int(ZenTray.size.width * fine), height = Int(ZenTray.size.height * fine)
        guard let context = Bitmap.context(width, height) else { return nil }
        context.setFillColor(Bitmap.color(0xe6d6b2))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let grains = [Bitmap.color(0xc9b48a, 0.4), Bitmap.color(0xfff6dd, 0.53), Bitmap.color(0xa98f64, 0.27)]
        for index in 0..<8200 {
            context.setFillColor(grains[index % grains.count])
            context.fill(CGRect(x: .random(in: 0..<CGFloat(width)), y: .random(in: 0..<CGFloat(height)), width: 2, height: 2))
        }
        return context.makeImage()
    }()

    // MARK: Pointer

    func press(_ point: CGPoint, wide: Bool) {
        held = tray.stones.lastIndex { hypot($0.x - point.x, $0.y - point.y) < $0.radius + 4 }
        guard held == nil else { return }
        rake = Rake(wide: wide, from: point)
        path = [point]
    }

    func move(to point: CGPoint) {
        if let held {
            tray.stones[held].x = point.x
            tray.stones[held].y = point.y
        } else if rake != nil, pull(to: point) {
            path.append(CGPoint(x: (point.x * 10).rounded() / 10, y: (point.y * 10).rounded() / 10))
            lines = sheet?.makeImage()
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
        ring(stone)
        lines = sheet?.makeImage()
        save()
    }

    private func save() {
        tray.trim()
        if let data = try? JSONEncoder().encode(tray) { defaults.set(data, forKey: "ZenGarden") }
    }

    // MARK: Drawing

    private func redraw() {
        sheet?.clear(CGRect(origin: .zero, size: ZenTray.size))
        for mark in tray.marks {
            if let stone = mark.ring {
                ring(stone)
            } else if let first = mark.path.first {
                rake = Rake(wide: mark.wide, from: first)
                for point in mark.path.dropFirst() { _ = pull(to: point) }
            }
        }
        rake = nil
        lines = sheet?.makeImage()
    }

    /// Each groove has a lit edge and a shaded one.
    private static let strokes: [(color: CGColor, shift: CGFloat, width: CGFloat)] = [
        (Bitmap.color(0xfffaeb), 0.75, 0.9), (Bitmap.color(0xa98d5f), 0, 1.05)
    ]

    /// Rakes on to a point. False until the pointer has gone far enough to leave a mark.
    private func pull(to point: CGPoint) -> Bool {
        guard var run = rake else { return false }
        let dx = point.x - run.from.x, dy = point.y - run.from.y
        let far = hypot(dx, dy)
        guard far >= 1.5 else { return false }
        var side = CGVector(dx: -dy / far, dy: dx / far)
        if let last = run.side {
            // The rake turns with a little drag.
            side = CGVector(dx: last.dx * 0.55 + side.dx * 0.45, dy: last.dy * 0.55 + side.dy * 0.45)
            let length = hypot(side.dx, side.dy)
            side = length > 0.001 ? CGVector(dx: side.dx / length, dy: side.dy / length) : last
        }
        let count = run.wide ? 5 : 3
        let gap: CGFloat = 3.4
        let half = CGFloat(count - 1) / 2 * gap
        let now: [CGPoint] = (0..<count).map { tine in
            let across = CGFloat(tine) * gap - half
            return CGPoint(x: point.x + side.dx * across, y: point.y + side.dy * across)
        }
        let old: [CGPoint] = run.tines.isEmpty ? now.map { CGPoint(x: $0.x - dx, y: $0.y - dy) } : run.tines
        let spread = 1 + 1.7 / half
        func outer(_ tine: CGPoint, _ center: CGPoint) -> CGPoint {
            CGPoint(x: center.x + (tine.x - center.x) * spread, y: center.y + (tine.y - center.y) * spread)
        }
        if let sheet {
            // Clear the sand under the rake first.
            sheet.setBlendMode(.clear)
            sheet.beginPath()
            sheet.addLines(between: [outer(old[0], run.from), outer(now[0], point), outer(now[count - 1], point), outer(old[count - 1], run.from)])
            sheet.closePath()
            sheet.fillPath()
            sheet.setBlendMode(.normal)
            for tine in 0..<count {
                for stroke in Self.strokes {
                    sheet.setStrokeColor(stroke.color)
                    sheet.setLineWidth(stroke.width)
                    sheet.beginPath()
                    sheet.move(to: CGPoint(x: old[tine].x + stroke.shift, y: old[tine].y + stroke.shift))
                    sheet.addLine(to: CGPoint(x: now[tine].x + stroke.shift, y: now[tine].y + stroke.shift))
                    sheet.strokePath()
                }
            }
        }
        run.from = point
        run.tines = now
        run.side = side
        rake = run
        return true
    }

    private func ring(_ stone: ZenTray.Stone) {
        guard let sheet else { return }
        func oval(_ across: CGFloat, _ down: CGFloat, shift: CGFloat = 0) -> CGRect {
            CGRect(x: stone.x - across + shift, y: stone.y - down + shift, width: 2 * across, height: 2 * down)
        }
        let reach = stone.radius + 14
        sheet.setBlendMode(.clear)
        sheet.fillEllipse(in: oval(reach, reach))
        sheet.setBlendMode(.normal)
        for turn in 0..<4 {
            let radius = stone.radius + 2.5 + CGFloat(turn) * 3.4
            for stroke in Self.strokes {
                sheet.setStrokeColor(stroke.color)
                sheet.setLineWidth(stroke.width)
                sheet.strokeEllipse(in: oval(radius, radius * 0.92, shift: stroke.shift))
            }
        }
    }
}

struct ZenGardenCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var garden = ZenGarden.shared
    @AppStorage("ZenRakeWide") private var wide = true

    var body: some View {
        HStack(spacing: 6) {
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
        .foregroundStyle(CardArtwork.color(0xf5e8cf))
        .padding(.leading, 8).padding(.trailing, 7).padding(.bottom, 8)
    }

    private func key(_ title: String, icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold)).frame(height: 12)
                    .rotationEffect(.degrees(icon == "line.3.horizontal" ? 90 : 0))
                Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CardArtwork.color(0x6a4e3a), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.card).help(help).accessibilityLabel(help)
    }

    private var bed: some View {
        GeometryReader { proxy in
            let fit = SceneFit(ZenTray.size, filling: proxy.size)
            Canvas { context, _ in
                fit.apply(to: &context)
                let whole = CGRect(origin: .zero, size: ZenTray.size)
                if let sand = ZenGarden.sand { context.draw(Image(decorative: sand, scale: 1), in: whole) }
                if let lines = garden.lines { context.draw(Image(decorative: lines, scale: 1), in: whole) }
                for (index, stone) in garden.tray.stones.enumerated() { draw(stone, lifted: index == garden.held, in: context) }
            }
            .pressing(active: interaction, down: { garden.press(fit.scene($0), wide: wide) },
                      moved: { garden.move(to: fit.scene($0)) }, up: { garden.release() })
        }
        .aspectRatio(ZenTray.size, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(CardArtwork.color(0x1c120c), lineWidth: 1.2) }
        .help("Drag to rake the sand, or drag a stone. Drag a stone off the edge to take it out.")
        .accessibilityElement().accessibilityLabel("Sand garden with \(garden.tray.stones.count) stones")
    }

    private static let looks: [(UInt32, UInt32)] = [(0x6f716c, 0xa9aba4), (0x4d5356, 0x878e90), (0x7b6a5c, 0xb5a493)]
    /// A pebble of radius 1.
    private static let pebble = Path { path in
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        path.move(to: at(-1, 0.1))
        path.addCurve(to: at(0.2, -0.8), control1: at(-1, -0.75), control2: at(-0.3, -0.85))
        path.addCurve(to: at(0.9, 0.35), control1: at(0.9, -0.7), control2: at(1.05, 0))
        path.addCurve(to: at(-1, 0.1), control1: at(0.6, 0.85), control2: at(-0.9, 0.9))
        path.closeSubpath()
    }

    private func draw(_ stone: ZenTray.Stone, lifted: Bool, in context: GraphicsContext) {
        let lift: CGFloat = lifted ? 3 : 0
        let r = stone.radius
        let look = Self.looks[max(0, stone.look) % Self.looks.count]
        func placed(_ dx: CGFloat, _ dy: CGFloat) -> Path {
            Self.pebble.applying(CGAffineTransform(translationX: stone.x + dx, y: stone.y + dy).scaledBy(x: r, y: r))
        }
        context.fill(placed(2 + lift, 3 + lift), with: .color(CardArtwork.color(0x5b431f).opacity(0.4)))
        let body = placed(0, -lift)
        let shade = Gradient(colors: [CardArtwork.color(look.1), CardArtwork.color(look.0)])
        context.fill(body, with: .radialGradient(shade, center: CGPoint(x: stone.x - r * 0.3, y: stone.y - r * 0.4 - lift),
                                                 startRadius: r * 0.1, endRadius: r * 1.25))
        var vein = context
        vein.clip(to: body)
        let line = Path { path in
            path.move(to: CGPoint(x: stone.x - r, y: stone.y - r * 0.1 - lift))
            path.addQuadCurve(to: CGPoint(x: stone.x + r, y: stone.y + r * 0.1 - lift), control: CGPoint(x: stone.x, y: stone.y - r * 0.5 - lift))
        }
        vein.stroke(line, with: .color(.white.opacity(0.2)), lineWidth: r * 0.09)
    }
}
