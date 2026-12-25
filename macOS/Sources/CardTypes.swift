#if os(macOS)
import AppKit
#endif
import SwiftUI

// The names, sizes and colors that every card needs. The iPhone app compiles this file and the card files it serves,
// so anything tied to the Island, a panel or AppKit belongs elsewhere or inside `#if os(macOS)`.

enum IslandTheme: String, CaseIterable {
    case standard = "Default"
    case vaporwave = "Vaporwave"
    case deepOcean = "Deep Ocean"
    case pine = "Pine"
    case wisteria = "Wisteria"
    case merlot = "Merlot"
    case walnut = "Walnut"
    case verdeAlpi = "Verde Alpi"
    case leather = "Leather"
    case goldLeaf = "Gold Leaf"
    case crushedVelvet = "Crushed Velvet"
    case damascusSteel = "Damascus Steel"
    case abalone = "Abalone"
    case petriDish = "Petri Dish"
    case honey = "Honey"
    case riso = "Riso"
    case departures = "Departures"
    case aqua = "Aqua"
    case classic = "Classic"
    case workbench = "Workbench"
    case pocket = "Pocket"
    case macOS = "macOS"
    case macOSDark = "macOS Dark"

    case custom = "Custom"

    var isMac: Bool { self == .macOS || self == .macOSDark }
    var usesPanelStyle: Bool {
        isMac || self == .pine || self == .wisteria || self == .merlot || self == .honey || [.walnut, .verdeAlpi, .leather, .abalone, .petriDish].contains(self) || hasBusyMaterial || craft != nil
    }
    var hasBusyMaterial: Bool { ModuleTheme(rawValue: rawValue)?.hasBusyMaterial == true }

    func scheme(system: ColorScheme) -> ColorScheme {
        if let craft { return craft.isLight ? .light : .dark }
        return switch self {
        case .macOS: system
        case .wisteria, .honey, .petriDish, .goldLeaf: .light
        default: .dark
        }
    }

    static let key = "IslandTheme"

    var accent: Color? {
        switch self {
        case .standard: nil
        case .vaporwave, .deepOcean, .pine, .wisteria, .merlot, .honey, .walnut, .verdeAlpi, .leather, .goldLeaf, .crushedVelvet, .damascusSteel, .abalone, .petriDish, .riso, .departures, .aqua, .classic, .workbench, .pocket, .macOS, .macOSDark:
            ModuleTheme(rawValue: rawValue).map { Color(nsColor: $0.accent) }
        case .custom: StudioColor.read("StudioAccent",fallback:0x65ffe1)
        }
    }

    var panel: Color {
        if let craft { return craft.footer }
        if usesPanelStyle { return .clear }
        return self == .standard ? IslandColors.footer : .black.opacity(0.30)
    }
}

struct IslandSurface: View {
    let theme: IslandTheme
    let notch: Bool
    var expanded = false
    #if os(macOS)
    var corner = IslandOutline.corner(around: nil)
    #endif
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        if theme.isMac {
            glass
        } else if theme == .custom {
            LinearGradient(colors:[StudioColor.read("StudioStart",fallback:0x13385e),StudioColor.read("StudioEnd",fallback:0x4a275e)],startPoint:.topLeading,endPoint:.bottomTrailing)
        } else if let preset = ModuleTheme(rawValue: theme.rawValue) {
            let colors = ([preset.color] + preset.gradientStops).map { Color(nsColor: $0.appKitColor) }
            if let pattern = preset.patternColor {
                colors[0].overlay {
                    Canvas { context, size in
                        let dot = GraphicsContext.Shading.color(Color(nsColor: pattern))
                        for x in stride(from: CGFloat.zero, to: size.width, by: 7) {
                            for y in stride(from: CGFloat.zero, to: size.height, by: 7) {
                                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: dot)
                            }
                        }
                    }
                }
            } else {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay {
                        if preset.craft?.plainAtRest == true && !expanded {
                            // Plain stock keeps the small resting display readable.
                        } else if preset.usesSlabTexture, let veneer = preset.headerTexture {
                            Canvas { context, size in
                                let image = context.resolve(Image(nsImage: veneer).interpolation(.high))
                                for tile in PremiumTextureGrid.tiles(in: size, imageSize: veneer.size) {
                                    var copy = context
                                    copy.translateBy(x: tile.mirrorX ? tile.rect.maxX : tile.rect.minX,
                                                     y: tile.mirrorY ? tile.rect.maxY : tile.rect.minY)
                                    copy.scaleBy(x: tile.mirrorX ? -1 : 1, y: tile.mirrorY ? -1 : 1)
                                    copy.draw(image, in: CGRect(origin: .zero, size: tile.rect.size))
                                }
                            }.allowsHitTesting(false)
                        } else if let tile = preset.headerTexture {
                            Canvas { context, size in
                                let image = context.resolve(Image(nsImage: tile))
                                let width = tile.size.width, height = tile.size.height
                                // Mirror adjacent rows so motifs meet continuously at tile edges.
                                for row in 0..<Int(ceil(size.height / height)) {
                                    var band = context
                                    let mirrored = !row.isMultiple(of: 2)
                                    band.translateBy(x: 0, y: CGFloat(row + (mirrored ? 1 : 0)) * height)
                                    if mirrored { band.scaleBy(x: 1, y: -1) }
                                    for x in stride(from: CGFloat.zero, to: size.width, by: width) {
                                        band.draw(image, in: CGRect(x: x, y: 0, width: width, height: height))
                                    }
                                }
                            }.allowsHitTesting(false)
                        }
                    }
            }
        } else {
            notch ? Color.black : Color(red: 0.04, green: 0.05, blue: 0.07)
        }
    }

    @ViewBuilder private var glass: some View {
        #if os(macOS)
        if opaque {
            Color(nsColor: .windowBackgroundColor)
        } else {
            MacIslandGlass(outline: IslandOutline(notch: notch, expanded: expanded, corner: corner))
                .allowsHitTesting(false)
        }
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
}

enum IslandColors {
    static let footer = Color(red: 0.06, green: 0.07, blue: 0.09)
    // The bright values suit dark cards; light cards need deeper ones to stay legible.
    static let green = adaptive(light: 0x16873a, dark: 0x40e869)
    static let red = adaptive(light: 0xc9302c, dark: 0xff5959)

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return ModuleBackground.Color(hex: isDark ? dark : light).appKitColor
        })
    }
    static var accent: Color { IslandOptions.accent }
}

enum IslandDashboardModule: String, Codable, CaseIterable, Identifiable {
    case playback = "Playback"
    case battery = "Battery"
    case weather = "Weather"
    case calculator = "Calculator"
    case notepad = "Notepad"
    case worldClock = "World Clock"
    case bitcoin = "BTC Price"
    case mempool = "mempool.space"
    case news = "News"
    case selfieCamera = "Selfie Camera"
    case wordClues = "Word Clues"
    case calendar = "Calendar"
    case monitor = "System Monitor"
    case launch = "Quick Launch"
    case reminders = "Reminders"
    case downloads = "Downloads"
    case stocks = "Stock Watchlist"
    case packages = "Package Tracker"
    case convert = "Unit Converter"
    case capture = "Quick Capture"
    case habits = "Habit Tracker"
    case photos = "Photo Frame"
    case internet = "Internet Monitor"
    case life = "Game of Life"
    case blockfall = "Blockfall"
    case sahur = "Tung Tung Tung Sahur"
    case rarePepe = "Rare Pepe of the Day"
    case sweets = "Boiled Sweets"
    case mixer = "Sound Mixer"
    case radio = "Pocket Radio"
    case paintChips = "Paint Chips"
    case rubberStamps = "Rubber Stamps"
    case kitchenTimer = "Kitchen Timer"
    case golf = "Pocket Golf"
    case minefield = "Minefield"
    case beatBox = "Beat Box"
    case diceTray = "Dice Tray"
    case moonDial = "Moon Dial"
    case honeyRoad = "The Honey Road"
    case glimmerBay = "Glimmer Bay"
    case stackReader = "Stack Reader"
    case qrMaker = "QR Maker"

    static let defaults: [Self] = [.playback, .battery, .weather]
    static let paused: Set<Self> = [.wordClues, .packages, .habits]
    static let available = allCases.filter { !paused.contains($0) }

    // Keep both paused and user-hidden cards in their saved slots during dashboard edits.
    static func storedOrder(_ active: [Self], previous: [Self]) -> [Self] {
        var result = active.filter { !paused.contains($0) }
        let moving = Set(result)
        for (index, card) in previous.enumerated() where !moving.contains(card) {
            result.insert(card, at: min(index, result.count))
        }
        return result
    }
    static let preference = "IslandDashboardModules"
    var id: Self { self }
    static let columns = 3
    static let cardSpacing: CGFloat = 10
    static let dashboardInset: CGFloat = 10
    static let cardRadius: CGFloat = 16
    static let gripInset: CGFloat = 10
    static let gripSize: CGFloat = 10
    static let headerHeight = 2 * gripInset + gripSize
    static let footerHeight: CGFloat = 42
    static let cardHeight: CGFloat = 140
    static func gridHeight(rows: Int) -> CGFloat {
        CGFloat(rows) * cardHeight + CGFloat(rows - 1) * cardSpacing
    }

    static func destination(from index: Int, count: Int, translation: CGSize, cardWidth: CGFloat = IslandWidth.medium.card) -> Int {
        let column = min(CGFloat(columns - 1), max(0, CGFloat(index % columns)
            + (translation.width / (cardWidth + cardSpacing)).rounded()))
        let row = min(CGFloat((count - 1) / columns), max(0, CGFloat(index / columns)
            + (translation.height / (cardHeight + cardSpacing)).rounded()))
        return min(count - 1, Int(row) * columns + Int(column))
    }

    static func moving(_ modules: [Self], from index: Int, to destination: Int) -> [Self] {
        guard modules.indices.contains(index), modules.indices.contains(destination), index != destination
        else { return modules }
        var reordered = modules
        let module = reordered.remove(at: index)
        reordered.insert(module, at: destination)
        return reordered
    }

    static func restored(from value: [String]?) -> [Self] {
        guard let value else { return defaults }
        var seen = Set<Self>()
        return value.compactMap { $0 == "Stocks" ? .bitcoin : $0 == "Stock Watchlist" ? .stocks : Self(rawValue:$0) }
            .filter { seen.insert($0).inserted }
    }

    static func slots(from value: [String]?, count: Int = columns) -> [Self] {
        let saved = restored(from: value).filter(available.contains)
        return Array((saved + available.filter { !saved.contains($0) }).prefix(count))
    }

    static func preservingHiddenSlots(visible: [Self], stored: [Self], startingAt start: Int = 0) -> [Self] {
        let range = start..<(start + visible.count)
        guard range.lowerBound >= 0, range.upperBound <= stored.count else { return stored }
        let hidden = stored.prefix(start) + stored.suffix(from: range.upperBound)
        let displaced = stored[range].filter { !visible.contains($0) }
        let unused = (displaced + available).filter { !visible.contains($0) && !hidden.contains($0) }
        var replacements = unused.makeIterator()
        var selection = stored
        selection.replaceSubrange(range, with: visible)
        for index in selection.indices where !range.contains(index) && visible.contains(selection[index]) {
            if let replacement = replacements.next() { selection[index] = replacement }
        }
        return selection
    }

    static func replacing(_ modules: [Self], at index: Int, with module: Self) -> [Self] {
        guard modules.indices.contains(index) else { return modules }
        var updated = modules
        if let existing = updated.firstIndex(of: module) {
            updated.swapAt(index, existing)
        } else {
            updated[index] = module
        }
        return updated
    }
}

enum IslandWidth: String, CaseIterable {
    case small = "Small", medium = "Medium", large = "Large"
    enum Mode: String {
        case collapsed = "IslandCollapsedWidth"
        case expanded = "IslandExpandedWidth"
    }

    static func saved(_ mode: Mode, in defaults: UserDefaults = .standard) -> Self {
        // Leave the previous shared preference untouched for either mode without an override.
        let value = defaults.string(forKey: mode.rawValue) ?? defaults.string(forKey: "IslandWidth")
        return Self(rawValue: value ?? "") ?? .medium
    }

    var card: CGFloat {
        switch self {
        case .small: 194
        case .medium: 224
        case .large: 280
        }
    }
    var grid: CGFloat {
        let count = CGFloat(IslandDashboardModule.columns)
        return count * card + (count - 1) * IslandDashboardModule.cardSpacing
    }
}

// A single vector shape moves with the header during animated card reordering.
struct IslandGripDots: Shape {
    func path(in rect: CGRect) -> Path {
        let diameter = min(rect.width, rect.height) / 4
        var path = Path()
        for row in 0..<3 {
            for column in 0..<3 {
                let x = rect.minX + CGFloat(column) * (rect.width - diameter) / 2
                let y = rect.minY + CGFloat(row) * (rect.height - diameter) / 2
                path.addEllipse(in: CGRect(x: x, y: y, width: diameter, height: diameter))
            }
        }
        return path
    }
}

enum IslandOptions {
    nonisolated static func color(_ name: String) -> Color {
        switch name {
        case "Mint": .mint
        case "Blue": .blue
        case "Pink": .pink
        case "Purple": .purple
        default: .orange
        }
    }
    nonisolated static var accent: Color { color(UserDefaults.standard.string(forKey: "IslandAccent") ?? "") }
}

/// The accent in force where a view is drawn, including a card's own surface.
private struct IslandAccentKey: EnvironmentKey {
    static var defaultValue: Color { IslandColors.accent }
}

private struct MacAccentKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    var islandAccent: Color {
        get { self[IslandAccentKey.self] }
        set { self[IslandAccentKey.self] = newValue }
    }
    var macAccent: Color? {
        get { self[MacAccentKey.self] }
        set { self[MacAccentKey.self] = newValue }
    }
}
