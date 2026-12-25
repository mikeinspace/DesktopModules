import SwiftUI

/// Distances are in course units. The green is 412 by 172 with a 10-unit wooden rim.
struct GolfHole {
    let ball: CGPoint
    let cup: CGPoint
    let sand: CGPoint?
    let walls: [CGRect]
    let par: Int

    private init(_ ball: (Double, Double), _ cup: (Double, Double), sand: (Double, Double)? = nil,
                 walls: [(Double, Double, Double, Double)] = [], par: Int) {
        self.ball = CGPoint(x: ball.0, y: ball.1)
        self.cup = CGPoint(x: cup.0, y: cup.1)
        self.sand = sand.map { CGPoint(x: $0.0, y: $0.1) }
        self.walls = walls.map { CGRect(x: $0.0, y: $0.1, width: $0.2, height: $0.3) }
        self.par = par
    }

    static let course: [GolfHole] = [
        GolfHole((60, 86), (340, 86), par: 2),
        GolfHole((52, 126), (352, 46), sand: (206, 136), walls: [(196, 10, 18, 80), (286, 92, 18, 70)], par: 2),
        GolfHole((48, 86), (362, 86), sand: (206, 36), walls: [(130, 50, 18, 72), (264, 50, 18, 72)], par: 3),
        GolfHole((52, 42), (60, 132), sand: (352, 86), walls: [(10, 78, 262, 18)], par: 3),
        GolfHole((52, 86), (356, 86), sand: (290, 86), walls: [(176, 10, 18, 56), (176, 106, 18, 56)], par: 2),
        GolfHole((46, 136), (366, 36), sand: (150, 40),
                 walls: [(110, 62, 18, 100), (200, 10, 18, 100), (290, 62, 18, 100)], par: 3),
        GolfHole((52, 86), (320, 86), sand: (130, 130), walls: [(270, 44, 18, 84), (270, 44, 80, 18)], par: 2),
        GolfHole((52, 46), (356, 126), sand: (206, 86), walls: [(120, 10, 18, 60), (274, 102, 18, 60)], par: 2),
        GolfHole((60, 132), (206, 58), sand: (330, 130),
                 walls: [(150, 20, 18, 80), (244, 20, 18, 80), (150, 100, 40, 18)], par: 3)
    ]
}

/// One ball on one hole. Fixed steps make every putt repeatable.
struct GolfGreen {
    enum Roll { case rolling, resting, holed }
    static let size = CGSize(width: 412, height: 172)
    static let rim = 10.0
    static let radius = 7.0
    static let sandSize = CGSize(width: 36, height: 20)
    static let longestPull = 110.0

    let hole: GolfHole
    private(set) var ball: CGPoint
    private var speed = CGVector.zero

    init(_ hole: GolfHole) {
        self.hole = hole
        ball = hole.ball
    }

    /// The ball leaves in the opposite direction to the pull.
    static func limited(_ pull: CGVector) -> CGVector {
        let length = (pull.dx * pull.dx + pull.dy * pull.dy).squareRoot()
        guard length > longestPull else { return pull }
        return CGVector(dx: pull.dx * longestPull / length, dy: pull.dy * longestPull / length)
    }

    mutating func putt(_ pull: CGVector) {
        let pull = Self.limited(pull)
        speed = CGVector(dx: -pull.dx * 0.105, dy: -pull.dy * 0.105)
    }

    private func blocked(_ x: Double, _ y: Double) -> Bool {
        let edge = Self.rim + Self.radius
        if x < edge || x > Self.size.width - edge || y < edge || y > Self.size.height - edge { return true }
        return hole.walls.contains { wall in
            x > wall.minX - Self.radius && x < wall.maxX + Self.radius
                && y > wall.minY - Self.radius && y < wall.maxY + Self.radius
        }
    }

    /// A sixtieth of a second, in quarters so a fast ball can't pass through a wall or over the cup.
    mutating func step() -> Roll {
        let pace = (speed.dx * speed.dx + speed.dy * speed.dy).squareRoot()
        for _ in 0..<4 {
            let x = ball.x + speed.dx / 4
            if blocked(x, ball.y) { speed.dx *= -0.85 } else { ball.x = x }
            let y = ball.y + speed.dy / 4
            if blocked(ball.x, y) { speed.dy *= -0.85 } else { ball.y = y }
            let dx = ball.x - hole.cup.x
            let dy = ball.y - hole.cup.y
            if dx * dx + dy * dy < 121, pace < 8.5 {
                ball = hole.cup
                speed = .zero
                return .holed
            }
        }
        var drag = 0.985
        if let sand = hole.sand {
            let dx = (ball.x - sand.x) / Self.sandSize.width
            let dy = (ball.y - sand.y) / Self.sandSize.height
            if dx * dx + dy * dy < 1 { drag = 0.92 }
        }
        speed.dx *= drag
        speed.dy *= drag
        guard (speed.dx * speed.dx + speed.dy * speed.dy).squareRoot() >= 0.16 else {
            speed = .zero
            return .resting
        }
        return .rolling
    }
}

@MainActor
final class GolfSession: ObservableObject {
    @Published private(set) var green = GolfGreen(GolfHole.course[0])
    @Published private(set) var index = 0
    @Published private(set) var putts = 0
    /// Putts on each finished hole.
    @Published private(set) var card: [Int] = []
    @Published private(set) var rolling = false
    /// The fewest putts over a whole round, or zero before one is finished.
    @Published private(set) var best: Int
    var animated = true
    private var work: Task<Void, Never>?
    private let defaults: UserDefaults
    private let key = "PocketGolfBest"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        best = defaults.integer(forKey: key)
    }

    var hole: GolfHole { green.hole }
    var holed: Bool { card.count > index }
    var over: Bool { card.count == GolfHole.course.count }
    var total: Int { card.reduce(0, +) }

    func putt(_ pull: CGVector) {
        guard !rolling, !holed else { return }
        green.putt(pull)
        putts += 1
        rolling = true
        guard animated else {
            while rolling { advance(1) }
            return
        }
        work = Task { [weak self] in
            var last = ContinuousClock.now
            var owed = 0.0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(15))
                guard let self, rolling, !Task.isCancelled else { return }
                let now = ContinuousClock.now
                owed = min(6, owed + (now - last) / .seconds(1) * 60)
                last = now
                advance(Int(owed))
                owed -= owed.rounded(.down)
            }
        }
    }

    private func advance(_ steps: Int) {
        var next = green
        for _ in 0..<steps {
            let roll = next.step()
            guard roll != .rolling else { continue }
            green = next
            rolling = false
            if roll == .holed { finishHole() }
            return
        }
        if steps > 0 { green = next }
    }

    private func finishHole() {
        card.append(putts)
        guard over else { return }
        // The Island and each desktop module play separate rounds with one saved best.
        let saved = defaults.integer(forKey: key)
        best = saved > 0 ? min(saved, total) : total
        defaults.set(best, forKey: key)
    }

    func next() {
        guard holed, !over else { return }
        tee(index + 1)
    }

    func restart() {
        card = []
        best = defaults.integer(forKey: key)
        tee(0)
    }

    private func tee(_ index: Int) {
        work?.cancel()
        rolling = false
        putts = 0
        self.index = index
        green = GolfGreen(GolfHole.course[index])
    }

    static func score(_ putts: Int, par: Int) -> String {
        if putts == 1 { return "Hole in one!" }
        switch putts - par {
        case ..<0: return "In for \(putts), birdie"
        case 0: return "In for \(putts), par"
        default: return "In for \(putts), par \(par)"
        }
    }
}

struct PocketGolfCard: View {
    @ObservedObject var session: GolfSession
    var interaction: (Bool) -> Void = { _ in }
    @State private var pull: CGVector?
    @State private var dragging = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private let chalk = CardArtwork.color(0xf1ffe9)

    var body: some View {
        GeometryReader { proxy in
            let course: CGFloat = min(proxy.size.width, (proxy.size.height - 17) * GolfGreen.size.width / GolfGreen.size.height)
            HStack(spacing: 12) {
                VStack(spacing: 3) {
                    green(scale: course / GolfGreen.size.width)
                    status.frame(width: course, height: 14)
                }
                if proxy.size.width - course > 150 { scorecard }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .padding(.horizontal, 9).padding(.bottom, 8)
        .onChange(of: motion && !reducedMotion, initial: true) { session.animated = motion && !reducedMotion }
    }

    private var status: some View {
        HStack(spacing: 5) {
            Text("Hole \(session.index + 1) of \(GolfHole.course.count)").fontWeight(.bold)
            // The finished score names the par itself.
            if !session.holed { Text("Par \(session.hole.par)").opacity(0.85) }
            Spacer(minLength: 0)
            Text(session.holed ? GolfSession.score(session.putts, par: session.hole.par)
                 : session.putts == 1 ? "1 putt" : "\(session.putts) putts")
            Button { session.restart() } label: {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 9, weight: .bold))
                    .frame(width: 16, height: 14).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Start the round again").accessibilityLabel("New round")
        }
        .font(.system(size: 11, weight: .medium)).foregroundStyle(chalk)
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
    }

    private func green(scale: CGFloat) -> some View {
        GolfCourse(green: session.green, holed: session.holed, pull: pull)
            .frame(width: GolfGreen.size.width * scale, height: GolfGreen.size.height * scale)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                if !dragging {
                    dragging = true
                    interaction(true)
                }
                guard !session.rolling, !session.holed else { return }
                pull = GolfGreen.limited(CGVector(dx: event.translation.width / scale, dy: event.translation.height / scale))
            }.onEnded { _ in
                // A click or a tiny pull isn't a putt.
                if let pull, hypot(pull.dx, pull.dy) > 8 { session.putt(pull) }
                pull = nil
                dragging = false
                interaction(false)
            })
            .dragArea()
            .overlay { if session.holed { finished } }
            .help("Drag back from the ball and let go to putt. A longer pull hits harder.")
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Putting green, hole \(session.index + 1)")
    }

    private var finished: some View {
        VStack(spacing: 4) {
            if session.over {
                Text("\(session.total) putts  ·  Best \(session.best)").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(CardArtwork.color(0x17351b), in: RoundedRectangle(cornerRadius: 6))
            }
            Button { session.over ? session.restart() : session.next() } label: {
                Text(session.over ? "New round" : "Next hole").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(CardArtwork.color(0x1c5a34)).frame(width: 76, height: 22)
                    .background {
                        RoundedRectangle(cornerRadius: 6).fill(.white).shadow(color: .black.opacity(0.35), radius: 3, y: 2)
                    }
            }
            .buttonStyle(.card)
        }
    }

    /// A double-width card has room for every hole.
    private var scorecard: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 6) {
            scoreRow("Hole", total: "Total") { "\($0 + 1)" }.opacity(0.8)
            scoreRow("Par", total: "\(GolfHole.course.reduce(0) { $0 + $1.par })") { "\(GolfHole.course[$0].par)" }.opacity(0.8)
            scoreRow("You", total: session.card.isEmpty ? "–" : "\(session.total)") {
                session.card.indices.contains($0) ? "\(session.card[$0])" : "–"
            }.fontWeight(.bold)
            if session.best > 0 {
                Text("Best round \(session.best)").frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.system(size: 11)).monospacedDigit().foregroundStyle(chalk)
        .padding(8).background(.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 7))
    }

    private func scoreRow(_ name: String, total: String, _ value: @escaping (Int) -> String) -> some View {
        GridRow {
            Text(name).frame(width: 26, alignment: .leading)
            ForEach(GolfHole.course.indices, id: \.self) { Text(value($0)).frame(maxWidth: .infinity) }
            Text(total).frame(width: 28, alignment: .trailing)
        }
    }
}

private struct GolfCourse: View {
    let green: GolfGreen
    let holed: Bool
    let pull: CGVector?

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / GolfGreen.size.width, y: size.height / GolfGreen.size.height)
            let hole = green.hole
            let whole = CGRect(origin: .zero, size: GolfGreen.size)
            func disc(_ center: CGPoint, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
            }
            context.fill(Path(roundedRect: whole, cornerRadius: 16), with: .color(CardArtwork.color(0x7a4a22)))
            context.stroke(Path(roundedRect: whole.insetBy(dx: 3, dy: 3), cornerRadius: 14),
                           with: .color(CardArtwork.color(0xb47a42)), lineWidth: 2)

            let grass = whole.insetBy(dx: GolfGreen.rim, dy: GolfGreen.rim)
            var lawn = context
            lawn.clip(to: Path(roundedRect: grass, cornerRadius: 8))
            lawn.fill(Path(grass), with: .color(CardArtwork.color(0x5fb551)))
            for stripe in stride(from: 1, to: 8, by: 2) {
                lawn.fill(Path(CGRect(x: grass.minX + CGFloat(stripe) * 49, y: grass.minY, width: 49, height: grass.height)),
                          with: .color(CardArtwork.color(0x6cc25c)))
            }
            if let sand = hole.sand {
                let extent = GolfGreen.sandSize
                let bunker = Path(ellipseIn: CGRect(x: sand.x - extent.width, y: sand.y - extent.height,
                                                    width: 2 * extent.width, height: 2 * extent.height))
                lawn.fill(bunker, with: .color(CardArtwork.color(0xecd79a)))
                lawn.stroke(bunker, with: .color(CardArtwork.color(0xd3b970)), lineWidth: 3)
            }
            for wall in hole.walls {
                lawn.fill(Path(roundedRect: wall.offsetBy(dx: 0, dy: 4), cornerRadius: 4), with: .color(CardArtwork.color(0x2c7431)))
                lawn.fill(Path(roundedRect: wall, cornerRadius: 4), with: .color(CardArtwork.color(0xa4642f)))
                lawn.stroke(Path(roundedRect: wall.insetBy(dx: 1, dy: 1), cornerRadius: 3),
                            with: .color(CardArtwork.color(0x6b3c17)), lineWidth: 2)
            }

            let cup = hole.cup
            context.fill(disc(cup, 11), with: .color(CardArtwork.color(0x17351b)))
            if let pull, hypot(pull.dx, pull.dy) > 8 {
                let line = Path { path in
                    path.move(to: CGPoint(x: green.ball.x - pull.dx * 0.25, y: green.ball.y - pull.dy * 0.25))
                    path.addLine(to: CGPoint(x: green.ball.x - pull.dx * 1.3, y: green.ball.y - pull.dy * 1.3))
                }
                lawn.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [0.5, 9]))
            }
            let radius: CGFloat = holed ? 5 : GolfGreen.radius
            if !holed {
                context.fill(disc(CGPoint(x: green.ball.x + 2, y: green.ball.y + 3), radius), with: .color(.black.opacity(0.28)))
            }
            context.fill(disc(green.ball, radius), with: .color(.white))
            context.stroke(Path { $0.move(to: cup); $0.addLine(to: CGPoint(x: cup.x, y: cup.y - 32)) },
                           with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let flag = Path { path in
                path.addLines([CGPoint(x: cup.x, y: cup.y - 34), CGPoint(x: cup.x + 22, y: cup.y - 27), CGPoint(x: cup.x, y: cup.y - 19)])
                path.closeSubpath()
            }
            context.fill(flag, with: .color(CardArtwork.color(0xff4b3a)))
        }
        .accessibilityHidden(true)
    }
}
