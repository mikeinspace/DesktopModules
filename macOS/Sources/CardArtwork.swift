import SwiftUI

enum CardArtwork {
    static func color(_ hex: UInt32) -> Color {
        Color(nsColor: ModuleBackground.Color(hex: hex).appKitColor)
    }

    static func ink(_ module: IslandDashboardModule) -> Color? {
        switch module {
        case .calculator: showsDark(.calculator, at: opacity) ? lightInk : color(0x36332d)
        case .monitor: color(0x7ff3bd)
        case .capture: color(0xffd896)
        case .rarePepe: RarePepeCard.ivory
        case .worldClock, .sahur: color(0xffe7bb)
        case .downloads: color(0x123d6a)
        case .photos: color(0xffe1ae)
        case .blockfall: color(0x87f5ed)
        case .life: color(0xc7ff83)
        case .launch: color(0xe6d9ff)
        case .calendar, .mempool: .white
        case .reminders: color(0x573979)
        case .packages: color(0x482f20)
        case .habits: color(0xd5f5ac)
        case .convert: color(0xd5f0ff)
        case .internet: color(0x80eefb)
        case .sweets: color(0xffd9e4)
        case .mixer: color(0xe9e6df)
        case .radio: color(0xffe9c9)
        case .paintChips: color(0x26282c)
        case .rubberStamps: color(0x43240f)
        case .kitchenTimer: color(0xfff3e2)
        case .golf: color(0xf1ffe9)
        case .minefield: color(0xdff3ff)
        case .beatBox: color(0xf4efe6)
        case .diceTray: color(0xffe9cf)
        case .moonDial: color(0xe9e4d2)
        case .honeyRoad: color(0xffe3b8)
        case .glimmerBay: color(0xd3ecff)
        case .stackReader: color(0x1d2f2b)
        case .qrMaker: color(0xf0fffb)
        case .lavaLamp, .rainWindow, .fishTank: .white
        case .zenGarden: color(0xf7ead0)
        case .paint: color(0x17181b)
        case .pixelPad: color(0xf0ebff)
        case .spinArt: color(0xeafff8)
        case .pocketSynth: color(0x25231e)
        case .tipSplitter: color(0x0d3a30)
        case .luckyBall: color(0xfff3e8)
        case .fortuneCookie: color(0xffe9bb)
        case .whitePaper: color(0x15181c)
        case .crossword: color(0x15181c)
        case .cryptogram: color(0xf1f3e4)
        case .sudoku: color(0x24211a)
        case .memoryMatch: color(0x4a0f27)
        case .slidingTiles: color(0xe9fbf7)
        case .gita: .white
        case .metronome: color(0x0b2333)
        case .starMap: color(0xf4e7c4)
        case .sunClock, .threePeaks, .kaleidoscope, .musicBox, .artGallery: .white
        case .typewriter: color(0x3a2204)
        case .bubbleWrap, .newtonsCradle, .pinArt, .slime: .white
        case .fidgetSpinner: color(0x2b1a02)
        case .switchPanel: color(0x1d2725)
        case .worryBeads: color(0xfff4dc)
        case .magneticSand: color(0x22262a)
        default: nil
        }
    }

    /// Card opacity from Settings.
    static var opacity: Double { UserDefaults.standard.object(forKey: "StudioGlass") as? Double ?? 1 }

    /// Calculator, Notepad and News lie over a dark background. Below about half opacity it shows through
    /// their paper enough for light text to read better than dark. News has whiter paper and darker ink, so it
    /// switches later. Vaporwave and Deep Ocean are the lightest backgrounds, and Default the darkest.
    static func showsDark(_ module: IslandDashboardModule, at opacity: Double) -> Bool { opacity < (module == .news ? 0.41 : 0.47) }
    /// Lighter supporting text on those cards takes the full ink once the background shows through.
    static func fade(_ amount: Double, at opacity: Double) -> Double { opacity < 0.7 ? 1 : amount }
    static let lightInk = color(0xfff8e8)

    /// Artwork with dark text that stays the same over light and dark themes, so neither ink would suit it when faded.
    static func keepsPaper(_ module: IslandDashboardModule) -> Bool {
        [.paintChips, .rubberStamps, .stackReader, .paint, .pocketSynth, .tipSplitter, .whitePaper, .crossword, .sudoku, .memoryMatch, .metronome, .typewriter,
         .fidgetSpinner, .switchPanel, .magneticSand].contains(module) && CardLayout.override(module)?.usesPanelStyle != false
    }

    static func headerDesign(_ module: IslandDashboardModule) -> Font.Design {
        switch module {
        case .monitor: .monospaced
        case .worldClock: .serif
        default: .rounded
        }
    }

    static func stationery(_ module: IslandDashboardModule) -> Bool {
        [.calendar, .reminders, .packages, .downloads].contains(module) && CardLayout.override(module) == nil
    }

    @ViewBuilder static func surface(_ module: IslandDashboardModule, fallback: Color) -> some View {
        switch module {
        case .mempool:
            LinearGradient(colors: [color(0x242944), color(0x121626)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .rarePepe: RarePepeCard.surface
        case .calculator:
            LinearGradient(colors: [color(0xf5efe1), color(0xd2c9b8)], startPoint: .top, endPoint: .bottom)
        case .monitor:
            RadialGradient(colors: [color(0x133931), color(0x061a18)], center: .leading, startRadius: 0, endRadius: 215)
            Canvas { context, size in
                var grid = Path()
                for x in stride(from: 5.0, to: size.width, by: 7) {
                    for y in stride(from: 4.0, to: size.height, by: 7) {
                        grid.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                    }
                }
                context.fill(grid, with: .color(.mint.opacity(0.15)))
            }
        case .capture:
            LinearGradient(colors: [color(0x42243a), color(0x231e2c)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .worldClock:
            LinearGradient(colors: [color(0x101737), color(0x363468), color(0x824d63)], startPoint: .top, endPoint: .bottomTrailing)
            Canvas { context, size in
                // The sky repeats every 224 points, the width of a card. Fitting the stars to each
                // width instead would line them up in columns at some sizes.
                let tiles = Int((size.width / 224).rounded(.up))
                for i in 0..<(max(1, tiles) * 56) {
                    let x = CGFloat((i * 97) % 224 + (i / 56) * 224)
                    guard x < size.width else { continue }
                    let seed: Int = i * i * 11 + 7 * i + 3
                    let y = CGFloat(seed % 89)
                    let r: CGFloat = i.isMultiple(of: 6) ? 1.8 : 1
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                                 with: .color(.white.opacity(i.isMultiple(of: 3) ? 0.54 : 0.28)))
                }
            }
        case .calendar:
            VStack(spacing: 0) {
                HeaderBand(color: color(0xc43337))
                color(0xfff8ec)
            }
        case .reminders:
            color(0xf1eafc)
        case .packages:
            color(0xe6c69a)
            Canvas { context, size in
                let y = IslandDashboardModule.headerHeight - 6
                for x in stride(from: -8.0, to: size.width, by: 16) {
                    var stripe = Path()
                    stripe.move(to: CGPoint(x: x, y: y + 3))
                    stripe.addLine(to: CGPoint(x: x + 4, y: y))
                    context.stroke(stripe, with: .color(color(0x99432c)), lineWidth: 3)
                }
            }
        case .habits:
            LinearGradient(colors: [color(0x194e3b), color(0x102f2d)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .convert:
            color(0x164579)
            Canvas { context, size in
                var grid = Path()
                for x in stride(from: 0.0, to: size.width, by: 12) {
                    grid.addRect(CGRect(x: x, y: 0, width: 0.6, height: size.height))
                }
                for y in stride(from: 0.0, to: size.height, by: 12) {
                    grid.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.6))
                }
                context.fill(grid, with: .color(.white.opacity(0.15)))
                for i in 0..<Int(size.width / 5) {
                    let height: CGFloat = i.isMultiple(of: 5) ? 7 : 3
                    let tick = CGRect(x: CGFloat(i * 5), y: size.height - height, width: 1, height: height)
                    context.fill(Path(tick), with: .color(.white.opacity(0.7)))
                }
            }
        case .internet:
            LinearGradient(colors: [color(0x123248), color(0x071521)], startPoint: .top, endPoint: .bottom)
        case .downloads:
            LinearGradient(colors: [color(0x9fd8ff), color(0x559add)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                var tab = Path()
                tab.move(to: .zero)
                tab.addLine(to: CGPoint(x: 111, y: 0))
                tab.addLine(to: CGPoint(x: 127, y: 17))
                tab.addLine(to: CGPoint(x: size.width, y: 17))
                tab.addLine(to: CGPoint(x: size.width, y: 0))
                tab.closeSubpath()
                context.fill(tab, with: .color(color(0x6fb4ef)))
            }
        case .photos:
            LinearGradient(colors: [color(0x6c4237), color(0x33222a)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                for i in 0..<32 {
                    let y = CGFloat(i) * 5
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addCurve(to: CGPoint(x: size.width, y: y - 7),
                                  control1: CGPoint(x: size.width * 0.3, y: y - CGFloat(i % 7)),
                                  control2: CGPoint(x: size.width * 0.6, y: y + CGFloat(i % 4)))
                    context.stroke(line, with: .color(.black.opacity(0.12)), lineWidth: 1)
                }
            }
        case .launch:
            LinearGradient(colors: [color(0x39346c), color(0x211934), color(0x402847)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .blockfall:
            LinearGradient(colors: [color(0x243354), color(0x1d1736)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .life:
            LinearGradient(colors: [color(0x22383a), color(0x101827)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .sweets:
            LinearGradient(colors: [color(0x8c1f4c), color(0x55102f)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .mixer:
            LinearGradient(colors: [color(0x45484c), color(0x26282b)], startPoint: .top, endPoint: .bottom)
        case .radio: PocketRadioCard.surface
        case .paintChips:
            LinearGradient(colors: [color(0xf4f2ee), color(0xd9d6cf)], startPoint: .top, endPoint: .bottom)
        case .rubberStamps:
            LinearGradient(colors: [color(0xf2dfb4), color(0xdcbf85)], startPoint: .top, endPoint: .bottom)
        case .kitchenTimer:
            LinearGradient(colors: [color(0xd9432f), color(0xa3271a)], startPoint: .top, endPoint: .bottom)
        case .golf: color(0x1c5a34)
        case .minefield: color(0x123b57)
        case .beatBox: color(0x2a2826)
        case .diceTray: color(0x4b2a18)
        case .moonDial: color(0x141a33)
        case .honeyRoad: color(0x43204a)
        case .glimmerBay: color(0x0b2145)
        case .stackReader: color(0xc3d2ca)
        case .whitePaper: color(0xdde1e6)
        case .qrMaker: color(0x0f6e63)
        // The next three draw their own picture up to the edges.
        case .lavaLamp: color(0x3a0a2e)
        case .rainWindow: color(0x1c2444)
        case .fishTank: color(0x0f6f9c)
        case .zenGarden: PocketRadioCard.surface.overlay(color(0x0e0703).opacity(0.35))
        case .paint: color(0xc3c6cb)
        case .pixelPad: color(0x2b2358)
        case .spinArt: color(0x14514f)
        case .pocketSynth:
            LinearGradient(colors: [color(0xe9e4d6), color(0xc9c2b0)], startPoint: .top, endPoint: .bottom)
        case .tipSplitter: color(0x8fd3bd)
        case .luckyBall:
            RadialGradient(colors: [color(0xe2553d), color(0x8c1d22)], center: UnitPoint(x: 0.25, y: 0.6), startRadius: 0, endRadius: 190)
        case .fortuneCookie:
            color(0x8f0f1d).overlay { FortuneCookieCard.cloth?.resizable().scaledToFill() }.clipped()
        case .crossword: color(0xe9edf0)
        case .cryptogram: color(0x35432a)
        case .sudoku: color(0xffc83d)
        case .memoryMatch: color(0xffb7a3)
        case .slidingTiles: color(0x145459)
        case .gita: color(0x1d2a4d)
        case .sunClock: color(0x1a64a6) // The card draws its own sky up to the edges.
        case .metronome:
            color(0x8fb4ca).overlay { MetronomeCard.wall?.resizable().scaledToFill() }.clipped()
        case .starMap: color(0x0a1230)
        case .threePeaks: color(0x14613f)
        case .kaleidoscope: color(0x22103a)
        case .musicBox: color(0xa62a52)
        case .artGallery: color(0x15171a) // The painting covers it.
        case .typewriter: color(0xf2b63c)
        // The next five draw their own picture up to the edges.
        case .bubbleWrap: color(0x146489)
        case .newtonsCradle: color(0x0a4344)
        case .fidgetSpinner: color(0xeda51c)
        case .switchPanel: color(0xc4cac5)
        case .worryBeads: color(0x33462f)
        case .pinArt:
            LinearGradient(colors: [color(0x3a4048), color(0x23272d)], startPoint: .top, endPoint: .bottom)
        case .magneticSand: color(0xe9e8e2)
        case .slime:
            RadialGradient(colors: [color(0x6a3aa8), color(0x3b1a6e)], center: UnitPoint(x: 0.35, y: 0.4), startRadius: 0, endRadius: 150)
        default: fallback
        }
    }
}
