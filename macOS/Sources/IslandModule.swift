import AppKit
import SwiftUI
import QuartzCore
import IOKit
import IOKit.ps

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
    case honey = "Honey"
    case departures = "Departures"
    case aqua = "Aqua"
    case macOS = "macOS"
    case macOSDark = "macOS Dark"

    case custom = "Custom"

    var isMac: Bool { self == .macOS || self == .macOSDark }
    var usesPanelStyle: Bool {
        isMac || self == .pine || self == .wisteria || self == .merlot || self == .honey || [.walnut, .verdeAlpi, .leather].contains(self) || hasBusyMaterial || craft != nil
    }
    func usesRestPlate(for style: IslandRestStyle) -> Bool {
        self == .goldLeaf && style != .clock && style != .calendar
    }
    var hasBusyMaterial: Bool { ModuleTheme(rawValue: rawValue)?.hasBusyMaterial == true }

    func scheme(system: ColorScheme) -> ColorScheme {
        if let craft { return craft == .aqua ? .light : .dark }
        return switch self {
        case .macOS: system
        case .wisteria, .honey, .goldLeaf: .light
        default: .dark
        }
    }

    static let key = "IslandTheme"

    var accent: Color? {
        switch self {
        case .standard: nil
        case .vaporwave, .deepOcean, .pine, .wisteria, .merlot, .honey, .walnut, .verdeAlpi, .leather, .goldLeaf, .crushedVelvet, .damascusSteel, .departures, .aqua, .macOS, .macOSDark:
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
    var corner = IslandOutline.corner(around: nil)
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        if theme.isMac {
            if opaque {
                Color(nsColor: .windowBackgroundColor)
            } else {
                MacIslandGlass(outline: IslandOutline(notch: notch, expanded: expanded, corner: corner))
                    .allowsHitTesting(false)
            }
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
                        if preset.craft == .aqua && !expanded {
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
                        }
                    }
            }
        } else {
            notch ? Color.black : Color(red: 0.04, green: 0.05, blue: 0.07)
        }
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

struct IslandBattery: Identifiable, Equatable {
    let id: String
    let name: String
    let icon: String
    let percent: Int
    let charging: Bool
    var minutes: Int? = nil

    var cardName: String {
        let prefix = "Magic "
        guard name.hasPrefix(prefix), name.count > prefix.count else { return name }
        return String(name.dropFirst(prefix.count))
    }

    var accent: Color {
        percent <= 20 && !charging ? .red : IslandColors.green
    }

    static func read() -> [IslandBattery] {
        var readings: [IslandBattery] = []
        let accessoryCharging = IslandAccessoryPower.readChargingStates()
        for serviceClass in ["AppleDeviceManagementHIDEventService", "AppleBluetoothHIDMouse",
                             "AppleBluetoothHIDKeyboard", "AppleBluetoothHIDTrackpad"] {
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(serviceClass), &iterator)
                    == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(iterator) }
            while case let service = IOIteratorNext(iterator), service != 0 {
                defer { IOObjectRelease(service) }
                func property(_ key: String) -> Any? {
                    IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
                        .takeRetainedValue()
                }
                guard let percent = (property("BatteryPercent") as? NSNumber)?.intValue,
                      (0...100).contains(percent), let name = property("Product") as? String, !name.isEmpty,
                      !readings.contains(where: { $0.id == name }) else { continue }
                let vendor = (property("VendorID") as? NSNumber)?.intValue
                let product = (property("ProductID") as? NSNumber)?.intValue
                let usagePage = (property("PrimaryUsagePage") as? NSNumber)?.intValue
                let usage = (property("PrimaryUsage") as? NSNumber)?.intValue
                let appleMouse = vendor == 0x004c && product == 0x0269
                let icon: String
                if appleMouse || serviceClass == "AppleBluetoothHIDMouse" || (usagePage == 1 && usage == 2)
                    || name.localizedCaseInsensitiveContains("mouse") {
                    icon = "computermouse"
                } else if name.localizedCaseInsensitiveContains("keyboard") {
                    icon = "keyboard"
                } else if name.localizedCaseInsensitiveContains("trackpad") {
                    icon = "rectangle"
                } else if name.localizedCaseInsensitiveContains("headphone") || name.localizedCaseInsensitiveContains("airpods") {
                    icon = "headphones"
                } else if usagePage == 1 && (usage == 4 || usage == 5) {
                    icon = "gamecontroller"
                } else {
                    icon = "battery.100"
                }
                let reportedCharging = ["BatteryCharging", "IsCharging", kIOPSIsChargingKey]
                    .compactMap { (property($0) as? NSNumber)?.boolValue }.first
                let charging = accessoryCharging[name] ?? reportedCharging ?? false
                readings.append(IslandBattery(id: name, name: appleMouse && name == "Master Controller" ? "Magic Mouse" : name,
                                              icon: icon, percent: percent, charging: charging))
            }
        }
        if let internalBattery = internalBattery() { readings.append(internalBattery) }
        return readings.sorted { $0.percent == $1.percent ? $0.name < $1.name : $0.percent < $1.percent }
    }

    static func internalBattery() -> IslandBattery? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(snapshot, source)?
                .takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let capacity = details[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = details[kIOPSMaxCapacityKey] as? Int,
                  maximum > 0 else { continue }
            return IslandBattery(id: "internal", name: "Mac battery", icon: "laptopcomputer", percent: min(100, max(0, Int((100 * Double(capacity) / Double(maximum)).rounded()))),
                           charging: details[kIOPSIsChargingKey] as? Bool ?? false,
                           minutes: details[(details[kIOPSIsChargingKey] as? Bool == true ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey)] as? Int)
        }
        return nil
    }
}

enum IslandAccessoryPower {
    static func readChargingStates() -> [String: Bool] {
        let command = Process()
        let output = Pipe()
        command.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        command.arguments = ["-g", "accps"]
        command.environment = ["LC_ALL": "C"]
        command.standardOutput = output
        command.standardError = FileHandle.nullDevice
        do { try command.run() } catch { return [:] }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        command.waitUntilExit()
        guard command.terminationStatus == 0 else { return [:] }
        return chargingStates(from: String(decoding: data, as: UTF8.self))
    }

    static func chargingStates(from output: String) -> [String: Bool] {
        var states: [String: Bool] = [:]
        for line in output.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ";", maxSplits: 1)
            guard parts.count == 2, let id = parts[0].range(of: " (id=", options: .backwards) else { continue }
            let item = parts[0][..<id.lowerBound].trimmingCharacters(in: .whitespaces)
            guard item.hasPrefix("-") else { continue }
            let name = item.dropFirst().trimmingCharacters(in: .whitespaces)
            switch parts[1].trimmingCharacters(in: .whitespaces) {
            case "charging present: true": states[name] = true
            case "charging present: false": states[name] = false
            default: break
            }
        }
        return states
    }
}

enum IslandPage: String, CaseIterable, Identifiable {
    case status = "Home"
    case tray = "Tray"
    case clipboard = "Clipboard"
    case camera = "Selfie Camera"
    case focus = "Focus"
    case playback = "Playback"

    static let tabs: [Self] = [.status, .tray, .clipboard, .camera]

    static func preferred(in defaults: UserDefaults = .standard) -> Self {
        guard defaults.bool(forKey: "IslandRememberTab"),
              let page = Self(rawValue: defaults.string(forKey: "IslandLastTab") ?? ""),
              tabs.contains(page) else { return .status }
        return page
    }

    func nextTab(forward: Bool) -> Self {
        guard let index = Self.tabs.firstIndex(of: self) else { return .status }
        let offset = forward ? 1 : -1
        return Self.tabs[(index + offset + Self.tabs.count) % Self.tabs.count]
    }

    var id: Self { self }

    var icon: String {
        switch self {
        case .status: "house"
        case .tray: "tray"
        case .clipboard: "list.clipboard"
        case .camera: "camera"
        case .focus: "timer"
        case .playback: "music.note"
        }
    }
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
    case browser = "Web Browser"
    case lavaLamp = "Lava Lamp"
    case zenGarden = "Zen Garden"
    case rainWindow = "Rain Window"
    case fishTank = "Fish Tank"
    case paint = "Paint"
    case pixelPad = "Pixel Pad"
    case spinArt = "Spin Art"
    case pocketSynth = "Pocket Synth"
    case tipSplitter = "Tip Splitter"
    case luckyBall = "Lucky 8 Ball"
    case fortuneCookie = "Fortune Cookie"
    case whitePaper = "Bitcoin Whitepaper"
    case crossword = "Mini Crossword"
    case cryptogram = "Cryptogram"
    case sudoku = "Mini Sudoku"
    case memoryMatch = "Memory Match"
    case slidingTiles = "Sliding Tiles"
    case gita = "Bhagavad Gita"
    case sunClock = "Sun Clock"
    case metronome = "Metronome"
    case starMap = "Star Map"
    case threePeaks = "Three Peaks"
    case kaleidoscope = "Kaleidoscope"
    case musicBox = "Music Box"
    case artGallery = "Art Gallery"
    case typewriter = "Typewriter"
    case bubbleWrap = "Bubble Wrap"
    case newtonsCradle = "Newton's Cradle"
    case fidgetSpinner = "Fidget Spinner"
    case switchPanel = "Switch Panel"
    case pinArt = "Pin Art"
    case worryBeads = "Worry Beads"
    case magneticSand = "Magnetic Sand"
    case slime = "Slime"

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

@MainActor
final class IslandModuleState: ObservableObject {
    let life = LifeSession()
    let blocks = BlockSession()
    let sweets = SweetSession()
    let golf = GolfSession()
    let mines = MineSession()
    let dice = DiceSession()
    let trail = TrailSession()
    let bay = BaySession()
    @Published var expanded = false
    @Published fileprivate var expandedContentSize: CGSize = .zero
    @Published fileprivate var notch = false
    @Published fileprivate var notchContentInset: CGFloat = 0
    @Published fileprivate var cameraHousingWidth: CGFloat = 0
    @Published fileprivate var presented = false
    @Published fileprivate var pinned = false
    @Published fileprivate var dropConfirmation: String?
    @Published private(set) var pausedUntil: Date?
    private var wasPlaying = false

    func atRest(playing: Bool) -> Bool {
        !expanded && !dropTargeted && dropConfirmation == nil && !finished && end == nil
            && !playing && !compactRetainsPlayback
    }

    func compactWidth(track: IslandPlayback.Track?, notice: LiveNotice?) -> CGFloat {
        let base = collapsedWidth.compact
        let text: String
        let padding: CGFloat
        if dropTargeted || dropConfirmation != nil {
            text = dropTargeted ? "Add to Tray" : dropConfirmation ?? ""
            padding = 106
        } else if let notice {
            if notice.level != nil { return max(base, 210) }
            text = notice.text
            padding = notice.meeting == nil ? 64 : 110
        } else if finished || end != nil {
            // Stable digit widths keep the panel still between timer ticks.
            text = finished ? "Focus complete" : (resting ? "Break 00:00" : "00:00")
            padding = 116
        } else if let track, track.playing || compactRetainsPlayback {
            text = track.compactTitle
            padding = 104
        } else {
            return base
        }
        let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        let measured = (String(text.prefix(80)) as NSString).size(withAttributes: [.font: font]).width
        return min(base + 88, max(base, ceil((measured + padding) / 2) * 2))
    }

    var compactRetainsPlayback: Bool { pausedUntil.map { now < $0 } ?? false }

    func observePlayback(isPlaying: Bool, hasTrack: Bool, at date: Date = Date()) {
        if isPlaying || !hasTrack {
            if pausedUntil != nil { pausedUntil = nil }
        } else if wasPlaying {
            pausedUntil = date.addingTimeInterval(2.5)
        }
        wasPlaying = isPlaying
    }
    @Published fileprivate var dropTargeted = false
    @Published fileprivate var page = IslandPage.status
    @Published fileprivate var files: [FileLink] = []
    @Published fileprivate var batteries: [IslandBattery] = []
    private var hasBatterySnapshot = false

    func needsInitialBattery(style: IslandRestStyle, playing: Bool) -> Bool {
        style == .battery && !hasBatterySnapshot && atRest(playing: playing)
    }

    func applyBatterySnapshot(_ readings: [IslandBattery]) {
        hasBatterySnapshot = true
        if readings != batteries { batteries = readings }
    }
    @Published fileprivate var dashboardSelection = IslandOptions.cards
    @Published var calculator = IslandCalculator()
    // Keep the saved preference available for when the picker returns.
    fileprivate let expandedWidth = IslandWidth.medium
    @Published fileprivate var collapsedWidth = IslandWidth.saved(.collapsed)
    @Published fileprivate var dashboardRows = IslandModuleController.rows()
    @Published fileprivate var dashboardGroup = IslandOptions.initialGroup {
        didSet { UserDefaults.standard.set(dashboardGroup, forKey: "IslandGroup") }
    }
    @Published fileprivate var swipeForward: Bool?
    @Published var wide = CardLayout.savedWide
    @Published var doubled = CardLayout.savedDoubled
    private var pages: [[IslandDashboardModule]] {
        CardLayout.pages(dashboardSelection, rows: dashboardRows, wide: wide, doubled: doubled)
    }
    /// The page on show grows to two rows for a double-size card, whatever the row setting.
    fileprivate var pageRows: Int { CardLayout.rows(dashboardModules, rows: dashboardRows, doubled: doubled) }
    fileprivate var magnifiesCards: Bool { expanded && page == .status && dashboardModules.contains(where: doubled.contains) }
    fileprivate var dashboardGroupCount: Int { pages.count }
    fileprivate var dashboardGroupStart: Int { pages.prefix(min(dashboardGroup,pages.count - 1)).reduce(0){ $0 + $1.count } }
    fileprivate var dashboardModules: [IslandDashboardModule] { pages[min(dashboardGroup,pages.count - 1)] }
    /// The card being dragged, and the page that opens if it stays where it is.
    @Published fileprivate var carry: IslandCardCarry?
    @Published fileprivate var carryTarget: Int?
    /// The card being dragged, once it has left the page it came from.
    fileprivate var carriedAway: IslandDashboardModule? {
        carry.flatMap { $0.order == dashboardSelection ? nil : $0.card }
    }
    fileprivate func cardCenter(_ card: IslandDashboardModule) -> CGPoint? {
        let modules = dashboardModules
        guard let index = modules.firstIndex(of: card) else { return nil }
        return CardLayout.places(modules, rows: dashboardRows, wide: wide, doubled: doubled)?[index].center
    }
    /// How far a card is held from its place on the page now on show, given how far the pointer has moved.
    fileprivate func dragTranslation(_ delta: CGSize, of card: IslandDashboardModule) -> CGSize {
        guard let carry, carry.card == card, let center = cardCenter(card) else { return delta }
        let column: CGFloat = expandedWidth.card + IslandDashboardModule.cardSpacing
        let row: CGFloat = IslandDashboardModule.cardHeight + IslandDashboardModule.cardSpacing
        return CGSize(width: delta.width + (carry.center.x - center.x) * column,
                      height: delta.height + (carry.center.y - center.y) * row)
    }
    func locateCard(_ index:Int) {
        var start = 0
        for (page,cards) in pages.enumerated() {
            start += cards.count
            if index < start { dashboardGroup = page; return }
        }
        dashboardGroup = pages.count - 1
    }
    fileprivate var dashboardHorizontalInset: CGFloat {
        // The expanded Notch gutter accounts for the rest of the shoulder width.
        notch ? IslandDashboardModule.cardSpacing + IslandPlacement.notchShoulderWidth
              : IslandDashboardModule.dashboardInset
    }
    fileprivate var dashboardContentWidth: CGFloat {
        expandedWidth.grid + 2 * dashboardHorizontalInset
    }
    fileprivate var dashboardContentHeight: CGFloat {
        IslandDashboardModule.gridHeight(rows: pageRows)
            + 2 * IslandDashboardModule.dashboardInset
    }
    @Published var now = Date()
    @Published private(set) var end: Date?
    @Published private(set) var finished = false
    @Published private(set) var pomodoro = false
    @Published private(set) var resting = false
    func startPomodoro(at date:Date=Date()) {
        start(minutes:25,at:date)
        pomodoro=true
    }
    private var focusDuration: TimeInterval = 0
    private var completionUntil: Date?

    var remaining: String {
        let seconds = max(0, Int(ceil(end?.timeIntervalSince(now) ?? 0)))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var focusProgress: Double {
        guard let end, focusDuration > 0 else { return finished ? 1 : 0 }
        return min(1, max(0, 1 - end.timeIntervalSince(now) / focusDuration))
    }

    func start(minutes: Int, at date: Date = Date()) {
        guard minutes > 0 else { return }
        pomodoro=false
        resting=false
        now = date
        finished = false
        completionUntil = nil
        focusDuration = Double(minutes) * 60
        end = date.addingTimeInterval(focusDuration)
    }

    func reset() {
        pomodoro=false
        resting=false
        end = nil
        finished = false
        completionUntil = nil
    }

    func tick(at date: Date = Date()) {
        now = date
        if let end, date >= end {
            if pomodoro && !resting {
                resting=true
                focusDuration=300
                self.end=end.addingTimeInterval(300)
                if self.end! > date { return }
            }
            self.end = nil
            finished = true
            completionUntil = date.addingTimeInterval(3)
        } else if let completionUntil, date >= completionUntil {
            reset()
        }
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

    var compact: CGFloat {
        switch self {
        case .small: 178
        case .medium: DesktopModule.dynamicIslandFrame.width
        case .large: 270
        }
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

enum IslandDisplayMode: String, CaseIterable {
    case automatic = "Automatic", island = "Island", notch = "Notch"
    static let key = "IslandDisplayMode"

    static func saved(in defaults: UserDefaults = .standard) -> Self {
        if let value = defaults.string(forKey: key), let mode = Self(rawValue: value) { return mode }
        if let legacy = defaults.object(forKey: "IslandUsesNotch") as? Bool { return legacy ? .notch : .island }
        return .automatic
    }

    func usesNotch(on display: IslandDisplay) -> Bool {
        switch self {
        case .automatic: display.safeTop > 0 && !display.systemIsland
        case .notch: true
        case .island: false
        }
    }
}

struct IslandDisplay: Equatable {
    let safeTop: CGFloat
    let systemIsland: Bool
    let clearance: CGFloat
    let cameraHousingWidth: CGFloat

    // The top safe inset alone doesn't identify the camera housing.
    // https://support.apple.com/en-ge/108052
    private static let systemIslandModels: Set<String> = ["Mac17,10", "Mac17,11", "Mac17,12", "Mac17,13"]
    private static let model: String = {
        var length = 0
        guard sysctlbyname("hw.model", nil, &length, nil, 0) == 0, length > 0 else { return "" }
        var bytes = [CChar](repeating: 0, count: length)
        guard sysctlbyname("hw.model", &bytes, &length, nil, 0) == 0 else { return "" }
        return String(cString: bytes)
    }()

    init(safeTop: CGFloat, menuHeight: CGFloat, builtIn: Bool, model: String, measuredCameraWidth: CGFloat? = nil) {
        self.safeTop = safeTop
        systemIsland = builtIn && Self.systemIslandModels.contains(model)
        // Retain clearance even if the user auto-hides the menu bar.
        clearance = systemIsland ? max(40, safeTop, menuHeight) : safeTop
        // The gap between the two unobscured top areas is the physical
        // camera housing, expressed in the current display's logical points.
        // Use a proportional fallback if the OS reports only a safe inset.
        if safeTop > 0 && !systemIsland {
            cameraHousingWidth = measuredCameraWidth.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? safeTop * 5.2
        } else {
            cameraHousingWidth = 0
        }
    }

    static func measuredCameraWidth(left: CGRect?, right: CGRect?, screenWidth: CGFloat) -> CGFloat? {
        guard let left, let right, !left.isEmpty, !right.isEmpty else { return nil }
        let gap = right.minX - left.maxX
        return gap.isFinite && gap > 0 && gap < screenWidth ? gap : nil
    }

    @MainActor init(_ screen: NSScreen) {
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        self.init(safeTop: screen.safeAreaInsets.top, menuHeight: screen.frame.maxY - screen.visibleFrame.maxY,
                  builtIn: id.map { CGDisplayIsBuiltin($0.uint32Value) != 0 } ?? false, model: Self.model,
                  measuredCameraWidth: Self.measuredCameraWidth(left: screen.auxiliaryTopLeftArea,
                    right: screen.auxiliaryTopRightArea, screenWidth: screen.frame.width))
    }
}

enum IslandPlacement {
    static let edgeInset: CGFloat = 1
    static let notchShoulderWidth: CGFloat = 9
    static let compactNotchShoulderWidth: CGFloat = 14
    static let expandedNotchGutter: CGFloat = 13
    static let detachedCameraGap: CGFloat = 10

    static func compactWidth(preferred: IslandWidth, content: CGFloat, cameraWidth: CGFloat, notch: Bool) -> CGFloat {
        guard cameraWidth > 0, cameraWidth.isFinite else { return content }
        let preferenceOffset = preferred.compact - IslandWidth.medium.compact
        let contentExtra = max(0, content - preferred.compact)
        if notch {
            // Show a generous themed shoulder on each side of the black
            // camera housing, while retaining the Small/Medium/Large choices.
            let target = cameraWidth * 1.55 + 2 * compactNotchShoulderWidth + preferenceOffset
            let minimum = cameraWidth + 2 * (compactNotchShoulderWidth + 20)
            return max(content, max(target, minimum) + contentExtra)
        }
        return max(content, cameraWidth * 1.24 + preferenceOffset + contentExtra)
    }

    static func settled(from start: CGPoint, to end: CGPoint) -> Bool {
        hypot(end.x - start.x, end.y - start.y) <= 5
    }

    static func contentSize(in frame: CGRect, cameraInset: CGFloat, notch: Bool) -> CGSize {
        let horizontal = 2 * (edgeInset + (notch ? expandedNotchGutter : 0))
        let vertical = edgeInset + (notch ? cameraInset : edgeInset)
        return CGSize(width: max(0, frame.width - horizontal), height: max(0, frame.height - vertical))
    }

    static func frame(for size: CGSize, in screen: CGRect, scale: CGFloat, cameraInset: CGFloat,
                      notch: Bool = false) -> CGRect {
        let gap = cameraInset > 0 ? max(detachedCameraGap, 10 / scale) : 10 / scale
        let top = notch ? screen.maxY : screen.maxY - cameraInset - gap + edgeInset
        let width = min(size.width + 2 * edgeInset, screen.width)
        let height = min(size.height + edgeInset + (notch ? cameraInset : edgeInset), top - screen.minY)
        let x = ((screen.midX - width / 2) * scale).rounded() / scale
        return CGRect(x: x, y: top - height, width: width, height: height)
    }
}

struct IslandOutline: Shape {
    let notch: Bool
    var expansion: CGFloat
    /// The expanded radius. The collapsed shape keeps its own.
    var corner: CGFloat

    /// Follows the theme's cards, so the border between them stays even around each corner.
    static func corner(around craft: ThemeCraft?) -> CGFloat {
        (craft?.cardRadius ?? IslandDashboardModule.cardRadius) + IslandDashboardModule.dashboardInset
    }

    init(notch: Bool, expanded: Bool, corner: CGFloat = IslandOutline.corner(around: nil)) {
        self.notch = notch
        self.expansion = expanded ? 1 : 0
        self.corner = corner
    }

    var animatableData: CGFloat {
        get { expansion }
        set { expansion = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let compact: CGFloat = notch ? 17 : 20
        let current = compact + (corner - compact) * expansion
        guard notch else {
            return RoundedRectangle(cornerRadius: current, style: .continuous).path(in: rect)
        }
        let expandedShoulder = IslandPlacement.notchShoulderWidth + IslandPlacement.expandedNotchGutter
        let compactShoulder = IslandPlacement.compactNotchShoulderWidth
        let shoulder = min(compactShoulder + expansion * (expandedShoulder - compactShoulder),
                           rect.height / 4, rect.width / 6)
        let radius = min(current, rect.height / 2, (rect.width - 2 * shoulder) / 2)
        let left = rect.minX + shoulder
        let right = rect.maxX - shoulder
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: right, y: rect.minY + shoulder),
                          control: CGPoint(x: right, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: right, y: rect.maxY),
                    tangent2End: CGPoint(x: left, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: left, y: rect.maxY),
                    tangent2End: CGPoint(x: left, y: rect.minY + shoulder), radius: radius)
        path.addLine(to: CGPoint(x: left, y: rect.minY + shoulder))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY),
                          control: CGPoint(x: left, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

private struct IslandPageMotion: ViewModifier, Animatable {
    @ObservedObject var state: IslandModuleState
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let forward = state.swipeForward
        let offset = progress * (forward == false ? -1 : 1)
        let distance = abs(progress)
        return content.visualEffect { view, geometry in
            view.offset(x: forward == nil ? 0 : geometry.size.width * offset,
                        y: forward == nil ? 5 * distance : 0)
                .opacity(forward == nil ? 1 - distance : 1)
        }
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

private struct IslandModuleView: View {
    @Environment(\.colorScheme) private var systemScheme
    @ObservedObject var state: IslandModuleState
    let clipboard: IslandClipboard
    @ObservedObject var playback: IslandPlayback
    @ObservedObject var weather: IslandWeather
    @ObservedObject var bitcoin: IslandBitcoin
    @ObservedObject var news: IslandNews
    let selfie: IslandSelfieCamera
    @AppStorage(IslandRestStyle.key) private var restStyle = IslandRestStyle.calendar
    @State private var hovering: IslandDashboardModule?
    @State private var photoHovered = false
    @State private var playbackPageHovered = false
    @State private var playbackInteraction = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    private var cassetteAtRest: Bool {
        let hovered = state.page == .playback ? playbackPageHovered : hovering == .playback
        return cassetteMode && !hovered && !playbackInteraction && chooser != .playback &&
            !nativeCardDragging && !voiceOver && !NSApp.isFullKeyboardAccessEnabled
    }
    @AppStorage("IslandOpacity") private var opacity = 1.0
    @AppStorage(PlaybackCassette.preference) private var cassetteMode = false
    @AppStorage("IslandMotion") private var motion = true
    @AppStorage("IslandAccent") private var accentName = "Orange"
    @AppStorage(IslandTheme.key) private var selectedTheme = IslandTheme.standard
    @ObservedObject private var live = IslandLive.shared
    @ObservedObject private var readability = Readability.shared
    @AppStorage("ShowTransfer") private var showTransfer=true
    @AppStorage("StudioGlass") private var glass = 1.0
    private var theme:IslandTheme { StudioSettings.effective(selectedTheme,at:state.now) }
    // On a MacBook with a fixed camera housing, Island mode is a separate
    // black pill at rest. Notch mode carries the selected theme around it.
    private var detachedCameraRest: Bool {
        state.cameraHousingWidth > 0 && !state.notch && !state.expanded
    }
    private var surfaceScheme: ColorScheme {
        detachedCameraRest ? .dark : theme.scheme(system: systemScheme)
    }
    @State private var compactHovered=false
    private var highlight: Color { theme.accent ?? IslandOptions.color(accentName) }
    let paste: (IslandClipboard.Clip) -> Bool
    let jump: (Int) -> Void
    @State private var chooser: IslandDashboardModule?
    @Namespace private var artworkMotion
    @State private var cardDrag: CardDrag?
    @State private var nativeCardDragging = false

    private struct CardDrag {
        let module: IslandDashboardModule
        let translation: CGSize
    }
    let keepOpen: () -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    private var reduceMotion: Bool { systemReduced || !motion }
    let compactWidthChanged: () -> Void
    let playSahur: (String) -> Void
    let openCompact: () -> Void
    let toggle: () -> Void
    let togglePin: () -> Void
    let interactionChanged: (Bool) -> Void
    let select: (IslandPage) -> Void
    let changeModules: ([IslandDashboardModule]) -> Void
    let toggleDoubleSize: (IslandDashboardModule) -> Void
    let moveCard: (IslandDashboardModule, _ page: Int) -> Void
    let carryCard: (IslandDashboardModule) -> Void
    let dropCard: (IslandDashboardModule, CGSize?) -> Void
    let removeFile: (FileLink) -> Void

    private var islandContents: some View {
        Group {
            if state.expanded {
                GeometryReader { geometry in
                    let footerHeight = IslandDashboardModule.footerHeight
                    VStack(spacing: 0) {
                        ZStack {
                            expandedPage
                                .frame(width: geometry.size.width, height: max(0, geometry.size.height - footerHeight))
                                .id(state.page)
                                .transition(pageTransition)
                        }
                        .clipped()
                        navigation.frame(width: geometry.size.width, height: footerHeight)
                    }
                }
                // Reveal the settled layout as AppKit grows the window. Intermediate
                // bounds would briefly force the dashboard into a scroll view.
                .frame(width: state.expandedContentSize.width, height: state.expandedContentSize.height)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                .clipped()
                .transition(reduceMotion ? .identity : .asymmetric(
                    insertion: .opacity.animation(.easeOut(duration: 0.15).delay(0.12)),
                    removal: .opacity.animation(.easeOut(duration: 0.09))))
            } else {
                compactPill
                    .transition(reduceMotion ? .identity : .opacity.animation(.easeOut(duration: 0.10)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, state.notchContentInset)
        .padding(.horizontal, state.notch && state.expanded ? IslandPlacement.expandedNotchGutter : 0)
    }

    /// Notices, drops, the focus timer and plain tracks use the theme's own ink, so they stay on the material.
    private var showsRestPlate: Bool {
        let resting: Bool = !state.expanded && !detachedCameraRest && live.notice == nil
            && !state.dropTargeted && state.dropConfirmation == nil && !state.finished && state.end == nil
        guard resting else { return false }
        let style = StudioSettings.rotated(restStyle, at: state.now)
        return theme.usesRestPlate(for: showsCompactTrack ? (showsTrackSound(style) ? .spectrum : .clock) : style)
    }

    /// Whether a playing track shows the bright sound display instead of the plain waveform.
    private func showsTrackSound(_ style: IslandRestStyle) -> Bool {
        style.usesAudio || (!playback.canControl && playback.showsSpectrum)
    }

    @ViewBuilder private var islandBackground: some View {
        if detachedCameraRest {
            Color.black
        } else {
            IslandSurface(theme: theme, notch: state.notch, expanded: state.expanded, corner: outline.corner)
                .overlay {
                    // A subdued Vaporwave surface distinguishes the
                    // floating dashboard from the top-attached notch.
                    if state.cameraHousingWidth > 0 && !state.notch && state.expanded && theme == .vaporwave {
                        Color.black.opacity(0.28)
                    }
                    if showsRestPlate { IslandRestPlate(outline: outline) }
                }
        }
    }

    // Keep the modifier chains independently type-checked across Swift and
    // SwiftUI SDK versions; these are not extra view identity boundaries.
    private var islandWithSurface: some View {
        islandContents
        .foregroundStyle(detachedCameraRest ? .white : theme.craft?.ink ?? .primary)
        .background { islandBackground }
        .overlay {
            if !state.notch && !detachedCameraRest && theme.usesPanelStyle {
                let normal = theme.scheme(system: systemScheme) == .dark ? 0.44 : 0.95
                let bevel = LinearGradient(colors: [.white.opacity(normal), .white.opacity(0.10), .white.opacity(0.48)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                outline.stroke(bevel, lineWidth: 2).allowsHitTesting(false)
            }
        }
        .overlay {
            if !state.notch && !state.expanded && compactHovered {
                outline.stroke(Color.white.opacity(0.23), lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.11), value: compactHovered)
        .onChange(of: state.compactWidth(track: playback.track, notice: live.notice)) {
            if !state.expanded { compactWidthChanged() }
        }
    }

    private var islandWithIndicators: some View {
        islandWithSurface
        .overlay {
            if state.dropTargeted {
                outline.stroke(highlight.opacity(0.9), lineWidth: 3)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if !state.expanded, state.end != nil {
                outline.trim(from:0,to:state.focusProgress)
                    .stroke(state.resting ? Color.mint : highlight,style:StrokeStyle(lineWidth:4,lineCap:.round))
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment:.bottom) {
            if showTransfer, let progress=live.progress {
                GeometryReader { bounds in
                    Capsule().fill(highlight).frame(width:bounds.size.width * progress,height:3)
                }.frame(height:3).padding(.horizontal,22).allowsHitTesting(false)
            }
        }
        .clipShape(outline)
        .opacity(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency ? 1 : opacity)
    }

    var body: some View {
        islandWithIndicators
        .tint(highlight)
        .padding([.horizontal, .bottom], IslandPlacement.edgeInset)
        .padding(.top, state.notch ? 0 : IslandPlacement.edgeInset)
        .environment(\.macAccent, theme.usesPanelStyle ? highlight : nil)
        .environment(\.islandAccent, highlight)
        .environment(\.themeCraft, detachedCameraRest ? nil : theme.craft)
        .environment(\.colorScheme, surfaceScheme)
        .environment(\.strongContrast, readability.strong)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.19), value: state.page)
        .animation(reduceMotion ? nil : .easeOut(duration: state.expanded ? 0.27 : 0.20), value: state.expanded)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: state.dropTargeted)
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .identity }
        let stationary = IslandPageMotion(state: state, progress: 0)
        return .asymmetric(
            insertion: .modifier(active: IslandPageMotion(state: state, progress: 1), identity: stationary),
            removal: .modifier(active: IslandPageMotion(state: state, progress: -1), identity: stationary)
        )
    }

    private var compactPill: some View {
        let drop = state.dropTargeted || state.dropConfirmation != nil
        let focus = state.finished || state.end != nil
        let showingTrack = showsCompactTrack && !drop && !focus
        let style = StudioSettings.rotated(restStyle, at: state.now)
        // White reads beside the camera only while the surface around it is dark.
        let besideCamera = state.cameraHousingWidth > 0 && surfaceScheme == .dark
        let idleAccent: Color = besideCamera && (style == .calendar || style == .clock) ? .white : highlight
        let idle = IslandRestContent(style: style, date: state.now, weather: weather.forecast?.current,
                                     city: weather.place?.name, weatherStale: weather.unavailable,
                                     quote: bitcoin.tickerQuote, quoteStale: bitcoin.tickerStale,
                                     batteries: state.batteries, accent: idleAccent,
                                     plate: showsRestPlate,
                                     tight: style.needsTightSpacing(small: state.collapsedWidth == .small, notch: state.notch,
                                                                    plate: showsRestPlate, stale: weather.unavailable),
                                     place: weather.place)
        return Button(action: openCompact) {
            Group {
                if let notice=live.notice, !drop {
                    NoticeView(notice:notice).padding(.trailing,notice.meeting == nil ? 0 : 44)
                } else if showingTrack, let track = playback.track {
                    HStack(spacing: 8) {
                        artwork(width: 26, height: 24)
                        IslandTrackMarquee(text: theme.usesPanelStyle && !track.title.isEmpty ? track.title : track.compactTitle, playing: track.playing)
                        if showsTrackSound(style) {
                            SoundStrip(style: style.usesAudio ? style : .spectrum, sample: false,
                                       playing: track.playing, stripWidth: 56)
                                .frame(height: 22, alignment: .trailing)
                        } else {
                            IslandWaveform(playing: track.playing)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .padding(.horizontal, 19)
                    .foregroundStyle(showsRestPlate ? .white : theme.craft?.ink ?? .primary)
                } else if !drop && !focus {
                    idle
                        .padding(.horizontal, style.sideInset(small: state.collapsedWidth == .small, notch: state.notch, plate: showsRestPlate))
                        .frame(maxWidth:.infinity)
                } else {
                    Text(headline).lineLimit(1).minimumScaleFactor(0.75).monospacedDigit()
                        .padding(.horizontal, drop || focus ? 49 : 16)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .leading) {
                            Group {
                                if state.dropTargeted {
                                    Image(systemName: "tray.and.arrow.down.fill").foregroundStyle(highlight)
                                } else if state.dropConfirmation != nil || state.finished {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(highlight)
                                } else if state.end != nil {
                                    focusRing.frame(width: 17, height: 17)
                                }
                            }
                            .frame(width: 26, height: 24)
                            .padding(.leading, 19)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .font(.system(size: 13, weight: .semibold))
        .accessibilityLabel(drop ? "Open Tray" : focus ? "Open Focus controls" :
                            "Expand Dynamic Island")
        .accessibilityValue(live.notice?.text ?? (drop || focus || showingTrack ? headline : idle.summary))
        .overlay(alignment: .leading) {
            if !drop, let url = live.notice?.meeting {
                HStack {
                    Spacer()
                    Button("Join") { NSWorkspace.shared.open(url) }
                        .buttonStyle(.plain).font(.system(size:12,weight:.bold)).foregroundStyle(highlight)
                        .padding(.trailing,15).help("Open meeting in " + (url.host ?? "browser"))
                }
            } else if showingTrack && live.notice == nil {
                Button { select(.playback); keepOpen() } label: {
                    Color.clear.frame(width: 36, height: 36).contentShape(Rectangle())
                }.buttonStyle(.plain).padding(.leading, 14).accessibilityLabel("Open playback controls")
            }
        }
        .onHover { compactHovered=$0 }
    }

    private var focusRing: some View {
        ZStack {
            Circle().strokeBorder(highlight.opacity(0.24), lineWidth: 2)
            Circle().inset(by: 1).trim(from: 0, to: state.focusProgress)
                .stroke(highlight, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "timer").font(.system(size: 8, weight: .semibold)).foregroundStyle(highlight)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func artwork(width: CGFloat, height: CGFloat) -> some View {
        let cover = IslandCover(playback: playback)
        if reduceMotion {
            cover.frame(width: width, height: height)
        } else {
            cover.matchedGeometryEffect(id: "Playback artwork", in: artworkMotion)
                .frame(width: width, height: height)
                .transition(.identity)
        }
    }

    @ViewBuilder
    private var expandedPage: some View {
        switch state.page {
        case .status:
            GeometryReader { geometry in
                let width = state.dashboardContentWidth
                let height = state.dashboardContentHeight
                ZStack {
                    Group {
                        if width <= geometry.size.width && height <= geometry.size.height {
                            dashboardCards
                                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                        } else {
                            let axes: Axis.Set = width > geometry.size.width
                                ? (height > geometry.size.height ? [.horizontal, .vertical] : .horizontal)
                                : .vertical
                            ScrollView(axes) { dashboardCards }
                        }
                    }
                    .id(state.dashboardGroup)
                    .transition(pageTransition)
                }
                .clipped()
                .animation(reduceMotion || state.swipeForward == nil ? nil : .easeInOut(duration: 0.24),
                           value: state.dashboardGroup)
            }
        case .tray:
            IslandTrayView(files: state.files, horizontalInset: pageInset, remove: removeFile, keepOpen: keepOpen)
                .background { pageSheet }
        case .clipboard:
            IslandClipboardView(clipboard: clipboard, horizontalInset: pageInset, paste: paste)
                .background { pageSheet }
        case .camera:
            selfieCamera(horizontalInset: pageInset - state.dashboardHorizontalInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, state.dashboardHorizontalInset)
                .padding(.top, IslandDashboardModule.dashboardInset)
                .background { pageSheet }
        case .focus:
            focusControls.background { pageSheet }
        case .playback:
            cardStyle(.playback, playbackControls
                .frame(width: state.expandedWidth.card, height: 160)
                .background { cardSurface(.playback) }
                .clipShape(RoundedRectangle(cornerRadius: playbackRadius))
                .overlay {
                    if headerCraft(.playback) == .aqua { AquaCardEdge(radius: playbackRadius) }
                })
                .contentShape(Rectangle())
                .onHover { inside in
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { playbackPageHovered = inside }
                }
                .onDisappear { playbackPageHovered = false }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func cardRadius(_ craft: ThemeCraft?) -> CGFloat {
        craft?.cardRadius ?? IslandDashboardModule.cardRadius
    }

    private var playbackRadius: CGFloat { headerCraft(.playback)?.cardRadius ?? IslandDashboardModule.cardRadius }

    /// Lines up with the cards on Home, or sits just inside the sheet when there is one.
    private var pageInset: CGFloat { state.dashboardHorizontalInset + (theme.craft != nil || theme.hasBusyMaterial ? 8 : 0) }

    /// Some materials are too busy for text, so pages without cards get a card of their own.
    @ViewBuilder private var pageSheet: some View {
        if let craft = theme.craft {
            let radius: CGFloat = cardRadius(craft)
            RoundedRectangle(cornerRadius: radius).fill(craft.card)
                .overlay { if craft == .aqua { AquaCardEdge(radius: radius) } }
                .padding(.horizontal, state.dashboardHorizontalInset)
                .padding(.vertical, IslandDashboardModule.dashboardInset / 2)
        } else if theme.hasBusyMaterial {
            let dark: Bool = theme.scheme(system: systemScheme) == .dark
            let shape = RoundedRectangle(cornerRadius: IslandDashboardModule.cardRadius, style: .continuous)
            MaterialVeil(theme: theme, dark: dark)
                .clipShape(shape)
                .overlay { shape.strokeBorder(.white.opacity(dark ? 0.20 : 0.68)) }
                .padding(.horizontal, state.dashboardHorizontalInset)
                .padding(.vertical, IslandDashboardModule.dashboardInset / 2)
        }
    }

    private func cardStyle<Content: View>(_ module: IslandDashboardModule, _ content: Content) -> some View {
        let surface = cardRules(module)
        let craft: ThemeCraft? = surface.craft
        let accent: Color = surface.accent(system: systemScheme, highlight: highlight)
        return content
            .tint(accent)
            .environment(\.colorScheme, surface.scheme(system: systemScheme))
            .environment(\.macAccent, surface.macAccent)
            .environment(\.islandAccent, accent)
            .environment(\.themeCraft, craft)
            .craftInk(craft)
    }

    private func cardSurface(_ module: IslandDashboardModule) -> some View {
        let surface = cardRules(module)
        let background: Color = surface.background(weather: weather.forecast?.current)
        return CardSurfaceFill(surface: surface, system: systemScheme, background: background, playback: playback)
            .opacity(surface.opacity(glass))
    }

    private var dashboardCards: some View {
        let modules = state.dashboardModules
        let preview = previewModules(modules)
        let next: [CardLayout.Place] = cardPlaces(preview)
        let width = state.expandedWidth.card
        let spacing = IslandDashboardModule.cardSpacing
        return ZStack(alignment: .topLeading) {
            ForEach(Array(modules.enumerated()), id: \.element) { index, module in
                let dragging: Bool = (cardDrag?.module ?? state.carriedAway) == module
                let previewIndex = preview.firstIndex(of: module) ?? index
                let place: CardLayout.Place = next[previewIndex]
                let size: CGSize = cardSize(module)
                let scale: CGFloat = cardScale(module)
                let height: CGFloat = size.height / scale
                let surface = cardRules(module)
                let cardCraft: ThemeCraft? = surface.cardTheme.craft
                let radius: CGFloat = cardRadius(cardCraft)
                let hidePlaybackHeader = module == .playback && cassetteAtRest
                let headerHeight: CGFloat = module == .photos || hidePlaybackHeader ? 0 : IslandDashboardModule.headerHeight * headerScale(module)
                let lift: Double = hovering == module && !dragging ? 0.14 : 0
                let edge: Double = dragging && !surface.themed ? 0.26 : surface.edge(system: systemScheme)
                cardStyle(module, dashboardCard(module)
                    .frame(height: height - headerHeight)
                    .padding(.top, headerHeight)
                    .frame(width: size.width / scale, height: height)
                    .background(alignment: .center) {
                        cardSurface(module)
                    }
                    .environment(\.cardExtraHeight, IslandDashboardModule.extraHeight(headerScale: headerScale(module)))
                    .overlay(alignment: .top) {
                        let visible = !hidePlaybackHeader && (module != .photos || showsPhotoControls || chooser == module || dragging)
                        scaledHeader(module, index: index)
                            .opacity(visible ? 1 : 0)
                            .allowsHitTesting(visible)
                            .accessibilityHidden(!visible)
                    })
                    // Symbols that arrive as images are chosen for this scale. IslandHostingView sharpens the rest.
                    .transformEnvironment(\.displayScale) { (display: inout CGFloat) in display *= scale }
                    .environment(\.cardMagnification, scale)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
                    // Corners and edges stay the same on a double-size card.
                    .clipShape(RoundedRectangle(cornerRadius: radius))
                    .overlay { CardEdge(craft: cardCraft, radius: radius, top: edge + lift, bottom: 0.04 + lift / 2) }
                    .onHover { inside in
                        if module == .playback && cassetteMode {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) {
                                if inside { hovering = module } else if hovering == module { hovering = nil }
                            }
                        } else if inside { hovering = module } else if hovering == module { hovering = nil }
                    }
                    // Keep the header, grip and border together as a card moves between rows.
                    .compositingGroup()
                    .opacity(dragging ? 0.35 : 1)
                    .offset(x: CGFloat(place.column) * (width + spacing),
                            y: CGFloat(place.row) * (IslandDashboardModule.cardHeight + spacing))
                    .zIndex(dragging ? -1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: place)
            }
        }
        .frame(width: state.expandedWidth.grid,
               height: IslandDashboardModule.gridHeight(rows: state.pageRows),
               alignment: .topLeading)
        .padding(.horizontal, state.dashboardHorizontalInset)
        .padding(.vertical, IslandDashboardModule.dashboardInset)
        .onChange(of: chooser != nil) { _, showing in
            interactionChanged(showing || nativeCardDragging)
        }
        // Hiding the Island reports no exit, so the card would still look hovered when it returns.
        .onChange(of: state.presented) { _, shown in
            if !shown { hovering = nil }
        }
        .onDisappear {
            hovering = nil
            // The page can turn under a dragged card. The end of the drag clears the rest.
            if nativeCardDragging { return }
            if chooser != nil { interactionChanged(false) }
            chooser = nil
            NSCursor.arrow.set()
        }
    }

    /// A double-size card shows its usual contents, enlarged.
    private func isWide(_ module: IslandDashboardModule) -> Bool {
        state.wide.contains(module) && !state.doubled.contains(module)
    }

    private func cardPlaces(_ modules: [IslandDashboardModule]) -> [CardLayout.Place] {
        CardLayout.places(modules, rows: state.dashboardRows, wide: state.wide, doubled: state.doubled)
            ?? modules.indices.map { CardLayout.Place(column: $0 % IslandDashboardModule.columns, row: $0 / IslandDashboardModule.columns) }
    }

    /// The space a card takes up on the page.
    private func cardSize(_ module: IslandDashboardModule) -> CGSize {
        let double = state.doubled.contains(module)
        let columns: CGFloat = double || state.wide.contains(module) ? 2 : 1
        return CGSize(width: columns * state.expandedWidth.card + (columns - 1) * IslandDashboardModule.cardSpacing,
                      height: IslandDashboardModule.gridHeight(rows: double ? 2 : 1))
    }

    /// A double-size card is laid out at its usual width and magnified to fill its space. Its header is not.
    /// The browser is laid out at its full size instead, because a magnified page would be blurry and miss clicks.
    private func cardScale(_ module: IslandDashboardModule) -> CGFloat {
        module != .browser && state.doubled.contains(module) ? cardSize(module).width / state.expandedWidth.card : 1
    }

    /// Shrinks the header of a magnified card, so its title, grip and arrow are as large as on any other card.
    private func headerScale(_ module: IslandDashboardModule) -> CGFloat { 1 / cardScale(module) }

    @ViewBuilder private func scaledHeader(_ module: IslandDashboardModule, index: Int) -> some View {
        let scale: CGFloat = headerScale(module)
        if scale < 1 {
            let width: CGFloat = cardSize(module).width * scale
            cardHeader(module, index: index).frame(width: width / scale)
                .transformEnvironment(\.displayScale) { (display: inout CGFloat) in display *= scale }
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: width, height: IslandDashboardModule.headerHeight * scale, alignment: .topLeading)
        } else {
            cardHeader(module, index: index)
        }
    }

    private func cardRules(_ module: IslandDashboardModule) -> CardSurface {
        CardSurface(module, theme: theme, custom: CardLayout.override(module))
    }

    private func usesThemedSurface(_ module: IslandDashboardModule) -> Bool { cardRules(module).themed }

    private func headerCraft(_ module: IslandDashboardModule) -> ThemeCraft? { cardRules(module).craft }

    private func headerInk(_ module: IslandDashboardModule) -> Color {
        cardRules(module).headerInk(system: systemScheme)
    }

    /// The header lies over the photo and can take the pointer from it, so follow the whole card as well.
    private var showsPhotoControls: Bool { photoHovered || hovering == .photos }

    private func cardHeader(_ module: IslandDashboardModule, index: Int) -> some View {
        let ink = headerInk(module)
        return HStack(spacing: 0) {
            cardGrip(module, index: index)
            if module == .browser, state.doubled.contains(.browser) {
                BrowserBar(ink: ink, wide: false, keepOpen: browse)
            } else {
                Text(module.rawValue)
                    .font(.system(size: 13, weight: .semibold, design: cardRules(module).headerDesign))
                    .lineLimit(1).minimumScaleFactor(0.82)
                    .foregroundStyle(ink)
                    .layoutPriority(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            if module == .playback { CassetteToggle(ink: ink) }
            if module == .gita, !state.doubled.contains(.gita) { GitaTurns() }
            if module.isFidget { FidgetHeader(card: module, ink: ink) }
            Button {
                chooser = chooser == module ? nil : module
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: IslandDashboardModule.gripSize, weight: .semibold))
                    .foregroundStyle(ink.opacity(module == .photos || hovering == module ? 0.92 : 0.48))
                    .frame(width: IslandDashboardModule.headerHeight, height: IslandDashboardModule.headerHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Choose, hide or manage cards")
            .accessibilityLabel("Replace \(module.rawValue) card")
            .popover(isPresented: Binding(
                get: { chooser == module },
                set: { if !$0, chooser == module { chooser = nil } }
            ), arrowEdge: .bottom) {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        let double: Bool = state.doubled.contains(module)
                        Button {
                            chooser = nil
                            DispatchQueue.main.async { toggleDoubleSize(module) }
                        } label: {
                            HStack {
                                Label("Double size", systemImage: "arrow.up.left.and.arrow.down.right")
                                Spacer()
                                if double { Image(systemName: "checkmark").accessibilityHidden(true) }
                            }
                            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .help(double ? "Return this card to its usual size" : "Enlarge this card to the space of four")
                        .accessibilityAddTraits(double ? .isSelected : [])
                        if module == .browser { browserMenu }
                        if state.dashboardGroupCount > 1 { pageMenu(module) }
                        Button {
                            chooser = nil
                            DispatchQueue.main.async {
                                (NSApp.delegate as? DesktopModulesApp)?.hideCard(module)
                            }
                        } label: {
                            Label("Hide this card", systemImage: "eye.slash")
                                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                .contentShape(Rectangle())
                        }.disabled(state.dashboardSelection.count <= 1)
                        .help(state.dashboardSelection.count <= 1 ? "Keep at least one card on" : "Restore this card in Settings → Cards")
                        Button {
                            chooser = nil
                            DispatchQueue.main.async {
                                (NSApp.delegate as? DesktopModulesApp)?.showCardSettings()
                            }
                        } label: {
                            Label("Manage cards…", systemImage: "slider.horizontal.3")
                                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                    }.buttonStyle(.plain).font(.system(size: 12)).padding(.horizontal, 14).padding(.vertical, 7)
                    Divider()
                ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(state.dashboardSelection) { option in
                        Button {
                            chooser = nil
                            let cards = IslandDashboardModule.replacing(state.dashboardModules, at: index, with: option)
                            if cards != state.dashboardModules { changeModules(cards) }
                        } label: {
                            HStack {
                                Text(option.rawValue)
                                Spacer()
                                if option == module {
                                    Image(systemName: "checkmark").accessibilityHidden(true)
                                } else if state.dashboardModules.contains(option) {
                                    Image(systemName: "arrow.left.arrow.right").accessibilityLabel("Swap cards")
                                }
                            }
                            .frame(minHeight: 22)
                            .padding(.horizontal, 7)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(option == module)
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .padding(7)
                }.frame(height:min(260,CGFloat(state.dashboardSelection.count)*25+16))
                }.frame(width: 190)
                .background(Color(red: 0.11, green: 0.12, blue: 0.15))
                .preferredColorScheme(.dark)
            }
        }
        .frame(height: IslandDashboardModule.headerHeight)
        .offset(y: ((headerCraft(module)?.headerBand ?? 30) - 30) / 2)
        .background(alignment: .top) {
            if module == .photos {
                LinearGradient(colors: [.black.opacity(0.68), .clear], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
            } else if let craft = headerCraft(module), craft == .aqua {
                AquaHeaderBand().frame(height: craft.headerBand).allowsHitTesting(false)
            }
        }
    }

    private func cardGrip(_ module: IslandDashboardModule, index: Int) -> some View {
        IslandGripDots()
            .fill(headerInk(module).opacity(module == .photos ? 0.9 : (module == .notepad ? 0.52 : 0.48)))
            .frame(width: IslandDashboardModule.gripSize, height: IslandDashboardModule.gripSize)
            .padding(IslandDashboardModule.gripInset)
            .overlay {
                IslandCardDragGrip(card: module,
                    cardSize: cardSize(module),
                    radius: IslandDashboardModule.cardRadius,
                    began: {
                        nativeCardDragging = true
                        interactionChanged(true)
                        carryCard(module)
                    },
                    moved: { delta in
                        cardDrag = delta.map { CardDrag(module: module, translation: $0) }
                    },
                    ended: { delta in
                        cardDrag = nil
                        nativeCardDragging = false
                        dropCard(module, delta)
                        interactionChanged(chooser != nil)
                    })
            }
            .help("Drag to reorder, move to another page or copy to a module’s sidebar")
            .accessibilityLabel("Drag \(module.rawValue)")
            .accessibilityAction(named: "Move Left") { moveModule(from: index, to: index - 1) }
            .accessibilityAction(named: "Move Right") { moveModule(from: index, to: index + 1) }
            .accessibilityAction(named: "Move Up") { moveModule(from: index, to: index - IslandDashboardModule.columns) }
            .accessibilityAction(named: "Move Down") { moveModule(from: index, to: index + IslandDashboardModule.columns) }
            .accessibilityAction(named: "Move to Previous Page") { moveCard(module, state.dashboardGroup - 1) }
            .accessibilityAction(named: "Move to Next Page") { moveCard(module, state.dashboardGroup + 1) }
    }

    private var browserMenu: some View {
        ForEach(BrowserSession.shared.actions) { action in
            Button {
                // Changing the text size often takes a few clicks.
                if !action.title.hasSuffix("Page Text") { chooser = nil }
                DispatchQueue.main.async { action.run() }
            } label: {
                Label(action.title, systemImage: action.icon)
                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .disabled(!action.enabled)
        }
    }

    private func pageMenu(_ module: IslandDashboardModule) -> some View {
        Menu {
            ForEach(0..<state.dashboardGroupCount, id: \.self) { page in
                Button("Page \(page + 1)") {
                    chooser = nil
                    DispatchQueue.main.async { moveCard(module, page) }
                }
                .disabled(page == state.dashboardGroup)
            }
        } label: {
            HStack {
                Label("Move to page", systemImage: "arrow.right.square")
                Spacer()
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .help("Move this card to another page. The other cards shift along to make room")
    }

    private func previewModules(_ modules: [IslandDashboardModule]) -> [IslandDashboardModule] {
        guard let cardDrag, let index = modules.firstIndex(of: cardDrag.module) else { return modules }
        let translation: CGSize = state.dragTranslation(cardDrag.translation, of: cardDrag.module)
        let destination = CardLayout.destination(modules, from: index, delta: translation, rows: state.dashboardRows,
                                                 wide: state.wide, doubled: state.doubled, cardWidth: state.expandedWidth.card)
        let moved = IslandDashboardModule.moving(modules, from: index, to: destination)
        return CardLayout.places(moved, rows: state.dashboardRows, wide: state.wide, doubled: state.doubled) != nil ? moved : modules
    }

    @ViewBuilder
    private func dashboardCard(_ module: IslandDashboardModule) -> some View {
        switch module {
        case .playback:
            playbackControls
        case .battery:
            deviceStatus
        case .weather:
            IslandWeatherView(weather: weather, native: usesThemedSurface(.weather)) {
                NSApp.activate()
                keepOpen()
            }
        case .calculator:
            IslandCalculatorCard(calculator: $state.calculator)
        case .notepad:
            IslandNotepadCard {
                NSApp.activate()
                keepOpen()
            }
        case .worldClock:
            IslandWorldClockCard(now: state.now)
        case .mempool:
            MempoolCard(now: state.now)
        case .bitcoin:
            IslandBitcoinCard(bitcoin: bitcoin)
        case .news:
            IslandNewsCard(news: news, now: state.now, activateEditor: {
                NSApp.activate()
                keepOpen()
            }, interactionChanged: interactionChanged)
        case .selfieCamera:
            selfieCamera()
        case .reminders:
            UtilityCard(module: module, now: state.now, keepOpen: keepOpen, interaction: interactionChanged)
                .contextMenu {
                    Button("New Reminder…") { keepOpen(); Agenda.shared.quickAdd() }
                }
        case .photos:
            FileShelf(module: .photos, now: state.now, keepOpen: keepOpen, interaction: interactionChanged,
                      photoHovered: showsPhotoControls)
                .background(PhotoHoverArea(inside: $photoHovered))
                .onDisappear { photoHovered = false }
        case .calendar, .monitor, .launch, .downloads, .stocks, .packages, .convert, .capture, .habits, .internet:
            UtilityCard(module: module, now: state.now, keepOpen: keepOpen, interaction: interactionChanged)
        case .rarePepe: RarePepeCard(date: state.now)
        case .sahur: SahurCard(presented: state.presented, interaction: interactionChanged, playVideo: playSahur)
        case .blockfall:
            BlockfallCard(session: state.blocks, wide: isWide(.blockfall), keepOpen: keepOpen)
        case .sweets:
            BoiledSweetsCard(session: state.sweets, wide: isWide(.sweets), interaction: interactionChanged)
        case .mixer: SoundMixerCard(interaction: interactionChanged)
        case .radio: PocketRadioCard(interaction: interactionChanged)
        case .paintChips: PaintChipsCard(wide: isWide(.paintChips), interaction: interactionChanged)
        case .rubberStamps: RubberStampsCard(interaction: interactionChanged)
        case .kitchenTimer: KitchenTimerCard(now: state.now, interaction: interactionChanged)
        case .golf: PocketGolfCard(session: state.golf, interaction: interactionChanged)
        case .minefield: MinefieldCard(session: state.mines, wide: isWide(.minefield))
        case .beatBox: BeatBoxCard(interaction: interactionChanged)
        case .diceTray: DiceTrayCard(session: state.dice)
        case .moonDial: MoonDialCard(now: state.now, interaction: interactionChanged)
        case .honeyRoad: HoneyRoadCard(session: state.trail)
        case .glimmerBay: GlimmerBayCard(session: state.bay, keepOpen: keepOpen)
        case .stackReader: StackReaderCard(interaction: interactionChanged)
        case .qrMaker: QRMakerCard(interaction: interactionChanged)
        case .browser:
            BrowserCard(live: state.doubled.contains(.browser), scale: BrowserCard.scale(width: cardSize(.browser).width), keepOpen: browse, enlarge: { toggleDoubleSize(.browser) })
        case .lavaLamp: LavaLampCard(interaction: interactionChanged)
        case .zenGarden: ZenGardenCard(interaction: interactionChanged)
        case .rainWindow: RainWindowCard(interaction: interactionChanged)
        case .fishTank: FishTankCard(now: state.now, interaction: interactionChanged)
        case .paint: PaintCard(keepOpen: keepOpen, interaction: interactionChanged)
        case .pixelPad: PixelPadCard(keepOpen: keepOpen, interaction: interactionChanged)
        case .spinArt: SpinArtCard(keepOpen: keepOpen, interaction: interactionChanged)
        case .pocketSynth: PocketSynthCard(interaction: interactionChanged)
        case .tipSplitter: TipSplitterCard(keepOpen: activateAndKeepOpen)
        case .luckyBall: LuckyBallCard(interaction: interactionChanged)
        case .fortuneCookie: FortuneCookieCard(now: state.now)
        case .whitePaper: WhitePaperCard()
        case .gita: GitaCard()
        case .crossword: MiniCrosswordCard(now: state.now, keepOpen: activateAndKeepOpen)
        case .cryptogram: CryptogramCard(keepOpen: activateAndKeepOpen)
        case .sudoku: MiniSudokuCard(keepOpen: activateAndKeepOpen)
        case .memoryMatch: MemoryMatchCard()
        case .slidingTiles: SlidingTilesCard(keepOpen: activateAndKeepOpen)
        case .sunClock: SunClockCard(now: state.now, interaction: interactionChanged)
        case .metronome: MetronomeCard()
        case .starMap: StarMapCard(now: state.now, interaction: interactionChanged)
        case .threePeaks: ThreePeaksCard()
        case .kaleidoscope: KaleidoscopeCard(keepOpen: keepOpen, interaction: interactionChanged)
        case .musicBox: MusicBoxCard(interaction: interactionChanged)
        case .artGallery: ArtGalleryCard()
        case .typewriter: TypewriterCard(keepOpen: activateAndKeepOpen)
        case .bubbleWrap: BubbleWrapCard(interaction: interactionChanged)
        case .newtonsCradle: NewtonsCradleCard(interaction: interactionChanged)
        case .fidgetSpinner: FidgetSpinnerCard(interaction: interactionChanged)
        case .switchPanel: SwitchPanelCard(interaction: interactionChanged)
        case .pinArt: PinArtCard(interaction: interactionChanged)
        case .worryBeads: WorryBeadsCard(interaction: interactionChanged)
        case .magneticSand: MagneticSandCard(interaction: interactionChanged)
        case .slime: SlimeCard(interaction: interactionChanged)
        case .life:
            LifeCard(session: state.life, wide: isWide(.life))
        case .wordClues:
            IslandWordCluesCard(day: IslandWordPuzzle.day(for: state.now)) {
                NSApp.activate()
                keepOpen()
            }
        }
    }

    private func activateAndKeepOpen() {
        NSApp.activate()
        keepOpen()
    }

    private func browse() {
        NSApp.activate()
        keepOpen()
    }

    private func selfieCamera(horizontalInset: CGFloat = 10) -> some View {
        IslandSelfieCameraCard(presented: state.presented, keepOpen: {
            NSApp.activate()
            keepOpen()
        }, camera: selfie, horizontalInset: horizontalInset)
    }

    private func moveModule(from index: Int, to newIndex: Int) {
        let modules = IslandDashboardModule.moving(state.dashboardModules, from: index, to: newIndex)
        if modules != state.dashboardModules { changeModules(modules) }
    }

    private var deviceStatus: some View {
        Group {
            if state.batteries.isEmpty {
                Label("No battery data", systemImage: "battery.0")
                    .font(.system(size: 11)).quietText()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if usesThemedSurface(.battery) {
                MacBatteryGauges(batteries: state.batteries)
            } else {
                IslandBatteryReadings(batteries: state.batteries)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var playbackControls: some View {
        IslandPlaybackView(playback: playback, interactionChanged: interactionChanged, sourceOpened: {
            if state.expanded && !state.pinned { toggle() }
        }, cassetteRadius: state.page == .playback ? IslandDashboardModule.cardRadius
            : IslandDashboardModule.cardRadius / cardScale(.playback),
           cassetteAtRest: cassetteAtRest, playbackInteraction: $playbackInteraction) {
            artwork(width: 56, height: 56)
        }
    }

    private var focusControls: some View {
        VStack(spacing: 10) {
            if state.finished {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 31)).foregroundStyle(highlight)
                    .accessibilityHidden(true)
            } else if state.end != nil {
                focusRing.frame(width: 30, height: 30)
            }
            if state.pomodoro && !state.finished { Text(state.resting ? "Break" : "Pomodoro").quietText() }
            Text(state.finished ? "Focus complete" : state.end != nil ? state.remaining : "Focus")
                .font(.system(size: 24, weight: .semibold)).monospacedDigit()
            if state.end != nil || state.finished {
                Button(state.finished ? "Dismiss" : "Stop Focus", action: state.reset)
            } else {
                HStack(spacing: 10) {
                    Button("Pomodoro • 25 + 5") { state.startPomodoro() }
                    ForEach([5, 15, 25], id: \.self) { minutes in
                        Button("\(minutes) minutes") { state.start(minutes: minutes) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tabInk(selected: Bool) -> Color {
        guard selected else { return (theme.craft?.ink ?? .primary).opacity(theme.usesPanelStyle ? 0.85 : 0.48) }
        if theme.craft == .aqua { return ThemeCraft.aqua.ink }
        return highlight
    }

    @ViewBuilder private var tabFace: some View {
        if theme.craft == .aqua {
            AquaButtonFace(active: true)
        } else if theme.usesPanelStyle {
            Capsule().fill(highlight.opacity(0.14))
        }
    }

    private var navigation: some View {
        let edgeButtonWidth: CGFloat = theme.usesPanelStyle ? 36 : 28
        let focusButtonWidth: CGFloat = 24
        let controlSpacing: CGFloat = 6
        let iconInset = state.dashboardHorizontalInset + 4
        return HStack(spacing: 10) {
            ForEach(IslandPage.tabs) { page in
                Button { select(page) } label: {
                    Image(systemName: page.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tabInk(selected: state.page == page))
                        .frame(width: edgeButtonWidth, height: theme.usesPanelStyle ? 26 : 31)
                        .background { if state.page == page { tabFace } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(page.rawValue)
                .accessibilityLabel(page.rawValue)
                .accessibilityAddTraits(state.page == page ? .isSelected : [])
            }
            if let message = state.dropConfirmation {
                Label(message, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11))
                    .fadedText(0.82)
                    .lineLimit(1)
                    .frame(maxWidth: 132, alignment: .leading)
                    .padding(.leading, 12)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .padding(.leading, iconInset)
        .padding(.trailing, focusButtonWidth + 2 * (edgeButtonWidth + controlSpacing) + iconInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .center) {
            if state.page == .status && state.dashboardGroupCount > 1 {
                IslandPagination(count: state.dashboardGroupCount, selected: state.dashboardGroup,
                                 target: state.carryTarget, accent: highlight, reduceMotion: reduceMotion, jump: jump)
            }
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: controlSpacing) {
                Button { select(state.page == .focus ? .status : .focus) } label: {
                    Image(systemName: state.finished ? "checkmark.circle.fill" : "timer")
                        .quietText(state.page == .focus || state.end != nil || state.finished ? highlight : nil)
                        .frame(width: focusButtonWidth, height: 28)
                }
                .buttonStyle(.plain)
                .help("Focus timer")
                .accessibilityLabel("Focus timer")
                Button(action: togglePin) {
                    Image(systemName: state.pinned ? "pin.fill" : "pin")
                        .quietText(state.pinned ? highlight : nil)
                        .frame(width: edgeButtonWidth, height: 28)
                }
                .buttonStyle(.plain)
                .help(state.pinned ? "Unpin Island" : "Pin Island")
                .accessibilityLabel(state.pinned ? "Unpin Island" : "Pin Island")
                Button(action: toggle) {
                    Image(systemName: "chevron.up")
                        .quietText()
                        .frame(width: edgeButtonWidth, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Collapse Dynamic Island")
            }
            .padding(.trailing, iconInset)
        }
        .background(alignment: .top) {
            theme.panel
                .overlay(alignment: .top) {
                    Rectangle().fill(.primary.opacity(theme.usesPanelStyle ? 0 : 0.08)).frame(height: 1)
                        .padding(.horizontal, state.dashboardHorizontalInset)
                }
        }
    }

    private var outline: IslandOutline {
        IslandOutline(notch: state.notch, expanded: state.expanded, corner: IslandOutline.corner(around: theme.craft))
    }

    private var showsCompactTrack: Bool {
        guard let track = playback.track else { return false }
        return track.playing || state.compactRetainsPlayback
    }

    private var headline: String {
        if state.dropTargeted { return "Add to Tray" }
        if let confirmation = state.dropConfirmation { return confirmation }
        if state.finished { return "Focus complete" }
        if state.end != nil { return (state.resting ? "Break " : "") + state.remaining }
        if showsCompactTrack, let track = playback.track { return track.compactTitle }
        return state.now.formatted(date: .omitted, time: .shortened)
    }
}

/// Tells a sideways swipe from ordinary scrolling, once for each gesture, so a page that is being read
/// doesn't also slide away when the fingers drift.
struct SwipeDirection {
    private var travel = CGSize.zero
    private(set) var isSideways: Bool?

    mutating func add(_ delta: CGSize, precise: Bool) {
        guard isSideways == nil else { return }
        travel.width += delta.width
        travel.height += delta.height
        guard max(abs(travel.width), abs(travel.height)) >= (precise ? 4 : 0.1) else { return }
        isSideways = abs(travel.width) > abs(travel.height) * 1.5
    }
}

private final class IslandHostingView<Content: View>: NSHostingView<Content> {
    var onFilesDropped: (([URL]) -> Void)?
    var onHover: ((Bool) -> Void)?
    var onDropTarget: ((Bool) -> Void)?
    var onHorizontalSwipe: ((Bool, Bool) -> Bool)?
    private var swipeDistance: CGFloat = 0
    private var handledSwipe = false
    private var direction = SwipeDirection()
    private var lastScrollTimestamp: TimeInterval = 0
    private var hoverTracking: NSTrackingArea?
    /// Whether a double-size card is on show, which needs sharper layers.
    var magnifies: () -> Bool = { false }
    private var sharpened = false

    override func layout() {
        super.layout()
        let scales: Bool = magnifies()
        guard scales || sharpened, let layer, let backing: CGFloat = window?.backingScaleFactor else { return }
        let magnified: Bool = LayerSharpness.match(layer, in: layer, backing: backing)
        sharpened = scales || magnified
    }

    // Hover expansion leaves focus with the current app. Deliver the first click
    // to the SwiftUI control in the non-key Island panel.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTracking { removeTrackingArea(hoverTracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited],
                                  owner: self)
        addTrackingArea(area)
        hoverTracking = area
    }

    func handleHorizontalScroll(_ event: NSEvent, overWebPage: Bool = false) -> Bool {
        if event.phase == .began || (event.phase == [] && event.momentumPhase == []
                                    && event.timestamp - lastScrollTimestamp > 0.22) {
            swipeDistance = 0
            handledSwipe = false
            direction = SwipeDirection()
        }
        lastScrollTimestamp = event.timestamp
        if handledSwipe { return true }
        if overWebPage {
            direction.add(CGSize(width: event.scrollingDeltaX, height: event.scrollingDeltaY), precise: event.hasPreciseScrollingDeltas)
            guard direction.isSideways == true else { return false }
        }
        guard event.momentumPhase == [],
              event.phase == [] || event.phase == .began || event.phase == .changed,
              abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) * 1.5 else {
            return false
        }
        swipeDistance += event.scrollingDeltaX
        if abs(swipeDistance) >= (event.hasPreciseScrollingDeltas ? 35 : 1) {
            let point = convert(event.locationInWindow, from: nil)
            let distanceFromBottom = isFlipped ? bounds.maxY - point.y : point.y - bounds.minY
            let overFooter = distanceFromBottom <= IslandDashboardModule.footerHeight + IslandPlacement.edgeInset
            handledSwipe = onHorizontalSwipe?(swipeDistance > 0, overFooter) == true
            swipeDistance = 0
            return handledSwipe
        }
        return true
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        if event.trackingArea === hoverTracking { onHover?(true) }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if event.trackingArea === hoverTracking { onHover?(false) }
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { onDropTarget?(false) }

    override func draggingEnded(_ sender: NSDraggingInfo) { onDropTarget?(false) }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if ModuleCard.dragged(in: sender) != nil { return isOwnCard(sender) ? .move : [] }
        let mask = sender.draggingSourceOperationMask
        let operation: NSDragOperation = mask.contains(.link) ? .link : mask.intersection(.copy)
        let accepted = !operation.isEmpty && !fileURLs(from: sender).isEmpty
        onDropTarget?(accepted)
        return accepted ? operation : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingEntered(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onDropTarget?(false)
        if ModuleCard.dragged(in: sender) != nil { return isOwnCard(sender) }
        let urls = fileURLs(from: sender)
        guard !urls.isEmpty else { return false }
        onFilesDropped?(urls)
        return true
    }

    /// The Island already has every card, so one from a desktop module has nothing to do here.
    private func isOwnCard(_ sender: NSDraggingInfo) -> Bool {
        window != nil && (sender.draggingSource as? IslandCardDragView)?.home === window
    }

    private func fileURLs(from sender: NSDraggingInfo) -> [URL] {
        sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }
}

private final class IslandModulePanel: NSPanel {
    var onKey: ((NSEvent) -> Bool)?
    var onEscape: (() -> Void)?
    var onScroll: ((NSEvent) -> Bool)?
    override var canBecomeKey: Bool { !KeyboardReturn.isUnderway }

    override func sendEvent(_ event: NSEvent) {
        // Take keyboard focus on the click itself, before the hosting view handles it.
        if event.type == .leftMouseDown, !isKeyWindow { makeKey() }
        if event.type == .keyDown, !(firstResponder is NSTextView), onKey?(event) == true { return }
        if event.type == .scrollWheel, onScroll?(event) == true { return }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

@MainActor
final class IslandModuleController: NSObject {
    static let hoverPreference = "IslandOpenOnHover"
    static let rowPreference = "IslandCardRows"
    var onDisplayChanged: ((IslandDisplay) -> Void)?
    private var currentDisplay: IslandDisplay?
    static func rows(from defaults: UserDefaults = .standard) -> Int {
        let saved = defaults.integer(forKey: rowPreference)
        if (1...3).contains(saved) { return saved }
        return defaults.bool(forKey: "IslandUsesTwoRows") ? 2 : 1
    }
    static var opensOnHover: Bool {
        UserDefaults.standard.object(forKey: hoverPreference) as? Bool ?? true
    }

    private let state = IslandModuleState()
    private let playback = DesktopCardReadings.shared.playback
    private let weather = DesktopCardReadings.shared.weather
    private let bitcoin = DesktopCardReadings.shared.bitcoin
    private let news = DesktopCardReadings.shared.news
    private let selfie = IslandSelfieCamera()
    private let videoPlayer = SahurPlayer()
    private var lastWheel: TimeInterval = 0
    private var lastPlayerPoll = Date.distantPast
    private var lastBatteryRead = Date.distantPast
    private func updateBattery(idle: Bool = false) {
        guard idle || state.dashboardModules.contains(.battery),
              Date().timeIntervalSince(lastBatteryRead) >= (idle ? 30 : 10) else { return }
        lastBatteryRead = Date()
        Task { [weak self] in
            let readings = await DesktopCardReadings.shared.refreshBatteries(maxAge: idle ? 30 : 10)
            guard let self else { return }
            state.applyBatterySnapshot(readings)
            if state.presented && !panel.isVisible { presentPanel() }
        }
    }
    private var hoverTask: Task<Void, Never>?
    private var hoverTaskSuppressed = false
    private var interacting = false
    private var carryTask: Task<Void, Never>?
    private var trackingMenus = Set<ObjectIdentifier>()
    private var opening = false
    private var closingOnHover = false
    private var dropTask: Task<Void, Never>?
    private var confirmingDrop: Bool { state.dropConfirmation != nil }
    private var frameAnimation = 0
    private var animatingFrame = false
    private let panel = IslandModulePanel(contentRect: DesktopModule.dynamicIslandFrame,
        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private var clock: Timer?
    private var module: DesktopModule
    private var displayedFrame = CGRect.zero
    var onChange: ((DesktopModule) -> Void)?

    private let clipboard: IslandClipboard

    init(module: DesktopModule, clipboard: IslandClipboard) {
        self.module = module
        self.clipboard = clipboard
        super.init()
        state.files = module.files
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        applySpaceBehavior()
        let hostingView = IslandHostingView(rootView: IslandModuleView(state: state, clipboard: clipboard,
            playback: playback, weather: weather, bitcoin: bitcoin, news: news, selfie: selfie,
            paste: { [weak self] clip in self?.pastePlain(clip) ?? false },
            jump: { [weak self] in self?.jump($0) },
            keepOpen: { [weak self] in self?.keepDashboardOpen() },
            compactWidthChanged: { [weak self] in
                guard let self, panel.isVisible, !state.expanded else { return }
                layoutPanel(animated: true)
            },
            playSahur: { [weak self] id in
                guard let self, let screen = panel.screen ?? targetScreen else { return }
                if !state.pinned { collapse() }
                videoPlayer.show(id, below: displayedFrame, screen: screen)
            },
            openCompact: { [weak self] in self?.openCompact() },
            toggle: { [weak self] in self?.toggleExpanded() },
            togglePin: { [weak self] in self?.togglePin() },
            interactionChanged: { [weak self] in self?.setInteracting($0) },
            select: { [weak self] in self?.showPage($0, pin: false) },
            changeModules: { [weak self] in self?.changeDashboardModules($0) },
            toggleDoubleSize: { [weak self] in self?.toggleDoubleSize($0) },
            moveCard: { [weak self] in self?.moveCard($0, toPage: $1) },
            carryCard: { [weak self] in self?.carryCard($0) },
            dropCard: { [weak self] in self?.dropCard($0, by: $1) },
            removeFile: { [weak self] in self?.removeFile($0) }))
        NotificationCenter.default.addObserver(self,selector:#selector(capturing(_:)),name:.studioCapturing,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(receiveCapture(_:)),name:.studioCapture,object:nil)
        hostingView.registerForDraggedTypes([.fileURL, ModuleCard.pasteboardType])
        hostingView.onFilesDropped = { [weak self] in self?.addFiles($0) }
        hostingView.onHorizontalSwipe = { [weak self] positiveDelta, overFooter in
            self?.swipe(positiveDelta: positiveDelta, overFooter: overFooter) ?? false
        }
        hostingView.magnifies = { [weak self] in self?.state.magnifiesCards == true }
        hostingView.onHover = { [weak self] in self?.pointerChanged($0) }
        hostingView.onDropTarget = { [weak self] in self?.setFileDropTarget($0) }
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        panel.onScroll = { [weak hostingView, weak self] event in
            guard let self else { return false }
            // A web page scrolls up and down itself. It can fill most of the Island, so a sideways swipe still turns the page.
            if state.expanded, BrowserWebView.under(event) {
                return hostingView?.handleHorizontalScroll(event, overWebPage: true) ?? false
            }
            if !event.hasPreciseScrollingDeltas, event.scrollingDeltaY != 0,
               state.expanded, state.page == .status, state.dashboardGroupCount > 1, !interacting,
               !(panel.firstResponder is NSTextView) {
                if event.timestamp - lastWheel > 0.18 {
                    lastWheel = event.timestamp
                    return swipe(positiveDelta: event.scrollingDeltaY > 0, overFooter: false)
                }
                return true
            }
            return hostingView?.handleHorizontalScroll(event) ?? false
        }
        panel.onKey = { [weak self] event in
            guard let self, state.expanded, BrowserWebView.holding(panel.firstResponder) == nil else { return false }
            let flags = event.modifierFlags.intersection([.control, .command, .option])
            if flags == .command, let n = Int(event.charactersIgnoringModifiers ?? ""), (1...4).contains(n) {
                showPage(IslandPage.tabs[n-1]); return true
            }
            if state.page == .tray && isQuickLookKey(event) {
                NotificationCenter.default.post(name: .previewTraySelection, object: nil)
                return true
            }
            guard flags.isEmpty, state.page == .status else { return false }
            if state.dashboardModules.contains(.blockfall),
               state.blocks.handle(event.keyCode, repeating: event.isARepeat) { return true }
            if state.dashboardModules.contains(.glimmerBay),
               state.bay.handle(event.keyCode, repeating: event.isARepeat) { return true }
            if [123,124].contains(event.keyCode), state.dashboardGroupCount > 1 {
                return swipe(positiveDelta: event.keyCode == 123, overFooter: false)
            }
            if state.dashboardModules.contains(.calculator), let key = IslandCalculator.key(event.characters ?? "") {
                state.calculator.press(key); return true
            }
            return false
        }
        NotificationCenter.default.addObserver(self, selector: #selector(pauseGames),
            name: NSWindow.didResignKeyNotification, object: panel)
        NotificationCenter.default.addObserver(self, selector: #selector(menuBegan(_:)),
            name: NSMenu.didBeginTrackingNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(menuEnded(_:)),
            name: NSMenu.didEndTrackingNotification, object: nil)
        panel.onEscape = { [weak self] in
            guard let self, state.expanded else { return }
            toggleExpanded()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(placePanel),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        let timer = Timer(timeInterval: 1, target: self, selector: #selector(update),
                          userInfo: nil, repeats: true)
        timer.tolerance = 0.15
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }

    @objc private func pauseGames() {
        state.blocks.pause()
        state.bay.pause()
    }

    private func presentPanel() {
        placePanel()
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.orderFrontRegardless()
    }

    var screen: NSScreen? { panel.screen ?? targetScreen }

    func setVisible(_ visible: Bool) {
        state.presented = visible
        if !visible { state.life.playing = false; pauseGames() }
        if visible {
            guard !panel.isVisible else { return }
            playback.refresh()
            // Start the first read before ordering the window, even if the
            // dashboard has no battery card. An empty result is still ready.
            let style = StudioSettings.rotated(IslandRestStyle.saved, at: state.now)
            if state.needsInitialBattery(style: style, playing: playback.track?.playing == true) {
                updateBattery(idle: true)
                return
            }
            presentPanel()
        } else {
            selfie.turnOff()
            hoverTask?.cancel()
            dropTask?.cancel()
            state.dropConfirmation = nil
            if !state.pinned { state.expanded = false }
            state.dropTargeted = false
            interacting = false
            trackingMenus.removeAll()
            closingOnHover = false
            hoverTaskSuppressed = false
            LiveMeter.shared.setActive(false)
            videoPlayer.close()
            panel.orderOut(nil)
        }
    }

    func close() {
        state.presented = false
        state.life.playing = false
        pauseGames()
        selfie.turnOff()
        hoverTask?.cancel()
        dropTask?.cancel()
        LiveMeter.shared.setActive(false)
        clock?.invalidate()
        clock = nil
        NotificationCenter.default.removeObserver(self)
        videoPlayer.close()
        panel.close()
    }

    func rowPreferenceChanged() {
        state.swipeForward = nil
        let first = state.dashboardGroupStart
        state.collapsedWidth = .saved(.collapsed)
        state.dashboardRows = Self.rows()
        state.wide = CardLayout.savedWide
        state.doubled = CardLayout.savedDoubled
        state.locateCard(first)
        if state.page == .status && !state.dashboardModules.contains(.selfieCamera) { selfie.turnOff() }
        layoutPanel(animated: true)
    }

    func toggleDoubleSize(_ card: IslandDashboardModule) {
        UserDefaults.standard.set(!state.doubled.contains(card), forKey: CardLayout.doubleKey(card))
        state.swipeForward = nil
        state.doubled = CardLayout.savedDoubled
        // Other cards can move to the next page. Stay with the one that changed.
        if let index = state.dashboardSelection.firstIndex(of: card) { state.locateCard(index) }
        pauseGames()
        updateBattery()
        if !state.dashboardModules.contains(.selfieCamera) { selfie.turnOff() }
        layoutPanel(animated: true)
    }

    private func applySpaceBehavior() {
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle,
            UserDefaults.standard.bool(forKey: "HideInFullscreen") ? .fullScreenNone : .fullScreenAuxiliary]
    }

    func appearancePreferenceChanged() {
        applySpaceBehavior()
        layoutPanel(animated: false)
    }

    func hoverPreferenceChanged() {
        hoverTask?.cancel()
        if state.expanded && !state.pinned && !Self.opensOnHover && !confirmingDrop {
            collapse()
        }
    }

    private func openCompact() {
        guard !state.expanded else { return }
        if IslandLive.shared.notice?.icon=="calendar",let index=state.dashboardSelection.firstIndex(of:.calendar) {
            state.locateCard(index)
            showPage(.status)
            return
        }
        showPage(defaultPage())
    }

    func toggleExpanded() {
        if state.expanded {
            collapse()
        } else {
            showPage(defaultPage())
        }
    }

    private func togglePin() {
        state.pinned.toggle()
        if state.pinned {
            hoverTask?.cancel()
            panel.makeKey()
        } else {
            scheduleHoverClose()
        }
    }

    @objc private func menuBegan(_ note: Notification) {
        guard state.expanded, let menu = note.object as? NSMenu else { return }
        trackingMenus.insert(ObjectIdentifier(menu))
        hoverTask?.cancel()
    }

    @objc private func menuEnded(_ note: Notification) {
        guard let menu = note.object as? NSMenu,
              trackingMenus.remove(ObjectIdentifier(menu)) != nil else { return }
        if trackingMenus.isEmpty { scheduleHoverClose() }
    }

    private func collapse(fromHover: Bool = false) {
        closingOnHover = fromHover
        trackingMenus.removeAll()
        pauseGames()
        selfie.turnOff()
        hoverTask?.cancel()
        state.pinned = false
        state.swipeForward = nil
        state.expanded = false
        interacting = false
        hoverTaskSuppressed = !fromHover && panel.frame.contains(NSEvent.mouseLocation)
        layoutPanel(animated: true)
    }

    func preferencesChanged() {
        let selected=state.dashboardModules.first
        state.dashboardSelection = IslandOptions.cards
        rowPreferenceChanged()
        if let selected,let index=state.dashboardSelection.firstIndex(of:selected) { state.locateCard(index) }
        appearancePreferenceChanged()
        hoverPreferenceChanged()
        state.objectWillChange.send()
    }

    private func jump(_ index: Int) {
        guard index != state.dashboardGroup, (0..<state.dashboardGroupCount).contains(index) else { return }
        state.swipeForward = index > state.dashboardGroup
        pauseGames()
        state.dashboardGroup = index
        updateBattery()
        if !state.dashboardModules.contains(.selfieCamera) { selfie.turnOff() }
        // A page with a double-size card can be taller than the others.
        layoutPanel(animated: true)
    }

    /// Puts a card on another page and shows it there. The new order is saved separately.
    @discardableResult
    private func turnPage(with card: IslandDashboardModule, to page: Int) -> Bool {
        guard page != state.dashboardGroup, let position = state.dashboardModules.firstIndex(of: card),
              let order = CardLayout.moving(card, toPage: page, near: position, in: state.dashboardSelection,
                                            rows: state.dashboardRows, wide: state.wide, doubled: state.doubled) else { return false }
        state.dashboardSelection = order
        jump(page)
        return true
    }

    private func moveCard(_ card: IslandDashboardModule, toPage page: Int) {
        if turnPage(with: card, to: page) { saveCardOrder() }
    }

    private var carryTarget: IslandCardCarry.Target? {
        guard state.expanded, state.page == .status else { return nil }
        return IslandCardCarry.target(at: NSEvent.mouseLocation, in: panel.frame, grid: state.expandedWidth.grid,
                                      page: state.dashboardGroup, count: state.dashboardGroupCount)
    }

    /// Follows a dragged card, and turns the page when it is held at a side or over a page dot.
    private func carryCard(_ card: IslandDashboardModule) {
        guard let center = state.cardCenter(card) else { return }
        state.carry = IslandCardCarry(card: card, order: state.dashboardSelection, page: state.dashboardGroup, center: center)
        carryTask?.cancel()
        carryTask = Task { [weak self] in
            var held: IslandCardCarry.Target?
            var since = Date()
            while !Task.isCancelled {
                // The drag reports nothing while the pointer is still.
                try? await Task.sleep(for: .milliseconds(40))
                guard let self, !Task.isCancelled else { return }
                let target = carryTarget
                if target != held {
                    held = target
                    since = Date()
                    state.carryTarget = target?.page
                } else if let target, Date().timeIntervalSince(since) >= target.delay {
                    turnPage(with: card, to: target.page)
                    held = nil
                    state.carryTarget = nil
                }
            }
        }
    }

    /// Saves the card where it was dropped, or puts it back if it was dropped outside the Island.
    private func dropCard(_ card: IslandDashboardModule, by delta: CGSize?) {
        carryTask?.cancel()
        carryTask = nil
        guard let carry = state.carry else { return }
        let moved: Bool = state.carriedAway != nil
        let translation: CGSize? = delta.map { state.dragTranslation($0, of: card) }
        let target = carryTarget
        state.carry = nil
        state.carryTarget = nil
        guard let translation, state.expanded, state.page == .status,
              let index = state.dashboardModules.firstIndex(of: card) else {
            if moved {
                state.dashboardSelection = IslandOptions.cards
                jump(min(carry.page, state.dashboardGroupCount - 1))
            }
            return
        }
        // A quick drop on a dot counts too.
        if let target, target.isDot, turnPage(with: card, to: target.page) {
            saveCardOrder()
            return
        }
        let destination = CardLayout.destination(state.dashboardModules, from: index, delta: translation,
                                                 rows: state.dashboardRows, wide: state.wide, doubled: state.doubled,
                                                 cardWidth: state.expandedWidth.card)
        let modules = IslandDashboardModule.moving(state.dashboardModules, from: index, to: destination)
        if moved || modules != state.dashboardModules { changeDashboardModules(modules) }
    }

    private func swipe(positiveDelta: Bool, overFooter: Bool) -> Bool {
        if state.expanded {
            guard !interacting else { return false }
            let forward = !positiveDelta
            if state.page == .status && !overFooter && state.dashboardGroupCount > 1 {
                let count = state.dashboardGroupCount
                let offset = forward ? 1 : -1
                jump((state.dashboardGroup + offset + count) % count)
                state.swipeForward = forward
            } else {
                showPage(state.page.nextTab(forward: forward), pin: false, swipeForward: forward)
            }
            return true
        }
        guard playback.canControl, !confirmingDrop, !state.dropTargeted, state.end == nil, !state.finished,
              playback.track?.playing == true || state.compactRetainsPlayback else { return false }
        playback.send(positiveDelta ? .next : .previous)
        return true
    }

    private func defaultPage() -> IslandPage {
        if state.dropTargeted || confirmingDrop { return .tray }
        if state.end != nil || state.finished { return .focus }
        return IslandPage.preferred()
    }

    private func pointerChanged(_ inside: Bool) {
        hoverTask?.cancel()
        if !inside {
            hoverTaskSuppressed = false
            scheduleHoverClose()
            return
        }
        guard Self.opensOnHover, !hoverTaskSuppressed, !state.expanded, !state.dropTargeted, !confirmingDrop else { return }
        let reversing = closingOnHover && animatingFrame
        let delay = UserDefaults.standard.integer(forKey: "HoverOpen")
        hoverTask = Task { [weak self] in
            // Sample the end of the dwell interval, so crossing the menu bar
            // doesn't open the panel while the pointer is still moving.
            if !reversing {
                let sample = min(80, max(1, delay))
                try? await Task.sleep(for: .milliseconds(max(0, delay - sample)))
                while !Task.isCancelled {
                    let start = NSEvent.mouseLocation
                    try? await Task.sleep(for: .milliseconds(sample))
                    guard !Task.isCancelled, let self, panel.isVisible,
                          panel.frame.contains(NSEvent.mouseLocation) else { return }
                    if IslandPlacement.settled(from: start, to: NSEvent.mouseLocation),
                       NSEvent.pressedMouseButtons == 0 { break }
                }
            }
            guard let self, !Task.isCancelled, panel.isVisible, !state.expanded,
                  !state.dropTargeted, !confirmingDrop, Self.opensOnHover,
                  panel.frame.contains(NSEvent.mouseLocation) else { return }
            closingOnHover = false
            state.swipeForward = nil
            destination = NSWorkspace.shared.frontmostApplication
            state.page = defaultPage()
            state.expanded = true
            if state.page == .status { updateBattery() }
            layoutPanel(animated: true)
        }
    }

    private var canHoverClose: Bool {
        state.expanded && !state.pinned && !interacting && trackingMenus.isEmpty &&
            !confirmingDrop && !state.dropTargeted && !panel.frame.contains(NSEvent.mouseLocation)
    }

    private func scheduleHoverClose() {
        hoverTask?.cancel()
        guard canHoverClose else { return }
        let delay = UserDefaults.standard.integer(forKey: "HoverClose")
        let wait = opening ? min(70, delay) : delay
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(wait))
            // Native controls may track outside the window until mouse-up.
            while !Task.isCancelled && NSEvent.pressedMouseButtons != 0 {
                try? await Task.sleep(for: .milliseconds(60))
            }
            guard let self, !Task.isCancelled, panel.isVisible, canHoverClose else { return }
            collapse(fromHover: true)
        }
    }

    private func setInteracting(_ active: Bool) {
        interacting = active
        if active { hoverTask?.cancel() }
        else { scheduleHoverClose() }
    }

    private func setFileDropTarget(_ active: Bool) {
        guard state.dropTargeted != active else { return }
        state.dropTargeted = active
        if active { hoverTask?.cancel() }
        else { scheduleHoverClose() }
    }

    private var destination: NSRunningApplication?
    private func pastePlain(_ clip: IslandClipboard.Clip) -> Bool {
        clipboard.copy(clip)
        let board = NSPasteboard.general.changeCount
        guard AXIsProcessTrusted(), let app = destination, !app.isTerminated, app != NSRunningApplication.current,
              let down = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: false) else { return false }
        collapse()
        guard app.activate() else { return false }
        down.flags = .maskCommand
        up.flags = .maskCommand
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard app.isActive, NSPasteboard.general.changeCount == board else { return }
            down.postToPid(app.processIdentifier)
            up.postToPid(app.processIdentifier)
        }
        return true
    }

    func showClipboard() {
        setVisible(true)
        showPage(.clipboard)
    }

    private func showPage(_ page: IslandPage, pin: Bool = true, swipeForward: Bool? = nil) {
        if let app = NSWorkspace.shared.frontmostApplication, app != NSRunningApplication.current { destination = app }
        else if !state.expanded { destination = nil }
        if state.page != page { selfie.turnOff(); pauseGames() }
        hoverTask?.cancel()
        if pin { state.pinned = true }
        state.swipeForward = swipeForward
        state.page = page
        if IslandPage.tabs.contains(page), UserDefaults.standard.bool(forKey: "IslandRememberTab"),
           !confirmingDrop && !state.dropTargeted {
            UserDefaults.standard.set(page.rawValue, forKey: "IslandLastTab")
        }
        state.expanded = true
        if state.page == .status { updateBattery() }
        if state.presented && !panel.isVisible {
            // A shortcut can open a page while the first battery read is in flight.
            presentPanel()
        } else {
            layoutPanel(animated: true)
        }
        panel.makeKey()
    }

    private func keepDashboardOpen() {
        guard !state.pinned || !panel.isKeyWindow else { return }
        showPage(state.page)
    }

    private func changeDashboardModules(_ modules: [IslandDashboardModule]) {
        if !modules.contains(.selfieCamera) { selfie.turnOff() }
        state.dashboardSelection = IslandDashboardModule.preservingHiddenSlots(visible: modules,
            stored: state.dashboardSelection, startingAt: state.dashboardGroupStart)
        state.dashboardGroup = min(state.dashboardGroup,state.dashboardGroupCount - 1)
        saveCardOrder()
        showPage(.status, pin: false)
        scheduleHoverClose()
    }

    private func saveCardOrder() {
        let key = IslandDashboardModule.preference
        let previous = IslandDashboardModule.restored(from: UserDefaults.standard.stringArray(forKey: key))
        let completeOrder = previous + IslandDashboardModule.available.filter { !previous.contains($0) }
        let selection = IslandDashboardModule.storedOrder(state.dashboardSelection, previous: completeOrder)
        UserDefaults.standard.set(selection.map(\.rawValue), forKey: key)
    }

    @objc private func capturing(_ note:Notification) { panel.alphaValue = note.object as? Bool == true ? 0 : 1 }

    @objc private func receiveCapture(_ note:Notification) {
        guard let url = note.object as? URL else { return }
        addFiles([url])
        // A desktop module can take the capture while the Island is hidden; leave it closed.
        if state.presented { showPage(.tray) }
    }

    private func addFiles(_ urls: [URL]) {
        let count = module.files.count
        module.add(urls)
        let added = module.files.count - count
        if added > 0 {
            state.files = module.files
            onChange?(module)
        }
        state.dropTargeted = false
        state.dropConfirmation = added == 0 ? "Already in Tray" : added == 1 ? "1 item added" : "\(added) items added"
        if state.presented && state.expanded { showPage(.tray, pin: false) }
        dropTask?.cancel()
        dropTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard let self, !Task.isCancelled else { return }
            state.dropConfirmation = nil
            scheduleHoverClose()
        }
    }

    private func removeFile(_ file: FileLink) {
        module.files.removeAll { $0.id == file.id }
        state.files = module.files
        onChange?(module)
    }

    private var targetScreen: NSScreen? {
        if UserDefaults.standard.bool(forKey: "FollowPointer") {
            if state.expanded, let screen = panel.screen { return screen }
            return NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.screens.first
        }
        return NSScreen.screens.first
    }

    @objc private func placePanel() { layoutPanel(animated: false) }

    private func layoutPanel(animated: Bool) {
        guard let primary = targetScreen else { return }
        let display = IslandDisplay(primary)
        if currentDisplay != display {
            currentDisplay = display
            onDisplayChanged?(display)
        }
        let notch = IslandDisplayMode.saved().usesNotch(on: display)
        if state.notch != notch { state.notch = notch }
        if state.cameraHousingWidth != display.cameraHousingWidth { state.cameraHousingWidth = display.cameraHousingWidth }
        let level: NSWindow.Level = display.systemIsland ? .floating : .statusBar
        if panel.level != level { panel.level = level }
        let cameraInset = display.clearance
        let contentInset = state.notch ? cameraInset : 0
        if state.notchContentInset != contentInset { state.notchContentInset = contentInset }
        let collapsed = DesktopModule.dynamicIslandFrame.size
        let cardsWidth = state.dashboardContentWidth
        let cardsHeight = state.dashboardContentHeight + IslandDashboardModule.footerHeight
        let notchGutters = state.notch ? 2 * IslandPlacement.expandedNotchGutter : 0
        let compactWidth = state.compactWidth(track: playback.track, notice: IslandLive.shared.notice)
        let width = state.expanded ? max(465, cardsWidth) + notchGutters :
            IslandPlacement.compactWidth(preferred: state.collapsedWidth, content: compactWidth,
                cameraWidth: display.cameraHousingWidth, notch: notch)
        let horizontalInsets = notchGutters + 2 * (state.dashboardHorizontalInset + IslandPlacement.edgeInset)
        let previewWidth = max(0, min(state.expandedWidth.grid, primary.frame.width - horizontalInsets))
        let cameraHeight = previewWidth * 0.75
            + 2 * IslandDashboardModule.dashboardInset + IslandDashboardModule.footerHeight
        let expandedHeight: CGFloat = switch state.page {
        case .camera: max(cardsHeight, cameraHeight)
        case .tray, .clipboard: max(330, cardsHeight)
        case .playback, .focus: 222
        default: cardsHeight
        }
        let height = state.expanded ? expandedHeight : collapsed.height
        let frame = IslandPlacement.frame(for: CGSize(width: width, height: height), in: primary.frame,
                                          scale: primary.backingScaleFactor,
                                          cameraInset: cameraInset, notch: state.notch)
        if state.expanded {
            let size = IslandPlacement.contentSize(in: frame, cameraInset: cameraInset, notch: state.notch)
            if state.expandedContentSize != size { state.expandedContentSize = size }
        }
        guard frame != displayedFrame || (!animatingFrame && frame != panel.frame) else { return }
        let resizingCompact = !state.expanded && displayedFrame.height == frame.height
        opening = state.expanded && displayedFrame.height < frame.height && !resizingCompact
        if state.expanded { closingOnHover = false }
        displayedFrame = frame
        frameAnimation += 1
        let generation = frameAnimation
        let animate = animated && UserDefaults.standard.bool(forKey: "IslandMotion") && panel.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        animatingFrame = true
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                // AppKit retargets the in-flight frame animation from its current position.
                context.duration = state.expanded ? 0.27 : (resizingCompact ? 0.18 : 0.20)
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.24, 0.75, 0.22, 1)
                panel.animator().setFrame(frame, display: true)
            } completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self, self.frameAnimation == generation else { return }
                    self.animatingFrame = false
                    self.opening = false
                    self.closingOnHover = false
                }
            }
        } else {
            panel.setFrame(frame, display: true)
            animatingFrame = false
            opening = false
            closingOnHover = false
        }
    }

    @objc private func update() {
        if state.presented && !state.expanded && !animatingFrame && panel.screen != targetScreen { placePanel() }
        guard state.presented || state.end != nil || state.finished else { return }
        let wasFinished = state.finished
        state.tick()
        if state.finished && !wasFinished { NSSound.beep() }
        if !panel.isOnActiveSpace { LiveMeter.shared.setActive(false); pauseGames() }
        if panel.isVisible && panel.isOnActiveSpace {
            playback.pollOutput(at: state.now)
            if playback.track?.playing == true || state.now.timeIntervalSince(lastPlayerPoll) >= 3 {
                lastPlayerPoll = state.now
                playback.refresh()
            }
            let style = StudioSettings.rotated(IslandRestStyle.saved, at: state.now)
            let showingAudio = style.usesAudio && !state.expanded && !state.dropTargeted
                && state.dropConfirmation == nil && state.end == nil && !state.finished
            IslandLive.shared.update(now: state.now, playing: playback.track?.playing == true || playback.hasSystemOutput, showingAudio: showingAudio)
            state.observePlayback(isPlaying: playback.track?.playing == true, hasTrack: playback.track != nil, at: state.now)
            if state.atRest(playing: playback.track?.playing == true) {
                switch style {
                case .weather: weather.refresh()
                case .bitcoin: bitcoin.refreshTicker()
                case .battery: updateBattery(idle: true)
                case .led: weather.refresh(); bitcoin.refreshTicker()
                case .clock, .calendar, .network, .life, .moon, .scope, .spectrum, .daylight, .mempool: break
                }
            } else if state.expanded && state.page == .status {
                if state.dashboardModules.contains(.weather) { weather.refresh() }
                if state.dashboardModules.contains(.bitcoin) { bitcoin.refresh() }
                if state.dashboardModules.contains(.news) { news.refresh() }
                updateBattery()
            }
        }
    }
}
