#if os(macOS)
import AppKit
#endif
import EventKit
import SwiftUI

/// These themes redraw a few cards as well as recoloring them. Views read
/// the craft from the environment; every other theme leaves it nil.
enum ThemeCraft {
    case riso, departures, aqua, classic, workbench, pocket

    static let pink: UInt32 = 0xff5c80
    static let teal: UInt32 = 0x0c8d97
    static let navy: UInt32 = 0x22306f
    static let cream: UInt32 = 0xf4f0e2
    static let signal: UInt32 = 0xffcb2e

    /// Opaque card stock keeps text clear of the material behind it.
    var card: Color {
        let hex: UInt32 = switch self {
        case .riso: 0xfbf8ef
        case .departures: 0x0f1012
        case .aqua, .classic: 0xffffff
        case .workbench: Self.amigaBlue
        case .pocket: Self.lcd
        }
        return CardArtwork.color(hex)
    }
    var ink: Color {
        let hex: UInt32 = switch self {
        case .riso: Self.navy
        case .departures: Self.cream
        case .aqua: 0x1b1f24
        case .classic: 0x000000
        case .workbench: 0xffffff
        case .pocket: Self.lcdDark
        }
        return CardArtwork.color(hex)
    }
    var footer: Color {
        switch self {
        case .riso: CardArtwork.color(0xf6f1e5).opacity(0.95)
        case .departures: CardArtwork.color(0x17181b).opacity(0.80)
        case .classic: CardArtwork.color(0xdedede)
        case .aqua, .workbench, .pocket: .clear
        }
    }
    var headerFont: Font {
        if isPixel { return PixelFont.font(13, bold: true) }
        return self == .riso ? .custom("Futura-Bold", fixedSize: 13) : .system(size: 13, weight: .semibold)
    }
}

extension View {
    /// Ink for a themed surface, with a matching supporting color.
    @ViewBuilder func craftInk(_ craft: ThemeCraft?) -> some View {
        if let craft, craft.isRetro { foregroundStyle(craft.ink, craft.secondaryInk) } else { foregroundStyle(craft?.ink ?? .primary) }
    }
}

extension ModuleTheme {
    var craft: ThemeCraft? {
        switch self {
        case .riso: .riso
        case .departures: .departures
        case .aqua: .aqua
        case .classic: .classic
        case .workbench: .workbench
        case .pocket: .pocket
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
        case .riso: strip ? drawStrip(in: context) : drawPrint(in: context)
        case .departures: drawBoard(in: context)
        case .aqua: strip ? drawGloss(in: context) : drawPinstripes(in: context)
        case .classic: strip ? drawTitleBar(in: context) : drawDither(in: context)
        case .workbench: if strip { drawDragBar(in: context) }
        case .pocket: drawDotMatrix(in: context, rule: strip)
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

    private static func drawTitleBar(in context: CGContext) {
        fill(0xffffff, 1, CGRect(origin: .zero, size: points), in: context)
        for y in stride(from: CGFloat(2), to: 8, by: 2) { fill(0x000000, 1, row(y, 1), in: context) }
        fill(0x000000, 1, row(stripHeight - 1.5, 1.5), in: context)
    }

    private static func drawDither(in context: CGContext) {
        context.setFillColor(color(0x000000, 0.42))
        for y in stride(from: CGFloat(0), to: points.height, by: 2) {
            for x in stride(from: y.truncatingRemainder(dividingBy: 4) == 0 ? CGFloat(0) : 2, to: points.width, by: 4) {
                context.addRect(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        context.fillPath()
    }

    private static func drawDragBar(in context: CGContext) {
        fill(0xffffff, 1, row(0, 2), in: context)
        fill(0xffffff, 1, row(4, 2), in: context)
        fill(0xffffff, 1, row(stripHeight - 2, 2), in: context)
    }

    /// The gaps between the cells of an unlit screen.
    private static func drawDotMatrix(in context: CGContext, rule: Bool) {
        for y in stride(from: CGFloat(0), to: points.height, by: 2) { fill(ThemeCraft.lcdDark, 0.055, row(y, 0.5), in: context) }
        for x in stride(from: CGFloat(0), to: points.width, by: 2) {
            fill(ThemeCraft.lcdDark, 0.055, CGRect(x: x, y: 0, width: 0.5, height: points.height), in: context)
        }
        if rule { fill(ThemeCraft.lcdDark, 1, row(stripHeight - 2, 2), in: context) }
    }

    private static func drawPrint(in context: CGContext) {
        context.setFillColor(color(0xf3eee1))
        context.fill(CGRect(origin: .zero, size: points))
        context.setBlendMode(.multiply)
        context.setFillColor(color(ThemeCraft.pink))
        context.fillEllipse(in: CGRect(x: 46, y: 66, width: 208, height: 208))
        context.addLines(between: [CGPoint(x: 462, y: 0), CGPoint(x: 728, y: 0), CGPoint(x: 728, y: 70), CGPoint(x: 486, y: 132)])
        context.fillPath()
        context.setFillColor(color(ThemeCraft.teal))
        context.addLines(between: [.zero, CGPoint(x: 126, y: 0), CGPoint(x: 0, y: 86)])
        context.fillPath()
        halftone(in: context) { $0.addEllipse(in: CGRect(x: 130, y: 32, width: 216, height: 216)) }
        halftone(in: context) {
            $0.addLines(between: [CGPoint(x: 380, y: 300), CGPoint(x: 566, y: 24), CGPoint(x: 728, y: 268), CGPoint(x: 728, y: 300)])
        }
    }

    /// Two registration bars above a pale screen that text can sit on.
    private static func drawStrip(in context: CGContext) {
        context.setFillColor(color(0xe9e2d2))
        context.fill(CGRect(origin: .zero, size: points))
        context.setBlendMode(.multiply)
        context.setAlpha(0.16)
        halftone(in: context) { $0.addRect(CGRect(origin: .zero, size: points)) }
        context.setAlpha(1)
        context.setFillColor(color(ThemeCraft.pink))
        context.fill(CGRect(x: 0, y: 0, width: points.width, height: 3.5))
        context.setFillColor(color(ThemeCraft.teal))
        context.fill(CGRect(x: 0, y: 2, width: points.width, height: 3.5))
    }

    private static func halftone(in context: CGContext, shape: (CGContext) -> Void) {
        context.saveGState()
        shape(context)
        context.clip()
        context.rotate(by: 28 * .pi / 180)
        for x in stride(from: CGFloat(0), through: 840, by: 6) {
            for y in stride(from: CGFloat(-348), through: 300, by: 6) {
                context.addEllipse(in: CGRect(x: x, y: y, width: 3.9, height: 3.9))
            }
        }
        context.fillPath()
        context.restoreGState()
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

// MARK: - Riso artwork

/// The day of the month in two inks, slightly out of register.
struct RisoDay: View {
    let day: String

    var body: some View {
        ZStack {
            layer(ThemeCraft.teal).offset(x: 2.5, y: 2)
            layer(ThemeCraft.pink)
        }
        .compositingGroup()
    }

    private func layer(_ ink: UInt32) -> some View {
        Text(day).font(.custom("Futura-Bold", fixedSize: 40)).tracking(-2)
            .foregroundStyle(CardArtwork.color(ink)).blendMode(.multiply)
    }
}

struct RisoWeatherArt: View {
    enum Scene: Equatable { case clear, partlyCloudy, cloudy, fog, rain, snow, thunder }
    let code: Int
    let night: Bool

    static func scene(_ code: Int) -> Scene {
        switch code {
        case 0, 1: .clear
        case 2: .partlyCloudy
        case 45, 48: .fog
        case 51...67, 80...82: .rain
        case 71...77, 85, 86: .snow
        case 95...99: .thunder
        default: .cloudy
        }
    }

    var body: some View {
        let scene = Self.scene(code)
        Canvas { context, size in
            context.scaleBy(x: size.width / 60, y: size.height / 44)
            context.blendMode = .multiply
            let pink = GraphicsContext.Shading.color(CardArtwork.color(ThemeCraft.pink))
            let teal = GraphicsContext.Shading.color(CardArtwork.color(ThemeCraft.teal))
            if scene == .clear || scene == .partlyCloudy {
                let center = scene == .clear ? CGPoint(x: 30, y: 22) : CGPoint(x: 38, y: 16)
                let radius: CGFloat = scene == .clear ? 18 : 15
                let disc = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                if night {
                    let bite = Path(ellipseIn: CGRect(x: center.x - radius * 0.35, y: center.y - radius * 1.25,
                                                      width: radius * 2, height: radius * 2))
                    context.fill(disc.subtracting(bite), with: pink)
                } else {
                    context.fill(disc, with: pink)
                }
            }
            guard scene != .clear else { return }
            // Leave room beneath the cloud for whatever is falling from it.
            let falling = scene != .partlyCloudy && scene != .cloudy
            var cloud = Path()
            cloud.move(to: CGPoint(x: 13, y: 38))
            cloud.addArc(center: CGPoint(x: 14, y: 29), radius: 9, startAngle: .degrees(95), endAngle: .degrees(275), clockwise: false)
            cloud.addArc(center: CGPoint(x: 27, y: 22), radius: 13, startAngle: .degrees(190), endAngle: .degrees(350), clockwise: false)
            cloud.addArc(center: CGPoint(x: 42, y: 30), radius: 8, startAngle: .degrees(270), endAngle: .degrees(90), clockwise: false)
            cloud.closeSubpath()
            if falling { cloud = cloud.applying(CGAffineTransform(translationX: 0, y: -7)) }
            context.drawLayer { layer in
                layer.clip(to: cloud)
                layer.rotate(by: .degrees(28))
                var dots = Path()
                for x in stride(from: 0.0, through: 76, by: 4) {
                    for y in stride(from: -30.0, through: 44, by: 4) {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 2.6, height: 2.6))
                    }
                }
                layer.fill(dots, with: teal)
            }
            context.stroke(cloud, with: teal, lineWidth: 1.7)
            var marks = Path()
            switch scene {
            case .rain:
                for x in [16.0, 27, 38] {
                    marks.move(to: CGPoint(x: x + 2, y: 34))
                    marks.addLine(to: CGPoint(x: x - 1, y: 42))
                }
            case .fog:
                for y in [36.0, 41] {
                    marks.move(to: CGPoint(x: 9, y: y))
                    marks.addLine(to: CGPoint(x: 46, y: y))
                }
            case .thunder:
                marks.addLines([CGPoint(x: 31, y: 28), CGPoint(x: 25, y: 36), CGPoint(x: 31, y: 36), CGPoint(x: 26, y: 43)])
            case .snow:
                for x in [16.0, 27, 38] {
                    context.fill(Path(ellipseIn: CGRect(x: x - 2, y: x == 27 ? 38 : 35, width: 4.4, height: 4.4)), with: pink)
                }
            default: break
            }
            context.stroke(marks, with: pink, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        }
    }
}

/// Stands in for missing cover art.
struct RisoCover: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CardArtwork.color(0xf3eee1)))
            context.scaleBy(x: size.width / 60, y: size.height / 60)
            context.blendMode = .multiply
            context.fill(Path(ellipseIn: CGRect(x: 6, y: 5, width: 38, height: 38)), with: .color(CardArtwork.color(ThemeCraft.pink)))
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: 44))
            wave.addCurve(to: CGPoint(x: 60, y: 42), control1: CGPoint(x: 20, y: 30), control2: CGPoint(x: 40, y: 58))
            wave.addLine(to: CGPoint(x: 60, y: 60))
            wave.addLine(to: CGPoint(x: 0, y: 60))
            wave.closeSubpath()
            context.fill(wave, with: .color(CardArtwork.color(ThemeCraft.teal)))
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

#if os(macOS)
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
#endif
