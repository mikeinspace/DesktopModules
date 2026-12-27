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
    static let cloth = ScenePicture.image("RedCloth")
    private static let whole = ScenePicture.image("CookieWhole")
    private static let left = ScenePicture.image("CookieLeft"), right = ScenePicture.image("CookieRight")
    private static let size = CGSize(width: 224, height: 140)

    var body: some View {
        let today = CalendarDay.key(now)
        let open: Bool = opened == today
        // Laid out on the whole card. The pictures include their shadows.
        ZStack(alignment: .topLeading) {
            picture(Self.whole, x: 38.8, y: 34.9, width: 144.6, height: 98.4, shown: !open)
            half(Self.left, x: -18.4, y: 79, width: 118, height: 59.7, open: open, side: 1)
            half(Self.right, x: 133.3, y: 81, width: 116.1, height: 61.1, open: open, side: -1)
            slip(Fortune(day: today), open: open)
            Button { crack(today) } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.card).frame(width: Self.size.width, height: 104).offset(y: 34)
                .disabled(open).allowsHitTesting(!open)
                .help(open ? "" : "Crack open today’s cookie")
                .accessibilityLabel(open ? "Opened cookie" : "Crack open today’s cookie")
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .overlay(alignment: .bottom) {
            Text(open ? "A new cookie\ntomorrow" : "Click to crack today’s cookie").font(.system(size: 11, weight: .semibold))
                .multilineTextAlignment(.center).foregroundStyle(CardArtwork.color(0xffe9bb))
                .shadow(color: CardArtwork.color(0x280004).opacity(0.85), radius: 1, y: 0.5)
                .padding(.bottom, 4.5).allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .behindHeader()
    }

    private func crack(_ today: String) {
        guard opened != today else { return }
        GameSound.play(GameSound.Tune(notes: [320, 210, 150], voice: .pluck, gap: 0.025, length: 0.07))
        withAnimation(motion && !reducedMotion ? .spring(duration: 0.55, bounce: 0.2) : nil) { opened = today }
    }

    private func picture(_ image: Image?, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, shown: Bool) -> some View {
        ZStack { image?.resizable().interpolation(.high) }
            .frame(width: width, height: height)
            .opacity(shown ? 1 : 0)
            // The whole cookie gives way to its halves at once, and only they move.
            .animation(nil, value: shown)
            .offset(x: x, y: y)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// Half a cookie, which starts from where it was in the whole one. `side` is 1 on the left and -1 on the right.
    private func half(_ image: Image?, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, open: Bool, side: CGFloat) -> some View {
        picture(image, x: 0, y: 0, width: width, height: height, shown: open)
            .rotationEffect(.degrees(open ? 0 : 22 * side))
            .offset(x: x + (open ? 0 : 44 * side), y: y - (open ? 0 : 20))
    }

    private func slip(_ fortune: Fortune, open: Bool) -> some View {
        VStack(spacing: 2) {
            Text(fortune.text).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.9).foregroundStyle(CardArtwork.color(0xa3222b))
            Text("Lucky numbers " + fortune.lucky.map(String.init).joined(separator: "  ")).font(.system(size: 11, weight: .semibold))
                .lineLimit(1).minimumScaleFactor(0.9).foregroundStyle(CardArtwork.color(0x35507e))
        }
        .padding(.horizontal, 7)
        .padding(.bottom, 4)
        .frame(width: 204, height: 52)
        .background { PaperStrip().shadow(color: CardArtwork.color(0x140002).opacity(0.55), radius: 2, y: 2) }
        .rotationEffect(.degrees(-1.4))
        .scaleEffect(x: open ? 1 : 0.25, y: open ? 1 : 0.6)
        .opacity(open ? 1 : 0)
        .offset(x: 10, y: open ? 28 : 63)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine).accessibilityHidden(!open)
    }
}

/// A strip of paper that still curls a little from being folded.
private struct PaperStrip: View {
    private static let edge = Path(drawing: "M1 8Q100 -3 204 4Q306 8 406 2L408 88Q306 95 204 89Q102 84 2 95z")
    private static let folds = Gradient(stops: [(0xcfc6b2, 0), (0xf3eddd, 0.07), (0xfffdf6, 0.22), (0xf4eee0, 0.5),
                                                (0xfffcf3, 0.74), (0xeae2cf, 0.94), (0xbfb59f, 1)]
        .map { (color: UInt32, place: CGFloat) in Gradient.Stop(color: CardArtwork.color(color), location: place) })

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 408, y: size.height / 96)
            context.fill(Self.edge, with: .linearGradient(Self.folds, startPoint: .zero, endPoint: CGPoint(x: 408, y: 8)))
        }
    }
}
