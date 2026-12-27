import SwiftUI

/// A sheet of bubbles. When the last one goes, a fresh sheet slides in. `web/js/cards/bubbles.js` works the same way.
struct BubbleSheet {
    /// Five rows, nine and eight bubbles in turn. The places match the sheet's pictures, and saved sheets count on the order.
    static let places: [CGPoint] = (0..<5).flatMap { row -> [CGPoint] in
        let shift: Double = row % 2 == 0 ? 0 : 22.5
        return (0..<(9 - row % 2)).map { CGPoint(x: 44 + 45 * Double($0) + shift, y: 84 + 40 * Double(row)) }
    }
    static let burst = 0.16
    private static let reach = 21.0

    /// How long ago each bubble went, or nothing for a whole one.
    private(set) var ages: [Double?]
    /// How far a fresh sheet has slid in, from 0 to 1.
    private(set) var slide = 1.0
    private(set) var wait = 0.0

    init(popped: [Int] = []) {
        ages = Self.places.indices.map { popped.contains($0) ? 9 : nil }
        if left == 0 { renew() }
    }

    var left: Int { ages.reduce(0) { $0 + ($1 == nil ? 1 : 0) } }
    var popped: [Int] { ages.indices.filter { ages[$0] != nil } }
    var ready: Bool { slide == 1 && wait <= 0 }

    private mutating func renew() { ages = Array(repeating: nil, count: Self.places.count) }

    /// Presses along a line. Returns how many bubbles went.
    mutating func press(from start: CGPoint, to end: CGPoint) -> Int {
        guard ready else { return 0 }
        let before = left
        let dx = Double(end.x - start.x), dy = Double(end.y - start.y)
        let steps = max(1, min(200, Int((hypot(dx, dy) / 10).rounded(.up))))
        for step in 1...steps {
            let part = Double(step) / Double(steps)
            let x = Double(start.x) + dx * part, y = Double(start.y) + dy * part
            for (index, place) in Self.places.enumerated() where ages[index] == nil {
                if hypot(Double(place.x) - x, Double(place.y) - y) < Self.reach { ages[index] = 0 }
            }
        }
        if before > 0, left == 0 { wait = 0.55 }
        return before - left
    }

    /// False once nothing moves.
    mutating func step(_ time: Double) -> Bool {
        var moving = false
        for index in ages.indices {
            guard let age = ages[index], age <= Self.burst else { continue }
            ages[index] = age + time
            moving = true
        }
        if wait > 0 {
            wait -= time
            if wait <= 0 { slide = 0 }
            return true
        }
        if slide < 1 {
            slide = min(1, slide + time / 0.6)
            if slide == 1 { renew() }
            return true
        }
        return moving
    }

    /// A finished sheet makes way at once.
    mutating func rest() {
        if !ready { renew() }
        wait = 0
        slide = 1
    }
}

/// One sheet for the whole app. It stays as it was left.
@MainActor
final class BubbleWrap: FidgetToy {
    static let shared = BubbleWrap()
    @Published private(set) var left: Int
    private(set) var sheet: BubbleSheet
    private var finger: CGPoint?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = BubbleSheet(popped: defaults.array(forKey: "BubbleWrapPopped") as? [Int] ?? [])
        sheet = saved
        left = saved.left
    }

    func press(_ point: CGPoint) {
        let gone = sheet.press(from: finger ?? point, to: point)
        finger = point
        guard gone > 0 else { return }
        for _ in 0..<min(3, gone) { FidgetSound.pop.play() }
        left = sheet.left
        defaults.set(left == 0 ? [] : sheet.popped, forKey: "BubbleWrapPopped")
        wake()
    }

    func lift() { finger = nil }

    /// For the keyboard and VoiceOver.
    func popNext() {
        guard let index = sheet.ages.firstIndex(where: { $0 == nil }) else { return }
        press(BubbleSheet.places[index])
        lift()
    }

    override func advance(_ time: Double) -> Bool {
        let waited = sheet.wait > 0
        let moves = sheet.step(time)
        if waited, sheet.wait <= 0 { FidgetSound.sheet.play() }
        if sheet.left != left {
            // Not during the drawing that found out.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                left = sheet.left
            }
        }
        return moves
    }

    override func settle() {
        sheet.rest()
        left = sheet.left
    }
}

struct BubbleCount: View {
    @ObservedObject private var wrap = BubbleWrap.shared

    var body: some View {
        Text(wrap.left == 0 ? "All popped" : "\(wrap.left) left").font(.system(size: 11, weight: .semibold)).monospacedDigit()
            .shadow(color: .black.opacity(0.5), radius: 1, y: 0.5)
    }
}

struct BubbleWrapCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var wrap = BubbleWrap.shared
    private static let paper = ScenePicture.image("BubblesPaper")
    private static let full = ScenePicture.image("BubblesFull")
    private static let flat = ScenePicture.image("BubblesPopped")
    private static let edge = CGRect(x: 14, y: 58, width: 420, height: 212)

    var body: some View {
        FidgetScene(wrap, backdrop: Self.paper, press: { _ in
            FidgetPress(active: interaction, down: { wrap.press($0) }, moved: { wrap.press($0) }, up: { wrap.lift() })
        }, draw: draw)
        .keyStop { wrap.popNext() }
        .help("Click a bubble to pop it, or drag to pop a row")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bubble wrap").accessibilityValue("\(wrap.left) bubbles left")
        .accessibilityAction(named: "Pop a bubble") { wrap.popNext() }
    }

    private func draw(_ context: GraphicsContext) {
        let slide = wrap.sheet.slide
        guard slide < 1 else { return drawSheet(context, fresh: false) }
        let along: CGFloat = slide * slide * (3 - 2 * slide) * 470
        var scene = context
        scene.translateBy(x: -along, y: 0)
        drawSheet(scene, fresh: false)
        scene.translateBy(x: 470, y: 0)
        drawSheet(scene, fresh: true)
    }

    private func drawSheet(_ context: GraphicsContext, fresh: Bool) {
        let whole = CGRect(origin: .zero, size: FidgetToy.size)
        var sheet = context
        sheet.clip(to: Path(Self.edge))
        if let full = Self.full { sheet.draw(full, in: whole) }
        guard !fresh else { return }
        var holes = Path()
        for index in wrap.sheet.popped { holes.addEllipse(in: circle(index, 21.6)) }
        if !holes.isEmpty, let flat = Self.flat {
            var popped = context
            popped.clip(to: holes)
            popped.draw(flat, in: whole)
        }
        for index in wrap.sheet.popped {
            guard let age = wrap.sheet.ages[index], age < BubbleSheet.burst else { continue }
            let gone: CGFloat = age / BubbleSheet.burst
            context.stroke(Path(ellipseIn: circle(index, 17 + gone * 10)), with: .color(.white.opacity(0.75 * (1 - gone))), lineWidth: 3 * (1 - gone) + 0.5)
        }
    }

    private func circle(_ index: Int, _ radius: CGFloat) -> CGRect {
        let place = BubbleSheet.places[index]
        return CGRect(x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius)
    }
}
