import SwiftUI

enum CardLayout {
    typealias Card = IslandDashboardModule
    static var savedWide: Set<Card> {
        Set(Card.available.filter { UserDefaults.standard.bool(forKey: "Wide." + $0.rawValue) })
    }
    /// Cards enlarged to the space of four on the Island. Each card module keeps its own list.
    static var savedDoubled: Set<Card> {
        Set(Card.available.filter { UserDefaults.standard.bool(forKey: doubleKey($0)) })
    }
    static func doubleKey(_ card: Card) -> String { "Double." + card.rawValue }
    static func override(_ item: Card) -> IslandTheme? {
        IslandTheme(rawValue: UserDefaults.standard.string(forKey: "Surface." + item.rawValue) ?? "")
    }
    static func slots(_ cards: [Card], wide: Set<Card>) -> [Int] {
        var cursor = 0
        return cards.map { card in
            let double = wide.contains(card)
            if double && cursor % 3 == 2 { cursor += 1 }
            defer { cursor += double ? 2 : 1 }
            return cursor
        }
    }

    /// The cells a card covers, counted from the top left of the page.
    struct Place: Equatable {
        var column: Int
        var row: Int
        var columns = 1
        var rows = 1
        var center: CGPoint { CGPoint(x: CGFloat(column) + CGFloat(columns) / 2, y: CGFloat(row) + CGFloat(rows) / 2) }
    }

    /// A page with a double-size card always has room for its two rows.
    static func rows(_ page: [Card], rows: Int, doubled: Set<Card>) -> Int {
        max(page.contains(where: doubled.contains) ? 2 : 1, rows)
    }

    /// Where each card of a page goes, or nil if they don't all fit. A page holds one double-size card,
    /// placed by how many cards come before it, and the others fill the cells around it in order.
    static func places(_ page: [Card], rows: Int, wide: Set<Card>, doubled: Set<Card>) -> [Place]? {
        let columns = Card.columns
        let height: Int = Self.rows(page, rows: rows, doubled: doubled)
        let large: [Int] = page.indices.filter { doubled.contains(page[$0]) }
        guard let first = large.first else {
            let result: [Place] = zip(page, slots(page, wide: wide)).map { card, slot in
                Place(column: slot % columns, row: slot / columns, columns: wide.contains(card) ? 2 : 1)
            }
            return result.allSatisfy { $0.row < height } ? result : nil
        }
        guard large.count == 1 else { return nil }
        let double = Place(column: first % columns == 0 ? 0 : columns - 2, row: min(first / columns, height - 2), columns: 2, rows: 2)
        var free = Set(0..<(columns * height))
        for row in 0..<2 {
            for column in 0..<2 { free.remove((double.row + row) * columns + double.column + column) }
        }
        var result: [Place] = []
        for card in page {
            if doubled.contains(card) { result.append(double); continue }
            let span = wide.contains(card) ? 2 : 1
            let fits = free.sorted().first { cell in
                span == 1 || (cell % columns < columns - 1 && free.contains(cell + 1))
            }
            guard let cell = fits else { return nil }
            for taken in cell..<(cell + span) { free.remove(taken) }
            result.append(Place(column: cell % columns, row: cell / columns, columns: span))
        }
        return result
    }

    static func pages(_ cards: [Card], rows: Int, wide: Set<Card>, doubled: Set<Card>) -> [[Card]] {
        guard cards.contains(where: doubled.contains) else { return pages(cards, rows: rows, wide: wide) }
        var pages: [[Card]] = [[]]
        for card in cards {
            let page: [Card] = pages[pages.count - 1] + [card]
            if page.count == 1 || places(page, rows: rows, wide: wide, doubled: doubled) != nil {
                pages[pages.count - 1] = page
            } else {
                pages.append([card])
            }
        }
        return pages
    }

    /// The order with a card moved to another page, as near as possible to a position there. The other cards
    /// keep their order and shift along to make room. Nil if the card can't be on that page.
    static func moving(_ card: Card, toPage page: Int, near position: Int, in cards: [Card],
                       rows: Int, wide: Set<Card>, doubled: Set<Card>) -> [Card]? {
        guard cards.contains(card) else { return nil }
        let others: [Card] = cards.filter { $0 != card }
        var best: [Card]?
        var nearest = Int.max
        for index in 0...others.count {
            var order = others
            order.insert(card, at: index)
            let pages: [[Card]] = Self.pages(order, rows: rows, wide: wide, doubled: doubled)
            guard pages.indices.contains(page), let slot = pages[page].firstIndex(of: card) else { continue }
            let distance = abs(slot - position)
            if distance < nearest { best = order; nearest = distance }
        }
        return best
    }

    /// The position in the page that brings a dragged card closest to where it is held.
    static func destination(_ cards: [Card], from index: Int, delta: CGSize, rows: Int, wide: Set<Card>, doubled: Set<Card>,
                            cardWidth: CGFloat = IslandWidth.medium.card) -> Int {
        guard cards.contains(where: doubled.contains) else {
            return destination(cards, from: index, delta: delta, wide: wide, cardWidth: cardWidth)
        }
        guard cards.indices.contains(index),
              let start = places(cards, rows: rows, wide: wide, doubled: doubled)?[index].center else { return index }
        let x: CGFloat = start.x + delta.width / (cardWidth + Card.cardSpacing)
        let y: CGFloat = start.y + delta.height / (Card.cardHeight + Card.cardSpacing)
        var best = index
        var nearest: CGFloat = hypot(x - start.x, y - start.y)
        // Several positions can share a place. Starting from the card's own avoids changing the order for nothing.
        for target in cards.indices.sorted(by: { abs($0 - index) < abs($1 - index) }) {
            let moved = Card.moving(cards, from: index, to: target)
            guard let center = places(moved, rows: rows, wide: wide, doubled: doubled)?[target].center else { continue }
            let distance: CGFloat = hypot(x - center.x, y - center.y)
            if distance < nearest - 0.01 { best = target; nearest = distance }
        }
        return best
    }

    static func pages(_ cards: [Card], rows: Int, wide: Set<Card>) -> [[Card]] {
        var pages: [[Card]] = [[]]
        var used = 0
        for card in cards {
            let span = wide.contains(card) ? 2 : 1
            if span == 2 && used % 3 == 2 { used += 1 }
            if used + span > 3 * max(1, rows) {
                pages.append([])
                used = 0
            }
            pages[pages.count - 1].append(card)
            used += span
        }
        return pages
    }
    static func destination(_ cards: [Card], from index: Int, delta: CGSize, wide: Set<Card>, cardWidth: CGFloat = IslandWidth.medium.card) -> Int {
        guard !wide.isEmpty else { return Card.destination(from: index, count: cards.count, translation: delta, cardWidth: cardWidth) }
        let positions = slots(cards, wide: wide)
        guard positions.indices.contains(index) else { return index }
        let x = CGFloat(positions[index] % 3) + delta.width / (cardWidth + Card.cardSpacing)
        let y = CGFloat(positions[index] / 3) + delta.height / (Card.cardHeight + Card.cardSpacing)
        func distance(_ i: Int) -> CGFloat {
            abs(x - CGFloat(positions[i] % 3)) + 3 * abs(y - CGFloat(positions[i] / 3))
        }
        return positions.indices.min { distance($0) < distance($1) } ?? index
    }
}

enum StudioColor {
    static func read(_ key: String, fallback: UInt32) -> Color {
        let value = UserDefaults.standard.object(forKey: key) as? NSNumber
        return Color(nsColor: ModuleBackground.Color(hex: value?.uint32Value ?? fallback).appKitColor)
    }
    static func number(_ color: Color) -> Int {
        guard let c = NSColor(color).usingColorSpace(.sRGB) else { return 0 }
        return (Int(c.redComponent * 255) << 16) | (Int(c.greenComponent * 255) << 8) | Int(c.blueComponent * 255)
    }
}

/// Decides when panels take on the Island's theme. Opening the app is not a change,
/// so a theme chosen for one panel is kept until the Island's theme next changes.
struct ThemeSync {
    private var started = false
    private var last: ModuleTheme?

    mutating func update(_ shared: ModuleTheme?) -> ModuleTheme? {
        defer { started = true; last = shared }
        return started && last != shared ? shared : nil
    }
}

enum StudioSettings {
    static func migrateRetiredTheme(in defaults: UserDefaults) {
        let keys = [IslandTheme.key, "NightSurface", "NewTheme"] +
            IslandDashboardModule.allCases.map { "Surface." + $0.rawValue }
        for key in keys {
            guard let name = defaults.string(forKey: key), let next = ModuleTheme.retired[name] else { continue }
            defaults.set(next.rawValue, forKey: key)
        }
    }

    static func effective(_ base: IslandTheme, at date: Date) -> IslandTheme {
        let d = UserDefaults.standard
        guard d.bool(forKey: "AutoSurface") else { return base }
        let hour = Calendar.current.component(.hour, from: date)
        let day = (d.object(forKey: "DayHour") as? Int) ?? 7
        let night = (d.object(forKey: "NightHour") as? Int) ?? 19
        let light = day <= night ? hour >= day && hour < night : hour >= day || hour < night
        return light ? base : IslandTheme(rawValue: d.string(forKey: "NightSurface") ?? "") ?? .macOSDark
    }
    static func rotated(_ style: IslandRestStyle, at date: Date) -> IslandRestStyle {
        let d = UserDefaults.standard
        guard d.bool(forKey: "RotateRest") else { return style }
        let available = IslandRestStyle.allCases.filter {
            d.object(forKey: "Cycle." + $0.rawValue) as? Bool ?? !$0.visualization
        }
        guard !available.isEmpty else { return style }
        return available[
            Int(date.timeIntervalSince1970) / max(5, d.object(forKey: "CycleTime") as? Int ?? 15) % available.count
        ]
    }
}

struct CardOptions: View {
    private static let showWidthControl = false
    let card: IslandDashboardModule
    let changed: () -> Void
    @AppStorage private var wide: Bool
    @AppStorage private var surface: String
    init(card: IslandDashboardModule, changed: @escaping () -> Void) {
        self.card = card
        self.changed = changed
        _wide = AppStorage(wrappedValue: false, "Wide." + card.rawValue)
        _surface = AppStorage(wrappedValue: "", "Surface." + card.rawValue)
    }
    var body: some View {
        if Self.showWidthControl {
            Toggle("2×", isOn: $wide).toggleStyle(.checkbox).help("Double width")
                .onChange(of: wide) { changed() }
        }
        Picker("Card theme", selection: $surface) {
            Text("Inherit").tag("")
            ForEach(IslandTheme.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
        }.labelsHidden().frame(width: 108).onChange(of: surface) { changed() }
    }
}

struct StudioAppearance: View {
    let changed: () -> Void
    @AppStorage("StudioGlass") var glass = 1.0
    @AppStorage("AutoSurface") var automatic = false
    @AppStorage("NightSurface") var night = IslandTheme.macOSDark
    @AppStorage("DayHour") var dayHour = 7
    @AppStorage("NightHour") var nightHour = 19
    @AppStorage("StudioStart") var start = 0x13385e
    @AppStorage("StudioEnd") var end = 0x4a275e
    @AppStorage("StudioAccent") var accent = 0x65ffe1
    func color(_ value: Binding<Int>) -> Binding<Color> {
        Binding(
            get: { Color(nsColor: ModuleBackground.Color(hex: UInt32(clamping: value.wrappedValue)).appKitColor) },
            set: {
                value.wrappedValue = StudioColor.number($0)
                changed()
            })
    }
    var body: some View {
        Slider(value: $glass, in: 0.35...1) { Text("Card opacity") }
        DisclosureGroup("Custom gradient") {
            ColorPicker("Start", selection: color($start), supportsOpacity: false)
            ColorPicker("End", selection: color($end), supportsOpacity: false)
            ColorPicker("Accent", selection: color($accent), supportsOpacity: false)
            Text("Choose Custom for the Island or an individual card. Dark backgrounds work best.").font(.system(size: 11))
        }
        Toggle("Use a different theme at night", isOn: $automatic)
        if automatic {
            Picker("Night theme", selection: $night) {
                ForEach(IslandTheme.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            Stepper("Day starts at \(dayHour):00", value: $dayHour, in: 0...23)
            Stepper("Night starts at \(nightHour):00", value: $nightHour, in: 0...23)
        }
    }
}

struct StudioNotchSettings: View {
    @ObservedObject private var live = IslandLive.shared
    @ObservedObject private var meter = LiveMeter.shared
    @AppStorage("RotateRest") var rotate = false
    @AppStorage("CycleTime") var seconds = 15
    @AppStorage("ShowAgenda") var agenda = false
    @AppStorage("ShowLevels") var levels = false
    @AppStorage("ShowPower") var power = false
    @AppStorage("ShowAirPods") var pods = false
    @AppStorage("DownloadNotices") var downloads = false
    @AppStorage("ShowTransfer") var transfers = true
    @AppStorage("ShowSports") var sports = false
    @AppStorage("SystemPlayback") var systemPlayback = true
    @AppStorage("YouTubeTitle") var youtubeTitle = false
    @AppStorage("LiveBars") var visual = false
    @AppStorage(IslandRestStyle.key) private var restStyle = IslandRestStyle.calendar
    @AppStorage("Cycle.Audio Spectrum") private var cycleSpectrum = false
    @AppStorage("Cycle.Oscilloscope") private var cycleScope = false
    @AppStorage("TeamCode") var team = "TOR"
    @AppStorage("TeamLeague") var league = "hockey/nhl"
    var body: some View {
        Section("At Rest") {
            Toggle("Rotate displays", isOn: $rotate)
            if rotate {
                Stepper("Every \(seconds) seconds", value: $seconds, in: 5...300, step: 5)
                ForEach(IslandRestStyle.allCases, id: \.self) { style in CycleOption(style: style) }
                Text("Audio Spectrum and Oscilloscope use system audio capture when displayed.").font(.system(size: 11))
            }
        }
        Section("Live activity") {
            Toggle("Next Up • next 15 minutes", isOn: $agenda)
                .onChange(of: agenda) { if agenda { Agenda.shared.connect(false) } }
            Toggle("Volume and display brightness", isOn: $levels)
            Toggle("Charging animation", isOn: $power)
            Toggle("AirPods connection and battery", isOn: $pods)
            Toggle("File move progress", isOn: $transfers)
            Toggle("Show active downloads and new files in Downloads",isOn:$downloads)
            Toggle("Show other apps in Now Playing", isOn: $systemPlayback)
            if systemPlayback {
                Toggle("Show front YouTube tab title", isOn: $youtubeTitle)
                if youtubeTitle {
                    Text("Uses Safari or Chrome Automation to check the front tab while the browser outputs audio. A background tab may be the one playing.").font(.system(size: 11))
                }
            }
            Toggle("Live system audio spectrum during playback", isOn: $visual)
            if visual || restStyle.usesAudio || (rotate && (cycleSpectrum || cycleScope)) || !meter.status.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    if meter.needsAccess {
                        Text("Live audio needs Screen & System Audio Recording access for this copy of Desktop Modules. If it’s already listed, remove the old entry, add this app again and relaunch.")
                            .font(.system(size: 11))
                        Button("Request Recording Access…") { meter.requestAccess() }
                    } else {
                        Text(meter.status.isEmpty ? "Live audio levels are processed on this Mac." : meter.status)
                            .font(.system(size: 11))
                    }
                }
                .onAppear { meter.refreshAccess() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    meter.refreshAccess()
                }
            }
            Toggle("Live scores", isOn: $sports)
            if sports {
                Picker("League", selection: $league) {
                    ForEach(
                        ["hockey/nhl", "baseball/mlb", "basketball/nba", "football/nfl", "soccer/eng.1"],
                        id: \.self
                    ) { Text($0.split(separator: "/").last!.uppercased()).tag($0) }
                }
                TextField("Team abbreviation", text: $team)
                Text("ESPN • " + live.sportsStatus).font(.system(size: 11))
            }
        }
    }
}
private struct CycleOption: View {
    let style: IslandRestStyle
    @AppStorage var included: Bool
    init(style: IslandRestStyle) {
        self.style = style
        _included = AppStorage(wrappedValue: !style.visualization, "Cycle." + style.rawValue)
    }
    var body: some View { Toggle(style.rawValue, isOn: $included) }
}
