#if os(macOS)
import AppKit
#endif
import SwiftUI

/// Aqua, Classic, Workbench and Pocket. Each redraws card title bars, buttons and
/// progress; the three pixel themes also share one typeface and icon set.
extension ThemeCraft {
    var isRetro: Bool { self != .riso && self != .departures }
    var isPixel: Bool { isRetro && self != .aqua }
    var isLight: Bool { self != .departures && self != .workbench }
    /// Small resting text sits on plain color for all but the Departures slats.
    var plainAtRest: Bool { self != .departures }

    var theme: ModuleTheme {
        switch self {
        case .riso: .riso
        case .departures: .departures
        case .aqua: .aqua
        case .classic: .classic
        case .workbench: .workbench
        case .pocket: .pocket
        }
    }
    var accent: Color { Color(nsColor: theme.accent) }

    /// Title bars can be printed in reverse of the card beneath them.
    var headerInk: Color { self == .workbench ? CardArtwork.color(Self.amigaBlue) : ink }

    /// Gains and losses, or good and low. Bright greens and reds vanish on the Pocket screen.
    static func signal(_ craft: ThemeCraft?, good: Bool) -> Color {
        if craft == .pocket { return CardArtwork.color(good ? 0x0b4a1c : 0x7a1414) }
        return good ? IslandColors.green : IslandColors.red
    }

    /// Keep supporting text readable: the system's secondary style fades too far into color.
    var secondaryInk: Color { ink.opacity(self == .pocket || self == .workbench ? 0.80 : 0.62) }

    /// A filled title bar stops short of the content beneath it.
    var headerBand: CGFloat { self == .aqua || self == .classic || self == .workbench ? 27 : 30 }

    var cardRadius: CGFloat? {
        switch self {
        case .riso, .departures: nil
        case .aqua: 10
        case .classic, .workbench: 4
        case .pocket: 6
        }
    }

    static let amigaBlue: UInt32 = 0x004c99
    static let lcd: UInt32 = 0x9bbc0f
    static let lcdDark: UInt32 = 0x0a280a
    static let lcdMid: UInt32 = 0x306230
    static let lcdLight: UInt32 = 0x8bac0f
}

// MARK: - Pixel type

/// Desktop Pixel is drawn on a grid of ten pixels per em, so only sizes that put
/// each pixel on a whole display pixel are used.
enum PixelFont {
    private static let ready: Bool = {
        let urls = ["Regular", "Bold"].compactMap { Bundle.main.url(forResource: "DesktopPixel-" + $0, withExtension: "ttf") }
        urls.forEach { CTFontManagerRegisterFontsForURL($0 as CFURL, .process, nil) }
        return urls.count == 2
    }()

    static func size(for points: CGFloat) -> CGFloat {
        switch points {
        case ..<11.5: 10
        case ..<17: 15
        case ..<23: 20
        case ..<31: 30
        default: 40
        }
    }

    static func appKit(_ points: CGFloat, bold: Bool) -> NSFont {
        let size = size(for: points)
        return (ready ? NSFont(name: "DesktopPixel-" + (bold ? "Bold" : "Regular"), size: size) : nil)
            ?? .monospacedSystemFont(ofSize: points, weight: bold ? .bold : .regular)
    }

    static func font(_ points: CGFloat, bold: Bool) -> Font { Font(appKit(points, bold: bold)) }
}

private struct CardFont: ViewModifier {
    @Environment(\.themeCraft) private var craft
    let font: Font
    let size: CGFloat
    let bold: Bool

    func body(content: Content) -> some View {
        content.font(craft?.isPixel == true ? PixelFont.font(size, bold: bold) : font)
    }
}

extension View {
    /// The system font, or its pixel counterpart on a pixel theme's card.
    func cardFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(CardFont(font: .system(size: size, weight: weight, design: design), size: size,
                          bold: [.semibold, .bold, .heavy, .black].contains(weight)))
    }

    func cardFont(_ font: Font, size: CGFloat, bold: Bool = false) -> some View {
        modifier(CardFont(font: font, size: size, bold: bold))
    }
}

// MARK: - Pixel icons

/// `#` outline, `o` fill, `+` accent, `@` the current text color.
struct PixelArt: View {
    let rows: [String]
    var scale: CGFloat = 1.5

    static let icons: [String: [String]] = [
        "house": [".....@.....", "....@@@....", "...@@.@@...", "..@@...@@..", ".@@.....@@.", "@@@.....@@@",
                       "..@..@..@..", "..@..@..@..", "..@@@@@@@.."],
        "tray": ["..@@@@@@@..", ".@.......@.", ".@.......@.", "@@@@...@@@@", "@..@...@..@", "@...@@@...@",
                 "@.........@", "@@@@@@@@@@@"],
        "list.clipboard": ["...@@@...", "@@@@.@@@@", "@..@@@..@", "@.......@", "@.@@@@@.@", "@.......@", "@.@@@@@.@",
                      "@.......@", "@@@@@@@@@"],
        "camera": ["...@@@@...", "@@@@..@@@@", "@........@", "@...@@...@", "@..@..@..@", "@...@@...@", "@........@",
                   "@@@@@@@@@@"],
        "play.fill": ["@@....", "@@@@..", "@@@@@@", "@@@@@@", "@@@@..", "@@...."],
        "pause.fill": ["@@..@@", "@@..@@", "@@..@@", "@@..@@", "@@..@@", "@@..@@"],
        "backward.fill": ["@...@.@", "@..@@@@", "@.@@@@@", "@.@@@@@", "@..@@@@", "@...@.@"],
        "forward.fill": ["@.@...@", "@@@@..@", "@@@@@.@", "@@@@@.@", "@@@@..@", "@.@...@"],
        "chevron.down": ["@.....@", "@@...@@", ".@@.@@.", "..@@@..", "...@..."],
        "chevron.up": ["...@...", "..@@@..", ".@@.@@.", "@@...@@", "@.....@"],
        "music.note": ["...@@@@@@", "...@@@@@@", "...@....@", "...@....@", "...@....@", ".@@@..@@@", "@@@@.@@@@", ".@@...@@."]
    ]

    private static let cloud = ["....####....", "...#oooo#...", "|.###oooo#..", "#oooooooo##.", "#oooooooooo#",
                                "#oooooooooo#", ".##########."].map { $0.replacingOccurrences(of: "|", with: "") }
    private static let sun = [".....++.....", ".+...++...+.", "..+......+..", "....++++....", "...++++++...", "++.++++++.++",
                              "++.++++++.++", "...++++++...", "....++++....", "..+......+..", ".+...++...+.", ".....++....."]
    private static let moon = ["....#####...", "..###.......", ".###........", ".###........", "####........", "####........",
                               "####........", ".###......#.", ".####...###.", "..########..", "....#####..."]
        .map { $0.replacingOccurrences(of: "#", with: "+") }

    /// Fourteen by twelve pixels, whatever the weather.
    static func weather(_ name: String) -> [String] {
        var grid = [[Character]](repeating: [Character](repeating: ".", count: 14), count: 12)
        func stamp(_ rows: [String], x: Int, y: Int) {
            for (row, line) in rows.enumerated() {
                for (column, pixel) in line.enumerated()
                where pixel != "." && grid.indices.contains(y + row) && grid[0].indices.contains(x + column) {
                    grid[y + row][x + column] = pixel
                }
            }
        }
        switch name {
        case "sun.max": stamp(sun, x: 1, y: 0)
        case "moon.stars": stamp(moon, x: 1, y: 0)
        case "cloud.sun", "cloud.moon":
            stamp(name == "cloud.sun" ? sun : moon, x: 3, y: -1)
            stamp(cloud, x: 0, y: 5)
        case "cloud.rain", "cloud.snow", "cloud.bolt.rain", "cloud.fog":
            stamp(cloud, x: 1, y: 0)
            switch name {
            case "cloud.rain": stamp(["..+...+...+.", ".+...+...+..", ".+...+...+.."], x: 1, y: 8)
            case "cloud.snow": stamp(["..+.....+...", ".....+.....+", "..+.....+..."], x: 1, y: 8)
            case "cloud.fog": stamp(["++++++++++..", "............", "..++++++++++"], x: 1, y: 8)
            default: stamp([".....+++....", "...++++.....", ".....++.....", "....+......."], x: 1, y: 7)
            }
        default: stamp(cloud, x: 1, y: 2)
        }
        return grid.map { String($0) }
    }

    @Environment(\.themeCraft) private var craft

    var body: some View {
        let columns = rows.map(\.count).max() ?? 0
        let colors: [Character: Color] = switch craft {
        case .workbench: ["#": .black, "o": .white, "+": CardArtwork.color(0xffb04a)]
        case .pocket: ["#": CardArtwork.color(ThemeCraft.lcdDark), "o": CardArtwork.color(ThemeCraft.lcdLight),
                       "+": CardArtwork.color(ThemeCraft.lcdMid)]
        default: ["#": .black, "o": .white, "+": CardArtwork.color(0x777777)]
        }
        Canvas { context, _ in
            for pixel in "#o+@" {
                var path = Path()
                for (y, row) in rows.enumerated() {
                    for (x, cell) in row.enumerated() where cell == pixel {
                        path.addRect(CGRect(x: CGFloat(x) * scale, y: CGFloat(y) * scale, width: scale, height: scale))
                    }
                }
                if let color = colors[pixel] { context.fill(path, with: .color(color)) } else { context.fill(path, with: .foreground) }
            }
        }
        .frame(width: CGFloat(columns) * scale, height: CGFloat(rows.count) * scale)
    }
}

/// A system symbol, or its pixel drawing where the theme has one.
struct CraftIcon: View {
    let name: String
    var scale: CGFloat = 1.5
    @Environment(\.themeCraft) private var craft

    var body: some View {
        if craft?.isPixel == true, let rows = PixelArt.icons[name] {
            PixelArt(rows: rows, scale: scale).accessibilityHidden(true)
        } else {
            Image(systemName: name)
        }
    }
}

// MARK: - Card furniture

/// Fills the space between a title and its controls, as those title bars did.
struct CraftHeaderRule: View {
    let craft: ThemeCraft?

    var body: some View {
        Group {
            if craft == .classic {
                VStack(spacing: 1) { ForEach(0..<6, id: \.self) { _ in Rectangle().frame(height: 1) } }
            } else if craft == .workbench {
                VStack(spacing: 3) { ForEach(0..<2, id: \.self) { _ in Rectangle().frame(height: 3) } }
            } else {
                Color.clear.frame(height: 1)
            }
        }
        .foregroundStyle(craft?.headerInk ?? .clear)
        .padding(.leading, craft == .classic || craft == .workbench ? 7 : 0)
        .frame(minWidth: 0, maxWidth: .infinity)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct CraftHeaderBand: View {
    let craft: ThemeCraft

    var body: some View {
        switch craft {
        case .aqua:
            LinearGradient(stops: [.init(color: .white, location: 0), .init(color: CardArtwork.color(0xdfe3e8), location: 0.5),
                                   .init(color: CardArtwork.color(0xd0d5dc), location: 0.52), .init(color: CardArtwork.color(0xf1f3f5), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .bottom) { CardArtwork.color(0xa3abb6).frame(height: 1) }
        case .classic: Color.white.overlay(alignment: .bottom) { Color.black.frame(height: 1.5) }
        case .workbench: Color.white
        case .riso, .departures, .pocket: Color.clear
        }
    }
}

/// The theme's own card border, or the lit edge other cards share.
struct CardEdge: View {
    @Environment(\.strongContrast) private var strong
    let craft: ThemeCraft?
    let radius: CGFloat
    let top: Double
    let bottom: Double

    var body: some View {
        if let craft, craft.isRetro {
            CraftCardEdge(craft: craft, radius: radius)
        } else {
            let light = LinearGradient(colors: [.white.opacity(top), .white.opacity(bottom)], startPoint: .top, endPoint: .bottom)
            let shape = RoundedRectangle(cornerRadius: radius)
            if strong {
                // A light line inside a dark one shows on any card and any panel.
                shape.strokeBorder(.black, lineWidth: 3).overlay { shape.inset(by: 0.75).strokeBorder(.white, lineWidth: 1.5) }
                    .allowsHitTesting(false)
            } else {
                shape.strokeBorder(light).allowsHitTesting(false)
            }
        }
    }
}

struct CraftCardEdge: View {
    let craft: ThemeCraft
    let radius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        Group {
            switch craft {
            case .aqua: shape.strokeBorder(CardArtwork.color(0x7f8a99).opacity(0.75), lineWidth: 1)
            case .classic: shape.strokeBorder(.black, lineWidth: 1.5)
            case .workbench: shape.strokeBorder(.white, lineWidth: 2)
            case .pocket:
                shape.strokeBorder(CardArtwork.color(ThemeCraft.lcdDark), lineWidth: 2)
                    .overlay { shape.inset(by: 3).strokeBorder(CardArtwork.color(ThemeCraft.lcdMid), lineWidth: 1) }
            case .riso, .departures: EmptyView()
            }
        }.allowsHitTesting(false)
    }
}

/// The face behind the selected page and the playback buttons.
struct CraftButtonFace: View {
    let craft: ThemeCraft
    var active = false

    /// What to draw on top of the face.
    static func ink(_ craft: ThemeCraft, active: Bool) -> Color {
        switch craft {
        case .classic: active ? .white : .black
        case .workbench: active ? .black : CardArtwork.color(ThemeCraft.amigaBlue)
        case .pocket: CardArtwork.color(0xc4dc4a)
        case .riso, .departures, .aqua: craft.ink
        }
    }

    var body: some View {
        switch craft {
        case .aqua:
            Capsule().fill(LinearGradient(stops: active ? [
                .init(color: CardArtwork.color(0xe3f1ff), location: 0), .init(color: CardArtwork.color(0x86bff8), location: 0.48),
                .init(color: CardArtwork.color(0x4b98ee), location: 0.52), .init(color: CardArtwork.color(0xb5e2ff), location: 1)
            ] : [
                .init(color: .white, location: 0), .init(color: CardArtwork.color(0xe6e8eb), location: 0.48),
                .init(color: CardArtwork.color(0xcfd3d8), location: 0.52), .init(color: .white, location: 1)
            ], startPoint: .top, endPoint: .bottom))
            .overlay { Capsule().strokeBorder(CardArtwork.color(active ? 0x1c4f94 : 0x000000).opacity(active ? 0.8 : 0.32), lineWidth: 1) }
            .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
        case .classic:
            RoundedRectangle(cornerRadius: 5).fill(active ? Color.black : .white)
                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.black, lineWidth: 1.5) }
        case .workbench: Rectangle().fill(active ? craft.accent : .white)
        case .pocket: RoundedRectangle(cornerRadius: active ? 3 : 12).fill(CardArtwork.color(active ? ThemeCraft.lcdDark : ThemeCraft.lcdMid))
        case .riso, .departures: EmptyView()
        }
    }
}

/// Progress in the manner of each system. The caller handles scrubbing.
struct CraftProgress: View {
    let craft: ThemeCraft
    let fraction: Double

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            let filled = CGRect(x: 0, y: 0, width: (size.width * min(1, max(0, fraction)) * 2).rounded() / 2, height: size.height)
            switch craft {
            case .aqua:
                context.clip(to: Path(roundedRect: bounds, cornerRadius: size.height / 2))
                context.fill(Path(bounds), with: .linearGradient(Gradient(colors: [CardArtwork.color(0xaeb3ba), .white]),
                                                                 startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                var bar = context
                bar.clip(to: Path(roundedRect: filled, cornerRadius: size.height / 2))
                bar.fill(Path(filled), with: .color(CardArtwork.color(0x3a8bee)))
                for x in stride(from: -size.height, to: filled.maxX, by: 14) {
                    var stripe = Path()
                    stripe.addLines([CGPoint(x: x, y: size.height), CGPoint(x: x + 5, y: 0), CGPoint(x: x + 12, y: 0),
                                     CGPoint(x: x + 7, y: size.height)])
                    bar.fill(stripe, with: .color(CardArtwork.color(0x7cb8fa)))
                }
                bar.fill(Path(CGRect(x: 0, y: 0, width: filled.width, height: size.height * 0.45)), with: .color(.white.opacity(0.45)))
            case .classic:
                context.fill(Path(bounds), with: .color(.white))
                var dither = Path()
                for (row, y) in stride(from: 0, to: size.height, by: 1).enumerated() {
                    for x in stride(from: CGFloat(row % 2), to: filled.maxX, by: 2) {
                        dither.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                    }
                }
                context.fill(dither, with: .color(.black))
                context.fill(Path(CGRect(x: max(0, filled.maxX - 1), y: 0, width: 1, height: size.height)), with: .color(.black))
                context.stroke(Path(bounds.insetBy(dx: 0.5, dy: 0.5)), with: .color(.black), lineWidth: 1)
            case .workbench:
                context.fill(Path(bounds), with: .color(.black))
                context.fill(Path(filled), with: .color(craft.accent))
            default:
                context.fill(Path(bounds), with: .color(CardArtwork.color(ThemeCraft.lcdLight)))
                context.fill(Path(filled), with: .color(CardArtwork.color(ThemeCraft.lcdMid)))
                context.stroke(Path(bounds.insetBy(dx: 0.5, dy: 0.5)), with: .color(CardArtwork.color(ThemeCraft.lcdDark)), lineWidth: 1)
            }
        }
    }
}

/// Today's date as a page from each system's calendar.
struct CraftDay: View {
    let craft: ThemeCraft
    let date: Date

    var body: some View {
        let month = Text(date, format: .dateTime.month(.abbreviated)).textCase(.uppercase)
        let day = Text(date, format: .dateTime.day())
        let weekday = Text(date, format: .dateTime.weekday(.abbreviated)).textCase(.uppercase)
        if craft == .aqua {
            VStack(spacing: 1) {
                weekday.font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 17)
                    .background(LinearGradient(colors: [CardArtwork.color(0xf0705f), CardArtwork.color(0xc02a1e)], startPoint: .top, endPoint: .bottom))
                day.font(.system(size: 28, weight: .semibold))
                month.font(.system(size: 11, weight: .semibold)).padding(.bottom, 4)
            }
            .foregroundStyle(craft.ink)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
        } else {
            VStack(spacing: 3) {
                weekday.cardFont(size: 13).foregroundStyle(craft == .workbench ? CardArtwork.color(0xb35900) : ink)
                day.cardFont(size: 28, weight: .bold)
                month.cardFont(size: 13)
            }
            .foregroundStyle(ink)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background(craft == .pocket ? CardArtwork.color(ThemeCraft.lcdMid) : .white)
            .overlay { if craft == .classic { Rectangle().strokeBorder(.black, lineWidth: 1.5) } }
        }
    }

    private var ink: Color {
        craft == .pocket ? CardArtwork.color(0xc4dc4a) : craft == .workbench ? CardArtwork.color(ThemeCraft.amigaBlue) : craft.ink
    }
}
