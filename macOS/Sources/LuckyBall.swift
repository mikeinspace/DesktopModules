import SwiftUI

/// Original answers, cut into lines that fit the triangle.
enum LuckyAnswer {
    static let all: [[String]] = [
        ["Oh,", "absolutely"], ["Yes, and", "soon"], ["Looks", "good", "from here"], ["Count", "on it"],
        ["All signs", "nod"], ["Go for it"], ["Better than", "you think"], ["Yes, but", "pack", "a snack"],
        ["Too foggy", "to say"], ["Sleep", "on it"], ["Ask after", "coffee"], ["Shake", "harder"],
        ["Could go", "either way"], ["Who’s", "asking?"], ["Not this", "time"], ["I would", "not"],
        ["Nope"], ["Doubtful", "at best"], ["Only in", "dreams"], ["The stars", "said no"]
    ]

    /// Never the same answer twice in a row.
    static func next(after last: Int?) -> Int {
        var pick = Int.random(in: 0..<(last == nil ? all.count : all.count - 1))
        if let last, pick >= last { pick += 1 }
        return pick
    }

    static func sentence(_ index: Int) -> String {
        let text = all[index].joined(separator: " ")
        return text.hasSuffix("?") ? text : text + "."
    }
}

struct LuckyBallCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var answer: Int?
    /// While the ball is murky, no answer shows.
    @State private var murky = false
    @State private var said = "Think of a yes or no question."
    @State private var shift = CGSize.zero
    @State private var tilt = 0.0
    @State private var start: CGPoint?
    @State private var last = CGPoint.zero
    @State private var travel: CGFloat = 0
    @State private var work: Task<Void, Never>?
    private var animated: Bool { motion && !reducedMotion }

    var body: some View {
        HStack(spacing: 10) {
            ball
            VStack(alignment: .leading, spacing: 4) {
                Text(said).font(.system(size: 14, weight: .bold)).lineLimit(4).minimumScaleFactor(0.78)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                Button(action: ask) {
                    Text("Shake").font(.system(size: 12, weight: .bold)).foregroundStyle(CardArtwork.color(0x8c1d22))
                        .frame(maxWidth: .infinity).frame(height: 26)
                        .background(CardArtwork.color(0xfff3e8), in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.card)
            }
            .frame(maxWidth: 180)
        }
        .foregroundStyle(CardArtwork.color(0xfff3e8))
        .padding(.leading, 8).padding(.trailing, 10).padding(.bottom, 8)
        .onDisappear {
            work?.cancel()
            // An unfinished shake has no answer to come back to.
            guard murky else { return }
            murky = false
            shift = .zero
            tilt = 0
            said = answer.map(LuckyAnswer.sentence) ?? "Think of a yes or no question."
        }
    }

    private var ball: some View {
        LuckyBall(lines: answer.map { LuckyAnswer.all[$0] } ?? ["Ask me", "anything"], murky: murky, animated: animated)
            .rotationEffect(.degrees(tilt)).offset(shift)
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Circle())
            // Over the ball instead of on it, because the ball moves with the pointer.
            .overlay { Color.clear.contentShape(Circle()).pressing(active: interaction, down: grab, moved: drag, up: letGo) }
            .help("Click the ball, or drag it about to shake it")
            .accessibilityElement(children: .ignore).accessibilityLabel("Lucky 8 Ball").accessibilityValue(said)
            .accessibilityAddTraits(.isButton).accessibilityAction { ask() }
    }

    private func grab(_ point: CGPoint) {
        start = point
        last = point
        travel = 0
    }

    private func drag(_ point: CGPoint) {
        guard let start else { return }
        travel += hypot(point.x - last.x, point.y - last.y)
        last = point
        shift = CGSize(width: max(-8, min(8, (point.x - start.x) * 0.6)), height: max(-8, min(8, (point.y - start.y) * 0.6)))
        if travel > 40, !murky {
            work?.cancel()
            murky = true
            said = "Keep shaking…"
        }
    }

    private func letGo() {
        start = nil
        ask()
    }

    private func ask() {
        work?.cancel()
        let pick = LuckyAnswer.next(after: answer)
        murky = true
        said = "Hmm…"
        work = Task {
            if animated {
                for (step, x) in [-9.0, 8, -7, 7, -4, 0].enumerated() {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        shift = CGSize(width: x, height: x == 0 ? 0 : step.isMultiple(of: 2) ? 4 : -3)
                        tilt = x
                    }
                    try? await Task.sleep(for: .milliseconds(100))
                    if Task.isCancelled { return }
                }
                try? await Task.sleep(for: .milliseconds(350))
            } else {
                shift = .zero
                tilt = 0
                try? await Task.sleep(for: .milliseconds(60))
            }
            if Task.isCancelled { return }
            answer = pick
            murky = false
            said = LuckyAnswer.sentence(pick)
        }
    }
}

private struct LuckyBall: View {
    let lines: [String]
    let murky: Bool
    let animated: Bool

    var body: some View {
        GeometryReader { proxy in
            // Drawn on a 200-point square.
            let unit: CGFloat = min(proxy.size.width, proxy.size.height) / 200
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in shell(context, unit: unit) }
                triangle(unit)
                    .opacity(murky ? 0 : 1)
                    .scaleEffect(murky ? 0.6 : 1, anchor: UnitPoint(x: 0.5, y: 0.53))
                    .rotationEffect(.degrees(murky ? 40 : 0), anchor: UnitPoint(x: 0.5, y: 0.53))
                    .animation(animated ? .easeOut(duration: murky ? 0.15 : 0.6) : nil, value: murky)
            }
        }
        .shadow(color: .black.opacity(0.4), radius: 3, y: 4)
    }

    private func shell(_ context: GraphicsContext, unit: CGFloat) {
        var context = context
        context.scaleBy(x: unit, y: unit)
        func disc(_ y: CGFloat, _ radius: CGFloat) -> Path { Path(ellipseIn: CGRect(x: 100 - radius, y: y - radius, width: 2 * radius, height: 2 * radius)) }
        let gloss = Gradient(stops: [.init(color: CardArtwork.color(0x5d6070), location: 0), .init(color: CardArtwork.color(0x23242e), location: 0.3),
                                     .init(color: CardArtwork.color(0x050509), location: 1)])
        context.fill(disc(100, 98), with: .radialGradient(gloss, center: CGPoint(x: 72, y: 53), startRadius: 0, endRadius: 167))
        var shine = context
        shine.translateBy(x: 66, y: 30)
        shine.rotate(by: .degrees(-26))
        shine.fill(Path(ellipseIn: CGRect(x: -34, y: -13, width: 68, height: 26)), with: .color(.white.opacity(0.3)))
        context.fill(disc(108, 76), with: .color(CardArtwork.color(0x0b0b10)))
        let liquid = Gradient(colors: [CardArtwork.color(0x2a35a8), CardArtwork.color(0x0a0d3d)])
        context.fill(disc(108, 72), with: .radialGradient(liquid, center: CGPoint(x: 100, y: 94), startRadius: 0, endRadius: 89))
    }

    private func triangle(_ unit: CGFloat) -> some View {
        let shape = Path(drawing: "M100 188L-10 44H210z").applying(CGAffineTransform(scaleX: unit, y: unit))
        // The die is larger than the window, which hides its corners.
        let window = Path(ellipseIn: CGRect(x: 28 * unit, y: 36 * unit, width: 144 * unit, height: 144 * unit))
        // Long words shrink to fit, but never below the smallest text size on a card.
        let longest = CGFloat(lines.map(\.count).max() ?? 1)
        let size: CGFloat = max(11, (lines.count > 2 ? 21 : min(24, max(20, 200 / longest))) * unit)
        return ZStack(alignment: .top) {
            ZStack {
                shape.fill(CardArtwork.color(0x4a63ff))
                shape.stroke(CardArtwork.color(0x8ea0ff), lineWidth: 2 * unit)
            }
            .clipShape(window)
            VStack(spacing: 0) { ForEach(lines, id: \.self) { Text($0).fixedSize() } }
                .font(.system(size: size, weight: .bold)).foregroundStyle(.white)
                .frame(width: 200 * unit).padding(.top, [84, 61, 45][min(lines.count, 3) - 1] * unit)
        }
    }
}
