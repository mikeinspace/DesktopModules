import SwiftUI

/// One fortune a day, the same on every Mac and in the web app. All of them are original.
struct Fortune: Equatable {
    static let all = [
        "A small errand will turn into the best part of your week.",
        "Someone is about to laugh at your joke. Tell it again.",
        "The thing you lost is under the thing you moved.",
        "Say yes to the second invitation.",
        "Your next good idea arrives in the shower. Bring a towel.",
        "A quiet morning is worth more than a busy one.",
        "You will soon finish something you started in spring.",
        "Good news travels slowly, but it has your address.",
        "Call the friend you just thought of.",
        "Patience is a skill. So is leaving early.",
        "A closed door may only be sticking. Push.",
        "You are closer to done than you are to started.",
        "The long way home has a surprise on it.",
        "Today’s mess is tomorrow’s funny story.",
        "Your plants think highly of you.",
        "Trade one hour of worry for one hour of walking.",
        "What you make this week will outlast it.",
        "A stranger’s dog will improve your afternoon.",
        "Rest is part of the work.",
        "The answer is shorter than you expect.",
        "Luck likes people who show up twice.",
        "You will be asked for advice. Keep it brief.",
        "An old song will come back at the right moment.",
        "Something you gave away is still being enjoyed."
    ]
    let text: String
    let lucky: [Int]

    /// `day` is a local date, such as 2026-12-26.
    init(day: String) {
        let seed: UInt32 = day.unicodeScalars.reduce(7) { $0 &* 31 &+ $1.value }
        text = Self.all[Int(seed) % Self.all.count]
        var numbers = Set<Int>()
        var mix = seed
        var turn: UInt32 = 1
        while numbers.count < 5 {
            mix = (mix ^ mix >> 15) &* 0x2c1b_3c6d &+ turn &* 7919
            numbers.insert(Int((mix >> 8) % 49) + 1)
            turn += 1
        }
        lucky = numbers.sorted()
    }
}

struct FortuneCookieCard: View {
    let now: Date
    @AppStorage("FortuneCookieDay") private var opened = ""
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.cardExtraHeight) private var extra
    private let gold = CardArtwork.color(0xffe7b0)

    var body: some View {
        let today = CalendarDay.key(now)
        let open: Bool = opened == today
        let fortune = Fortune(day: today)
        ZStack(alignment: .top) {
            Button {
                guard !open else { return }
                GameSound.play(GameSound.Tune(notes: [320, 210, 150], voice: .pluck, gap: 0.025, length: 0.07))
                withAnimation(motion && !reducedMotion ? .spring(duration: 0.55, bounce: 0.2) : nil) { opened = today }
            } label: {
                let height: CGFloat = 84 + extra
                CookiePicture(open: open).frame(width: height * 136 / 84, height: height).contentShape(Rectangle())
            }
            .buttonStyle(.card).allowsHitTesting(!open)
            .scaleEffect(open ? 0.55 : 1).offset(y: open ? 36 : -2)
            .help(open ? "" : "Crack open today’s cookie")
            .accessibilityLabel(open ? "Opened cookie" : "Crack open today’s cookie")
            if open { slip(fortune).transition(.scale(scale: 0.2).combined(with: .opacity)) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottom) {
            Text(open ? "A new cookie\ntomorrow" : "Click to crack today’s cookie").font(.system(size: 11, weight: .semibold))
                .multilineTextAlignment(.center).allowsHitTesting(false)
        }
        .foregroundStyle(gold)
        .padding(.horizontal, 10).padding(.bottom, 6)
    }

    private func slip(_ fortune: Fortune) -> some View {
        VStack(spacing: 2) {
            Text(fortune.text).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.9)
            Text("Lucky numbers " + fortune.lucky.map(String.init).joined(separator: " ")).font(.system(size: 11, weight: .semibold, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.85)
        }
        .foregroundStyle(CardArtwork.color(0x7c1420))
        .padding(.horizontal, 7).padding(.vertical, 5)
        .frame(maxWidth: 230, minHeight: 44)
        .background { Rectangle().fill(CardArtwork.color(0xfffdf4)).shadow(color: .black.opacity(0.4), radius: 2, y: 2) }
        .rotationEffect(.degrees(-1))
        .padding(.top, 2 + extra / 4)
        .accessibilityElement(children: .combine)
    }
}

/// Drawn on a 200 by 124 point plate.
private struct CookiePicture: View {
    let open: Bool

    var body: some View {
        ZStack {
            CookieHalf(left: true).offset(x: open ? -76 : 0, y: open ? 4 : 0).rotationEffect(.degrees(open ? -14 : 0))
            CookieHalf(left: false).offset(x: open ? 76 : 0, y: open ? 4 : 0).rotationEffect(.degrees(open ? 14 : 0))
        }
        .shadow(color: .black.opacity(0.32), radius: 2.5, y: 4)
    }
}

private struct CookieHalf: View {
    let left: Bool
    private static let shell = Path(drawing: "M101 12C52 0 6 36 12 86c2 18 20 24 34 12C62 84 78 62 101 64z")
    private static let inside = Path(drawing: "M12 86c2 18 20 24 34 12C62 84 78 62 101 64V46C74 38 34 44 12 86z")
    private static let rim = Path(drawing: "M12 86C34 44 74 38 101 46")
    private static let shine = Path(drawing: "M27 52C38 30 60 20 84 22")
    private static let specks: [(CGFloat, CGFloat, CGFloat)] = [(62, 34, 2), (46, 46, 1.6), (82, 34, 1.7), (36, 82, 1.8), (72, 58, 1.6)]
    /// Where the cookie breaks.
    private static let crack = [(100, -14), (105, 12), (95, 24), (106, 38), (96, 50), (104, 60), (100, 138)].map { CGPoint(x: $0.0, y: $0.1) }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 200, y: size.height / 124)
            let side: CGFloat = left ? -20 : 220
            context.clip(to: Path { path in
                path.move(to: CGPoint(x: side, y: -14))
                path.addLines([CGPoint(x: side, y: -14)] + Self.crack + [CGPoint(x: side, y: 138)])
                path.closeSubpath()
            })
            draw(in: context)
            var mirrored = context
            mirrored.translateBy(x: 200, y: 0)
            mirrored.scaleBy(x: -1, y: 1)
            draw(in: mirrored)
        }
    }

    private func draw(in context: GraphicsContext) {
        let baked = Gradient(stops: [.init(color: CardArtwork.color(0xffd58a), location: 0), .init(color: CardArtwork.color(0xeda94a), location: 0.6),
                                     .init(color: CardArtwork.color(0xc97c2a), location: 1)])
        context.fill(Self.shell, with: .linearGradient(baked, startPoint: CGPoint(x: 0, y: 8), endPoint: CGPoint(x: 0, y: 104)))
        context.fill(Self.inside, with: .color(CardArtwork.color(0xb86a22)))
        context.stroke(Self.rim, with: .color(CardArtwork.color(0xffe2a6)), lineWidth: 3)
        context.stroke(Self.shine, with: .color(CardArtwork.color(0xfff3cf).opacity(0.55)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        for (x, y, radius) in Self.specks {
            context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)),
                         with: .color(CardArtwork.color(0x8f4b12).opacity(0.45)))
        }
    }
}
