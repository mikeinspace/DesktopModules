import SwiftUI

/// What a choice costs or brings.
struct TrailGoods: Equatable {
    var oats = 0
    var honey = 0
    var blankets = 0
    var hives = 0
}

struct TrailChoice {
    let title: String
    var days = 0
    var goods = TrailGoods()
    let result: String
}

struct TrailEvent {
    let mile: Int
    let text: String
    let first: TrailChoice
    let second: TrailChoice
    /// The two places where goods can be traded are on every trip.
    var always = false

    static let all: [TrailEvent] = [
        TrailEvent(mile: 14, text: "A cart pin snaps on the climb.",
                   first: TrailChoice(title: "Whittle a new one", days: 1, result: "A day of whittling. The cart rolls again."),
                   second: TrailChoice(title: "Trade a honey", goods: TrailGoods(honey: -1), result: "A cooper takes the honey and fits a pin.")),
        TrailEvent(mile: 25, text: "Kettle Creek. The miller likes honey.",
                   first: TrailChoice(title: "2 honey for 8 oats", goods: TrailGoods(oats: 8, honey: -2), result: "Eight measures of oats, still warm."),
                   second: TrailChoice(title: "Move along", result: "You wave to the miller and go on."), always: true),
        TrailEvent(mile: 38, text: "Sleet. The hives are getting cold.",
                   first: TrailChoice(title: "Wrap the hives", goods: TrailGoods(blankets: -1), result: "Snug. You can hear them humming."),
                   second: TrailChoice(title: "Keep going", goods: TrailGoods(hives: -1), result: "One hive goes quiet in the cold.")),
        TrailEvent(mile: 50, text: "Juniper Rest. A weaver is packing up.",
                   first: TrailChoice(title: "1 honey for a blanket", goods: TrailGoods(honey: -1, blankets: 1), result: "A striped one. The mule approves."),
                   second: TrailChoice(title: "Move along", result: "The road tips up toward the saddle."), always: true),
        TrailEvent(mile: 63, text: "A bear sits down behind the cart.",
                   first: TrailChoice(title: "Leave it a honey", goods: TrailGoods(honey: -1), result: "The bear stops to eat. You do not."),
                   second: TrailChoice(title: "Bang the pots", goods: TrailGoods(hives: -1), result: "It runs off, and so does a hive.")),
        TrailEvent(mile: 75, text: "Fog on Windy Saddle. No road in sight.",
                   first: TrailChoice(title: "Wait for morning", days: 1, goods: TrailGoods(oats: -1), result: "Morning. The valley is right there."),
                   second: TrailChoice(title: "Trust the mule", goods: TrailGoods(oats: -3), result: "A long way round, but the mule knew.")),
        TrailEvent(mile: 88, text: "Clover by the road, all in flower.",
                   first: TrailChoice(title: "Let them feed", days: 1, goods: TrailGoods(honey: 2), result: "Two jars fuller, and in no hurry."),
                   second: TrailChoice(title: "Nearly there", result: "You can see the valley gate."))
    ]
}

/// One trip with the hives. Every rule is here, so a trip can be played without its card.
struct Trail {
    enum Outcome { case traveling, arrived, stopped }
    enum Pace { case walk, hurry }
    static let length = 100
    static let lastDay = 14
    private static let places = [(50, "Juniper Rest"), (75, "Windy Saddle"), (length, "Clover Valley")]

    private(set) var day = 1
    private(set) var mile = 0
    private(set) var goods = TrailGoods(oats: 24, honey: 3, blankets: 2, hives: 5)
    private(set) var event: TrailEvent?
    private(set) var outcome = Outcome.traveling
    private(set) var line = "Clover Valley, 100 miles. Beat the frost."
    private let events: [TrailEvent]

    init<Source: RandomNumberGenerator>(using source: inout Source) {
        events = TrailEvent.all.filter { $0.always || Bool.random(using: &source) }
    }

    init(events: [TrailEvent]) { self.events = events }

    private var ahead: String {
        let place = Self.places.first { $0.0 > mile } ?? Self.places[Self.places.count - 1]
        let miles = place.0 - mile
        return "\(place.1) is \(miles) \(miles == 1 ? "mile" : "miles") on."
    }

    /// A day on the road, which something may cut short.
    mutating func travel(_ pace: Pace) {
        guard outcome == .traveling, event == nil else { return }
        let target = min(Self.length, mile + (pace == .walk ? 12 : 18))
        event = events.first { $0.mile > mile && $0.mile <= target }
        mile = event?.mile ?? target
        day += 1
        goods.oats -= pace == .walk ? 2 : 4
        line = event?.text ?? ["Good road today. ", "Dry and bright. ", "A long day. "][day % 3] + ahead
        settle()
    }

    mutating func feedBees() {
        guard outcome == .traveling, event == nil else { return }
        day += 1
        goods.oats -= 1
        goods.honey += 2
        line = "The bees work the thyme. Two more honey."
        settle()
    }

    /// Returns false when there isn't enough to pay with.
    @discardableResult
    mutating func choose(_ choice: TrailChoice) -> Bool {
        guard outcome == .traveling, event != nil else { return false }
        if goods.honey + choice.goods.honey < 0 {
            line = "Not enough honey for that."
            return false
        }
        if goods.blankets + choice.goods.blankets < 0 {
            line = "No blankets left to wrap them in."
            return false
        }
        day += choice.days
        goods.oats += choice.goods.oats
        goods.honey += choice.goods.honey
        goods.blankets += choice.goods.blankets
        goods.hives += choice.goods.hives
        event = nil
        line = choice.result
        settle()
        return true
    }

    private mutating func settle() {
        goods.oats = max(0, goods.oats)
        if goods.hives < 1 {
            stop("The last hive is gone. Turn back for home.")
        } else if mile >= Self.length {
            outcome = .arrived
            line = "Clover Valley, day \(day), with \(goods.hives) \(goods.hives == 1 ? "hive" : "hives")."
        } else if day > Self.lastDay {
            stop("First frost. The road is shut till spring.")
        } else if goods.oats < 1 {
            stop("No oats left. The mule sits down.")
        }
    }

    private mutating func stop(_ reason: String) {
        event = nil
        outcome = .stopped
        line = reason
    }
}

@MainActor
final class TrailSession: ObservableObject {
    @Published private(set) var trail: Trail
    /// Where the cart is drawn, which trails behind the rules while it rolls.
    @Published private(set) var shown = 0.0
    @Published private(set) var stride = 0.0
    @Published private(set) var rolling = false
    /// The most hives brought to the valley.
    @Published private(set) var best: Int
    var animated = true
    private var work: Task<Void, Never>?
    private let defaults: UserDefaults
    private let play: GameSound.Player
    private let key = "HoneyRoadBest"

    init(defaults: UserDefaults = .standard, trail: Trail? = nil, play: @escaping GameSound.Player = { GameSound.play($0) }) {
        self.defaults = defaults
        self.play = play
        var source = SystemRandomNumberGenerator()
        self.trail = trail ?? Trail(using: &source)
        best = defaults.integer(forKey: key)
    }

    func travel(_ pace: Trail.Pace) {
        guard !rolling, trail.outcome == .traveling, trail.event == nil else { return }
        var next = trail
        next.travel(pace)
        play(GameSound.Tune(notes: [196, 247, 294]))
        guard animated else { return arrive(next) }
        rolling = true
        let start = shown
        let distance = Double(next.mile) - start
        work = Task { [weak self] in
            let began = ContinuousClock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard let self, !Task.isCancelled else { return }
                let progress = min(1, (ContinuousClock.now - began) / .seconds(1.5))
                shown = start + distance * progress
                stride = progress * 15.7
                if progress >= 1 { return arrive(next) }
            }
        }
    }

    private func arrive(_ next: Trail) {
        rolling = false
        stride = 0
        settle(next)
        if next.outcome == .arrived {
            play(GameSound.Tune(notes: [294, 370, 440, 587, 740]))
        } else if next.event != nil {
            play(GameSound.Tune(notes: [330, 262]))
        }
    }

    private func settle(_ next: Trail) {
        trail = next
        shown = Double(next.mile)
        guard next.outcome == .arrived else { return }
        best = max(next.goods.hives, defaults.integer(forKey: key))
        defaults.set(best, forKey: key)
    }

    func feedBees() {
        guard !rolling else { return }
        var next = trail
        next.feedBees()
        play(GameSound.Tune(notes: [392, 440, 392, 494]))
        settle(next)
    }

    func choose(_ choice: TrailChoice) {
        guard !rolling else { return }
        var next = trail
        let paid = next.choose(choice)
        play(GameSound.Tune(notes: paid ? [330, 392] : [165]))
        settle(next)
    }

    func restart() {
        work?.cancel()
        rolling = false
        stride = 0
        var source = SystemRandomNumberGenerator()
        best = defaults.integer(forKey: key)
        settle(Trail(using: &source))
    }
}

struct HoneyRoadCard: View {
    @ObservedObject var session: TrailSession
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private let cream = CardArtwork.color(0xffe3b8)
    private var trail: Trail { session.trail }

    var body: some View {
        VStack(spacing: 3) {
            TrailScene(mile: session.shown, stride: session.stride, hives: trail.goods.hives)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(alignment: .topLeading) { badge }
                .accessibilityElement().accessibilityLabel("Mile \(trail.mile) of \(Trail.length), day \(trail.day)")
            stores
            Text(session.rolling ? "On the road…" : trail.line)
                .font(.system(size: 9.5, weight: .semibold)).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth: .infinity, alignment: .leading).frame(height: 12)
            choices.frame(height: 21)
        }
        .foregroundStyle(cream)
        .padding(.horizontal, 9).padding(.bottom, 8)
        .onChange(of: motion && !reducedMotion, initial: true) { session.animated = motion && !reducedMotion }
    }

    private var badge: some View {
        Text("Day \(min(trail.day, Trail.lastDay)) of \(Trail.lastDay)").font(.system(size: 8, weight: .bold)).monospacedDigit()
            .foregroundStyle(.white).padding(.horizontal, 4).padding(.vertical, 1)
            .background(CardArtwork.color(0x2a1430).opacity(0.7), in: RoundedRectangle(cornerRadius: 4))
            .padding(.leading, 5).padding(.top, 11).accessibilityHidden(true)
    }

    /// One line, or two in a panel too narrow to show the names in full.
    private var stores: some View {
        ViewThatFits(in: .horizontal) {
            storesLine.frame(idealWidth: 190, maxWidth: .infinity)
            storesGrid
        }
    }

    private var storesLine: some View {
        HStack(spacing: 4) {
            oats
            Spacer(minLength: 0)
            honey
            Spacer(minLength: 0)
            blankets
            Spacer(minLength: 0)
            hives
            Spacer(minLength: 0)
            GameSoundButton()
        }
        .frame(height: 12)
    }

    private var storesGrid: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) { oats; honey }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 1) { blankets; hives }
            Spacer(minLength: 0)
            GameSoundButton()
        }
        .frame(height: 24)
    }

    private var oats: some View { store("Oats", trail.goods.oats) }
    private var honey: some View { store("Honey", trail.goods.honey) }
    private var blankets: some View { store("Blankets", trail.goods.blankets) }
    private var hives: some View { store("Hives", trail.goods.hives) }

    private func store(_ name: String, _ count: Int) -> some View {
        HStack(spacing: 2) {
            Text(name).font(.system(size: 9, weight: .medium))
            Text("\(count)").font(.system(size: 9.5, weight: .bold)).monospacedDigit().foregroundStyle(CardArtwork.color(0xffc95c))
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .accessibilityElement(children: .combine)
    }

    private var choices: some View {
        HStack(spacing: 4) {
            if trail.outcome != .traveling {
                choice(session.best > 0 ? "Set out again  ·  Best \(session.best)" : "Set out again",
                       help: "Start a new trip. The best is the most hives you have brought to the valley.") { session.restart() }
            } else if let event = trail.event {
                choice(event.first.title) { session.choose(event.first) }
                choice(event.second.title) { session.choose(event.second) }
            } else {
                choice("Walk", help: "Up to 12 miles for 2 oats") { session.travel(.walk) }
                choice("Hurry", help: "Up to 18 miles for 4 oats") { session.travel(.hurry) }
                choice("Feed bees", help: "Stay a day for 2 honey. The mule eats 1 oats.") { session.feedBees() }
            }
        }
        .disabled(session.rolling).opacity(session.rolling ? 0.6 : 1)
    }

    private func choice(_ title: String, help: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 9.5, weight: .bold)).lineLimit(1).minimumScaleFactor(0.65)
                .padding(.horizontal, 3).frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(CardArtwork.color(0x43204a))
                .background(cream, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain).help(help)
    }
}

/// The road, the cart and the walker, drawn 104 units high at any width.
private struct TrailScene: View {
    let mile: Double
    let stride: Double
    let hives: Int

    private struct Light {
        let sky, sun, peaks, hills, trees, road, tufts: UInt32
    }
    /// Morning, noon, sleet on the climb, then the valley.
    private static let lights = [
        Light(sky: 0xf7b98a, sun: 0xfff1c9, peaks: 0xc9788a, hills: 0x8f4f74, trees: 0x6b3560, road: 0x4c2748, tufts: 0x3a1c39),
        Light(sky: 0x9fd0d6, sun: 0xfff6d8, peaks: 0x6d95ab, hills: 0x4a7a78, trees: 0x2f5c58, road: 0x7a5a3c, tufts: 0x4f3a2a),
        Light(sky: 0x8e99b5, sun: 0xdfe6f2, peaks: 0x66718f, hills: 0x4c5674, trees: 0x363f5a, road: 0x4d4a58, tufts: 0x33313f),
        Light(sky: 0xf9d67a, sun: 0xfffbe6, peaks: 0xe79a5c, hills: 0x8aa04a, trees: 0x58752f, road: 0xa8803f, tufts: 0x6f8a33)
    ]
    private static let peaks = Path(drawing: "M-40 104V66L10 34l26 18 34-30 44 38 30-16 40 26 36-40 48 44 28-18 40 24 40-42 50 46 30-20 40 22 34-36 50 40 30-16 40 26 40-38 60 40v36z")
    private static let snow = Path(drawing: "M70 22l-13 12 9-2 6 5 7-6 8 4zM220 30l-13 13 9-2 5 5 7-5 9 4zM376 26l-13 13 9-2 5 5 7-5 9 5z")
    private static let hive = Path(drawing: "M0 0v-9Q0-20 9-20T18-9V0z")
    private static let mule = Path(drawing: "M236 62q2-8 14-8h26q8 0 13-7l9-14q3-4 8-3l10 5q5 3 3 7l-2 3-12-1-8 17q-4 10-14 11h-34q-12 0-13-10z")
    private static let ears = Path(drawing: "M300 33l-3-15 7 13zM306 31l1-15 4 15z")
    private static let coat = Path(drawing: "M344 46q8-5 16 0l5 31h-25z")
    private static let hat = Path(drawing: "M338 33q15-5 30 0l-7-2q-2-9-8-9t-8 9z")
    private static let veil = Path(drawing: "M343 33h20l-2 13q-8 4-16 0z")
    /// The cart, mule and walker run from 94 to 370 in the drawing.
    private static let party = CGRect(x: 94, y: 0, width: 276, height: 104)

    var body: some View {
        Canvas { context, size in
            guard size.height > 0, size.width > 0 else { return }
            // A narrow panel shrinks the travelers, and a wide card shows more of the country.
            let scale = min(size.height / 104, size.width / 300)
            let width = size.width / scale
            context.translateBy(x: 0, y: size.height - 104 * scale)
            context.scaleBy(x: scale, y: scale)
            let light = Self.lights[min(3, max(0, Int(mile / 25)))]
            country(context, width: width, top: -(size.height / scale - 104), light: light)
            var party = context
            party.translateBy(x: (width - Self.party.width) / 2 - Self.party.minX, y: 4)
            cart(party)
            animal(party)
            walker(party)
            route(context, width: width, top: -(size.height / scale - 104))
        }
    }

    private func ink(_ value: UInt32) -> GraphicsContext.Shading { .color(CardArtwork.color(value)) }

    private func country(_ context: GraphicsContext, width: CGFloat, top: CGFloat, light: Light) {
        context.fill(Path(CGRect(x: 0, y: top, width: width, height: 104 - top)), with: ink(light.sky))
        // Explicit types, because GitHub's older compiler finds the mixed arithmetic ambiguous.
        let climb: Double = sin(mile / 100 * 3.1) * 8
        let across: CGFloat = CGFloat(mile) * 1.6 * width / 412
        let sun = CGPoint(x: 60 + across, y: 42 - CGFloat(climb))
        context.fill(Path(ellipseIn: CGRect(x: sun.x - 15, y: sun.y - 15, width: 30, height: 30)), with: ink(light.sun))
        // The range repeats, because a wide card sees past its end.
        for turn in 0..<3 {
            var far = context
            far.translateBy(x: CGFloat(turn) * 700 - mile * 1.6, y: 0)
            far.fill(Self.peaks, with: ink(light.peaks))
            far.fill(Self.snow, with: .color(.white.opacity(0.75)))
        }
        let shift = mile * 5
        var hills = Path()
        hills.move(to: CGPoint(x: 0, y: 104))
        for x in Swift.stride(from: 0, through: width + 8, by: 8) {
            hills.addLine(to: CGPoint(x: x, y: 74 + 5 * sin((x + shift) / 38) + 2 * sin((x + shift) / 17)))
        }
        hills.addLine(to: CGPoint(x: width + 8, y: 104))
        hills.closeSubpath()
        context.fill(hills, with: ink(light.hills))
        var trees = Path()
        let firstTree = Int(shift / 47) - 1
        for index in firstTree...(firstTree + Int(width / 47) + 3) {
            let wood = abs(index)
            let x = CGFloat(index * 47 + (wood * wood * 13) % 29) - shift
            let height = CGFloat(20 + (wood * 7) % 17)
            trees.move(to: CGPoint(x: x, y: 82))
            trees.addLine(to: CGPoint(x: x + height * 0.32, y: 82 - height))
            trees.addLine(to: CGPoint(x: x + height * 0.64, y: 82))
            trees.closeSubpath()
        }
        context.fill(trees, with: ink(light.trees))
        context.fill(Path(CGRect(x: 0, y: 86, width: width, height: 18)), with: ink(light.road))
        var tufts = Path()
        let near = mile * 26
        let firstTuft = Int(near / 48) - 1
        for index in firstTuft...(firstTuft + Int(width / 48) + 3) {
            let x = CGFloat(index * 48 + (abs(index) % 5) * 6) - near
            tufts.addLines([CGPoint(x: x, y: 103), CGPoint(x: x + 3, y: 95), CGPoint(x: x + 6, y: 100),
                            CGPoint(x: x + 9, y: 91), CGPoint(x: x + 12, y: 103)])
            tufts.closeSubpath()
        }
        context.fill(tufts, with: ink(light.tufts))
    }

    private func cart(_ context: GraphicsContext) {
        var context = context
        context.translateBy(x: 96, y: 74)
        context.fill(Path(CGRect(x: 0, y: 0, width: 112, height: 7)), with: ink(0x8a4a1f))
        context.stroke(Path(drawing: "M112 3l32-9"), with: ink(0x8a4a1f), lineWidth: 3)
        for index in 0..<max(0, hives) {
            var straw = context
            straw.translateBy(x: 3 + CGFloat(index) * 21.5, y: 0)
            straw.fill(Self.hive, with: ink(0xf3b640))
            straw.stroke(Path(drawing: "M.6-5h16.8M.6-10h16.8M3-15h12"), with: ink(0xb8741f), lineWidth: 1.6)
            straw.stroke(Self.hive, with: ink(0x7a4413), lineWidth: 1.5)
            straw.fill(Path(ellipseIn: CGRect(x: 6.7, y: -5.8, width: 4.6, height: 4.6)), with: ink(0x4a240c))
        }
        for x in [22.0, 90.0] {
            var wheel = context
            wheel.translateBy(x: x, y: 9)
            wheel.rotate(by: .degrees(mile * 70))
            wheel.stroke(Path(ellipseIn: CGRect(x: -10, y: -10, width: 20, height: 20)), with: ink(0x4a240c), lineWidth: 3)
            wheel.stroke(Path(drawing: "M-9 0H9M0-9V9M-6-6L6 6M6-6L-6 6"), with: ink(0x4a240c), lineWidth: 1.6)
        }
    }

    private func legs(_ context: GraphicsContext, _ steps: [(from: CGPoint, to: CGPoint)], _ color: UInt32) {
        var path = Path()
        for step in steps {
            path.move(to: step.from)
            path.addLine(to: step.to)
        }
        context.stroke(path, with: ink(color), style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }

    private func animal(_ context: GraphicsContext) {
        let swing = sin(stride) * 6
        legs(context, [(CGPoint(x: 247, y: 70), CGPoint(x: 245 + swing, y: 86)), (CGPoint(x: 282, y: 68), CGPoint(x: 284 - swing, y: 86)),
                       (CGPoint(x: 254, y: 71), CGPoint(x: 256 - swing, y: 86)), (CGPoint(x: 275, y: 70), CGPoint(x: 273 + swing, y: 86))], 0x4b3a3c)
        context.stroke(Path(drawing: "M237 60q-8 4-7 16"), with: ink(0x33262a), lineWidth: 3)
        context.fill(Self.mule, with: ink(0x6d5557))
        context.fill(Self.ears, with: ink(0x6d5557))
        context.stroke(Path(drawing: "M298 34l-14 20"), with: ink(0x33262a), lineWidth: 4)
        context.fill(Path(ellipseIn: CGRect(x: 307.2, y: 34.2, width: 3.6, height: 3.6)), with: ink(0x1d1316))
        context.fill(Path(CGRect(x: 250, y: 53, width: 22, height: 13)), with: ink(0xd6503c))
        context.stroke(Path(drawing: "M250 57h22M250 62h22"), with: ink(0xffe0a3), lineWidth: 1.5)
        context.stroke(Path(drawing: "M320 42q14 6 26 4"), with: ink(0x4a240c), lineWidth: 1.5)
    }

    private func walker(_ context: GraphicsContext) {
        let swing = sin(stride) * 6
        var context = context
        context.translateBy(x: 0, y: -abs(sin(stride)) * 1.5)
        legs(context, [(CGPoint(x: 347, y: 74), CGPoint(x: 346 - swing, y: 85)), (CGPoint(x: 357, y: 74), CGPoint(x: 359 + swing, y: 85))], 0x3a2530)
        context.fill(Self.coat, with: ink(0x2f7f86))
        context.stroke(Path(drawing: "M352 50l14 12"), with: ink(0x246269), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        context.fill(Path(ellipseIn: CGRect(x: 347, y: 31, width: 12, height: 12)), with: ink(0xd99a6c))
        context.fill(Self.veil, with: .color(.white.opacity(0.45)))
        context.fill(Self.hat, with: ink(0xf6dc9a))
        context.stroke(Self.hat, with: ink(0xa9762c), lineWidth: 1)
        context.stroke(Path(drawing: "M367 38v48"), with: ink(0x5a3018), lineWidth: 2.5)
    }

    /// The whole road along the top, with a stop at each quarter.
    private func route(_ context: GraphicsContext, width: CGFloat, top: CGFloat) {
        let y = top + 11
        let length = width - 40
        func line(to miles: Double) -> Path {
            Path { path in
                path.move(to: CGPoint(x: 20, y: y))
                path.addLine(to: CGPoint(x: 20 + length * miles / 100, y: y))
            }
        }
        func dot(_ miles: Double, _ radius: CGFloat, _ color: Color) {
            let circle = Path(ellipseIn: CGRect(x: 20 + length * miles / 100 - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            context.fill(circle, with: .color(color))
            context.stroke(circle, with: ink(0x2a1430), lineWidth: 2)
        }
        context.stroke(line(to: 100), with: .color(CardArtwork.color(0x2a1430).opacity(0.55)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        context.stroke(line(to: mile), with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for stop in 0...4 { dot(Double(stop) * 25, 4, .white) }
        dot(mile, 6, CardArtwork.color(0xf3b640))
    }
}
