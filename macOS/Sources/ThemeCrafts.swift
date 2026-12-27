import AppKit
import EventKit
import SwiftUI

/// These themes redraw a few cards as well as recoloring them. Views read
/// the craft from the environment; every other theme leaves it nil.
enum ThemeCraft {
    case departures, aqua

    static let cream: UInt32 = 0xf4f0e2
    static let signal: UInt32 = 0xffcb2e

    var theme: ModuleTheme {
        switch self {
        case .departures: .departures
        case .aqua: .aqua
        }
    }

    /// Opaque card stock keeps text clear of the material behind it.
    var card: Color { CardArtwork.color(self == .aqua ? 0xffffff : 0x0f1012) }
    var ink: Color { CardArtwork.color(self == .aqua ? 0x1b1f24 : Self.cream) }
    /// Keep supporting text readable: the system's secondary style fades too far into color.
    var secondaryInk: Color { ink.opacity(0.62) }
    var footer: Color { self == .aqua ? .clear : CardArtwork.color(0x17181b).opacity(0.80) }

    /// Aqua's filled title bar stops short of the content beneath it.
    var headerBand: CGFloat { self == .aqua ? 27 : 30 }
    var cardRadius: CGFloat? { self == .aqua ? 10 : nil }
}

extension View {
    /// Ink for a themed surface, with a matching supporting color.
    @ViewBuilder func craftInk(_ craft: ThemeCraft?) -> some View {
        if let craft, craft == .aqua { foregroundStyle(craft.ink, craft.secondaryInk) } else { foregroundStyle(craft?.ink ?? .primary) }
    }
}

extension ModuleTheme {
    var craft: ThemeCraft? {
        switch self {
        case .departures: .departures
        case .aqua: .aqua
        default: nil
        }
    }
}

extension IslandTheme {
    var craft: ThemeCraft? { ModuleTheme(rawValue: rawValue)?.craft }
}

extension IslandDashboardModule {
    /// Full-bleed artwork and games stay paired with their own foregrounds.
    var keepsOwnArtwork: Bool {
        switch self {
        case .photos, .sahur, .life, .blockfall, .rarePepe, .mempool, .selfieCamera: true
        case .sweets, .mixer, .radio, .paintChips, .rubberStamps, .kitchenTimer: true
        case .golf, .minefield, .beatBox, .diceTray, .moonDial: true
        case .honeyRoad, .glimmerBay, .stackReader, .qrMaker: true
        case .lavaLamp, .zenGarden, .rainWindow, .fishTank, .paint, .pixelPad, .spinArt: true
        case .pocketSynth, .tipSplitter, .luckyBall, .fortuneCookie, .whitePaper: true
        case .crossword, .cryptogram, .sudoku, .memoryMatch, .slidingTiles: true
        case .sunClock, .metronome, .starMap, .threePeaks, .kaleidoscope, .musicBox, .gita, .artGallery, .typewriter: true
        case .bubbleWrap, .newtonsCradle, .fidgetSpinner, .switchPanel: true
        case .pinArt, .worryBeads, .magneticSand, .slime: true
        default: false
        }
    }
}

private struct ThemeCraftKey: EnvironmentKey {
    static let defaultValue: ThemeCraft? = nil
}

extension EnvironmentValues {
    var themeCraft: ThemeCraft? {
        get { self[ThemeCraftKey.self] }
        set { self[ThemeCraftKey.self] = newValue }
    }
}

// MARK: - Materials

/// Drawn at two pixels per point for PremiumTextureGrid, like the bundled veneers.
enum CraftTexture {
    static let points = CGSize(width: 728, height: 336)

    static func image(_ craft: ThemeCraft, strip: Bool = false) -> NSImage? {
        let width = Int(points.width * 2), height = Int(points.height * 2)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Work in points from the top left, matching the tile origin.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 2, y: -2)
        switch craft {
        case .departures: drawBoard(in: context)
        case .aqua: strip ? drawGloss(in: context) : drawPinstripes(in: context)
        }
        return context.makeImage().map { NSImage(cgImage: $0, size: CGSize(width: width, height: height)) }
    }

    private static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        ModuleBackground.Color(hex: hex).appKitColor.withAlphaComponent(alpha).cgColor
    }

    private static func fill(_ hex: UInt32, _ alpha: CGFloat = 1, _ rect: CGRect, in context: CGContext) {
        context.setFillColor(color(hex, alpha))
        context.fill(rect)
    }

    private static func row(_ y: CGFloat, _ height: CGFloat) -> CGRect { CGRect(x: 0, y: y, width: points.width, height: height) }

    /// The visible part of a panel's title strip.
    static let stripHeight = DividerTabs.height - 2

    private static func drawPinstripes(in context: CGContext) {
        for y in stride(from: CGFloat(0), to: points.height, by: 4) { fill(0x7d8ea3, 0.13, row(y, 2), in: context) }
    }

    private static func drawGloss(in context: CGContext) {
        let half = stripHeight / 2
        for (y, start, end) in [(CGFloat(0), UInt32(0xffffff), UInt32(0xdfe3e8)), (half, 0xd0d5dc, 0xf1f3f5)] {
            guard let gradient = CGGradient(colorsSpace: nil, colors: [color(start), color(end)] as CFArray, locations: nil) else { continue }
            context.saveGState()
            context.clip(to: row(y, y == 0 ? half : points.height))
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: y), end: CGPoint(x: 0, y: y + half), options: .drawsAfterEndLocation)
            context.restoreGState()
        }
        fill(0xa3abb6, 1, row(stripHeight - 1, 1), in: context)
    }

    /// Slats repeat every 14 points, so mirrored rows meet on a seam.
    private static func drawBoard(in context: CGContext) {
        for y in stride(from: CGFloat(0), to: points.height, by: 14) {
            context.setFillColor(color(0x000000, 0.34))
            context.fill(CGRect(x: 0, y: y, width: points.width, height: 1))
            context.setFillColor(color(0xffffff, 0.05))
            context.fill(CGRect(x: 0, y: y + 1, width: points.width, height: 1))
        }
    }
}

// MARK: - Departures flaps

enum DepartureBoard {
    struct Clock: Equatable {
        let hour: String
        let minute: String
        let period: String
    }

    static var usesPeriod: Bool {
        DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") == true
    }

    /// A leading blank flap replaces a zero on a 12-hour board.
    static func clock(_ date: Date, zone: TimeZone = .current, period: Bool = usesPeriod) -> Clock {
        let time = IslandWorldClockCard.localClock(at: date, in: zone)
        let minute = String(format: "%02d", time.minute)
        guard period else { return Clock(hour: String(format: "%02d", time.hour), minute: minute, period: "") }
        let hour = time.hour % 12 == 0 ? 12 : time.hour % 12
        return Clock(hour: hour < 10 ? " \(hour)" : String(hour), minute: minute, period: time.hour < 12 ? "AM" : "PM")
    }

    static func countdown(from now: Date, to start: Date, calendar: Calendar = .current) -> String {
        guard calendar.isDate(start, inSameDayAs: now) else {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now).map { calendar.isDate(start, inSameDayAs: $0) } ?? false
            if tomorrow { return "Tomorrow" }
            return start.formatted(Date.FormatStyle(timeZone: calendar.timeZone).weekday(.abbreviated).day())
        }
        let minutes = max(0, Int(ceil(start.timeIntervalSince(now) / 60)))
        if minutes == 0 { return "Now" }
        return minutes < 60 ? "in \(minutes) min" : "in \(minutes / 60) h" + (minutes % 60 == 0 ? "" : " \(minutes % 60) min")
    }

    static func dayOffset(of zone: TimeZone, at date: Date, from home: TimeZone = .current) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        func day(_ zone: TimeZone) -> Date? {
            var local = Calendar(identifier: .gregorian)
            local.timeZone = zone
            return utc.date(from: local.dateComponents([.year, .month, .day], from: date))
        }
        guard let there = day(zone), let here = day(home) else { return 0 }
        return utc.dateComponents([.day], from: here, to: there).day ?? 0
    }

    static func next(in events: [EKEvent], after now: Date) -> EKEvent? {
        events.first { !$0.isAllDay && $0.startDate > now }
    }
}

struct FlapSize {
    let width: CGFloat
    let height: CGFloat
    let font: CGFloat
    static let small = FlapSize(width: 14, height: 21, font: 14.5)
    static let medium = FlapSize(width: 18, height: 28, font: 20)
    static let large = FlapSize(width: 32, height: 44, font: 33)
}

/// One flap. It turns when its character changes and is still the rest of the time.
private struct SplitFlap: View {
    let character: Character
    let size: FlapSize
    let color: Color
    @State private var previous: Character = " "
    @State private var turns = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("IslandMotion") private var motion = true

    var body: some View {
        FlapFace(turns: turns, old: previous, new: character, size: size, color: color)
            .onChange(of: character) { old, _ in
                previous = old
                guard motion, !reduced else { return }
                withAnimation(.easeInOut(duration: 0.34)) { turns += 1 }
            }
    }
}

private struct FlapFace: View, Animatable {
    var turns: Double
    let old: Character
    let new: Character
    let size: FlapSize
    let color: Color
    nonisolated var animatableData: Double {
        get { turns }
        set { turns = newValue }
    }

    var body: some View {
        // A whole number means the flap has landed.
        let progress = turns - turns.rounded(.down)
        let turning = progress > 0
        ZStack {
            VStack(spacing: 0) {
                half(new, top: true)
                half(turning ? old : new, top: false)
            }
            if turning {
                VStack(spacing: 0) {
                    half(old, top: true)
                        .rotation3DEffect(.degrees(-180 * min(progress, 0.5)), axis: (1, 0, 0), anchor: .bottom, perspective: 0.4)
                        .opacity(progress < 0.5 ? 1 : 0)
                    half(new, top: false)
                        .rotation3DEffect(.degrees(180 * (1 - max(progress, 0.5))), axis: (1, 0, 0), anchor: .top, perspective: 0.4)
                        .opacity(progress < 0.5 ? 0 : 1)
                }
            }
            // A hairline on small flaps, or it cuts through the digit.
            Rectangle().fill(.black.opacity(size.width > 24 ? 0.70 : 0.42)).frame(height: size.width > 24 ? 1 : 0.5)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: size.width / 9))
    }

    private func half(_ character: Character, top: Bool) -> some View {
        Text(String(character))
            .font(.custom("HelveticaNeue-Bold", fixedSize: size.font))
            .foregroundStyle(color)
            .frame(width: size.width, height: size.height)
            .frame(height: size.height / 2, alignment: top ? .top : .bottom)
            .background(CardArtwork.color(top ? 0x36383d : 0x2a2c30))
            .clipped()
    }
}

struct FlapText: View {
    let text: String
    var size = FlapSize.small
    var color = CardArtwork.color(ThemeCraft.cream)

    var body: some View {
        HStack(spacing: size.width > 24 ? 3 : 2) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, character in
                SplitFlap(character: character, size: size, color: color)
            }
        }.accessibilityHidden(true)
    }
}

struct FlapClock: View {
    let date: Date
    var zone = TimeZone.current
    var size = FlapSize.small

    var body: some View {
        let clock = DepartureBoard.clock(date, zone: zone)
        HStack(spacing: size.width > 24 ? 4 : 2) {
            FlapText(text: clock.hour, size: size)
            Text(":").font(.system(size: size.font * 0.8, weight: .bold))
            FlapText(text: clock.minute, size: size)
            if !clock.period.isEmpty {
                Text(clock.period).font(.system(size: max(Readability.smallest, size.font * 0.36), weight: .bold)).padding(.leading, 2)
            }
        }
        .foregroundStyle(CardArtwork.color(ThemeCraft.cream))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(IslandWorldClockCard.localTime(at: date, in: zone))
    }
}

struct FlapWorldClock: View {
    let cities: [(name: String, zone: TimeZone)]
    let now: Date

    var body: some View {
        VStack(spacing: 7) {
            ForEach(Array(cities.enumerated()), id: \.offset) { _, city in
                let offset = DepartureBoard.dayOffset(of: city.zone, at: now)
                HStack(spacing: 6) {
                    Text(city.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    if offset != 0 {
                        Text(offset > 0 ? "+\(offset)" : "−\(-offset)").font(.system(size: 11, weight: .bold))
                            .foregroundStyle(CardArtwork.color(ThemeCraft.signal))
                    }
                    Spacer(minLength: 4)
                    FlapClock(date: now, zone: city.zone)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(city.name), \(IslandWorldClockCard.localTime(at: now, in: city.zone))" +
                                    (offset == 0 ? "" : offset > 0 ? ", next day" : ", previous day"))
            }
        }
        .padding(.horizontal, 12).padding(.bottom, 8)
        .frame(maxHeight: .infinity)
    }
}

struct NextDeparture: View {
    let title: String
    let start: Date
    let now: Date
    let meeting: URL?

    var body: some View {
        VStack(spacing: 7) {
            FlapClock(date: start, size: .large)
            HStack(spacing: 5) {
                Text(title).lineLimit(1).truncationMode(.tail)
                Text(DepartureBoard.countdown(from: now, to: start)).fixedSize()
                    .foregroundStyle(CardArtwork.color(ThemeCraft.signal))
                if let meeting {
                    Button("Join") { NSWorkspace.shared.open(meeting) }.foregroundStyle(.tint).help(meeting.absoluteString)
                }
            }.font(.system(size: 12, weight: .semibold))
        }.frame(maxWidth: .infinity)
    }
}
