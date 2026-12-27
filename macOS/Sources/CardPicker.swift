import AppKit
import ImageIO
import SwiftUI

/// The picker's tabs. Every available card belongs to exactly one, which the self-test checks.
enum CardCategory: String, CaseIterable, Identifiable {
    case everyday = "Everyday"
    case mac = "Mac"
    case money = "Money"
    case music = "Music"
    case games = "Games"
    case create = "Create"
    case calm = "Calm"
    case fidget = "Fidget"

    var id: Self { self }

    var cards: [ModuleCard] {
        switch self {
        case .everyday: return [.weather, .worldClock, .calendar, .reminders, .notepad, .kitchenTimer, .calculator, .convert, .tipSplitter, .news, .browser]
        case .mac: return [.battery, .monitor, .internet, .launch, .downloads, .capture, .selfieCamera, .stackReader]
        case .money: return [.bitcoin, .mempool, .stocks, .whitePaper]
        case .music: return [.playback, .mixer, .radio, .beatBox, .pocketSynth, .metronome, .musicBox]
        case .games: return [.sweets, .blockfall, .golf, .minefield, .diceTray, .honeyRoad, .glimmerBay,
                              .crossword, .cryptogram, .sudoku, .memoryMatch, .slidingTiles, .threePeaks, .luckyBall, .fortuneCookie, .sahur, .rarePepe]
        case .create: return [.photos, .paintChips, .paint, .pixelPad, .spinArt, .typewriter, .qrMaker, .rubberStamps]
        case .calm: return [.moonDial, .sunClock, .starMap, .kaleidoscope, .artGallery, .life, .lavaLamp, .zenGarden, .rainWindow, .fishTank, .gita]
        case .fidget: return [.bubbleWrap, .newtonsCradle, .fidgetSpinner, .switchPanel, .pinArt, .worryBeads, .magneticSand, .slime]
        }
    }

    /// Its cards whose names contain the search text, or all of them without one.
    func cards(matching search: String) -> [ModuleCard] {
        let text = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? cards : cards.filter { $0.rawValue.localizedStandardContains(text) }
    }
}

/// A ready-made group of cards. Adding one makes new modules and leaves the others alone.
struct CardSet: Identifiable, Equatable {
    struct Tab: Equatable {
        let name: String
        let cards: [ModuleCard]
    }

    let note: String
    /// More than one becomes a stack, which opens on the first.
    let tabs: [Tab]

    var name: String { tabs[0].name }
    var id: String { name }

    static let all: [CardSet] = [
        CardSet(note: "Your day, a list, a timer and a note.",
                tabs: [Tab(name: "Focus", cards: [.calendar, .reminders, .kitchenTimer, .notepad])]),
        CardSet(note: "The moon, a slow mix, a lamp and some rain.",
                tabs: [Tab(name: "Unwind", cards: [.moonDial, .mixer, .lavaLamp, .rainWindow])]),
        CardSet(note: "Bitcoin, the next blocks, stocks and currency rates.",
                tabs: [Tab(name: "Markets", cards: [.bitcoin, .mempool, .stocks, .convert])]),
        CardSet(note: "Quick games in one tab, longer ones in the next.",
                tabs: [Tab(name: "Play", cards: [.blockfall, .golf, .minefield, .sweets]),
                       Tab(name: "Adventures", cards: [.glimmerBay, .honeyRoad])]),
        CardSet(note: "The weather, the time back home, conversions and the bill.",
                tabs: [Tab(name: "Travel", cards: [.weather, .worldClock, .convert, .tipSplitter])]),
        CardSet(note: "Program a beat, mix a tune, tune in or play along.",
                tabs: [Tab(name: "Studio", cards: [.beatBox, .mixer, .radio, .pocketSynth])])
    ]

    /// Large enough for the fullest tab.
    func size(scale: CGFloat = 1) -> CGSize { ModulePlacement.size(cards: tabs.map(\.cards.count).max() ?? 0, scale: scale) }

    /// The set's modules in one place, stacked when there are several.
    func modules(in frame: CGRect, color: Int, locked: Bool) -> [DesktopModule] {
        var made = tabs.map { tab in
            var module = DesktopModule.cardPanel(name: tab.name, frame: frame, color: color)
            tab.cards.forEach { module.cardSidebar?.insert($0) }
            module.positionLocked = locked
            return module
        }
        let first = made[0].id
        for guest in made.dropFirst().map(\.id) { _ = ModuleStacks.attach(guest, to: first, in: &made) }
        _ = ModuleStacks.select(first, in: &made)
        return made
    }
}

/// Sizes new card modules and finds room for them.
enum ModulePlacement {
    static let gap: CGFloat = 16
    static let edge: CGFloat = 30

    /// Holds this many cards side by side at the Island's size, with the module's 10-point edges and the 17 points
    /// that scroll bars take when they are always visible.
    static func width(columns: Int, scale: CGFloat = 1) -> CGFloat {
        (CGFloat(columns) * CardFit.card.width * scale + CGFloat(columns - 1) * CardFit.spacing).rounded(.up) + 20 + 17
    }

    /// Fits this many cards at the Island's size, up to three rows. More than that scroll. Larger text raises the scale.
    static func size(cards: Int, scale: CGFloat = 1) -> CGSize {
        guard cards > 1 else { return CGSize(width: IslandWidth.medium.card + 20, height: 210) }
        let columns: Int = cards > 4 ? 3 : 2
        let rows: Int = min(3, (cards + columns - 1) / columns)
        return CGSize(width: width(columns: columns, scale: scale),
                      height: (CGFloat(rows) * CardFit.card.height * scale + CGFloat(rows - 1) * CardFit.spacing).rounded(.up) + 76)
    }

    /// The highest free place, then the one furthest left, on the first display with room. With no room anywhere,
    /// it is the place on the first display that covers the least of what is there.
    static func frame(for size: CGSize, in displays: [CGRect], top: CGFloat = edge, avoiding taken: [CGRect]) -> CGRect? {
        var fallback: (frame: CGRect, covered: CGFloat)?
        for display in displays {
            let inset: CGFloat = min(edge, display.width / 20)
            let area = CGRect(x: display.minX + inset, y: display.minY + inset,
                              width: display.width - 2 * inset, height: display.height - inset - top)
            guard area.width > 0, area.height > 0 else { continue }
            let width: CGFloat = min(size.width, area.width)
            let height: CGFloat = min(size.height, area.height)
            let near = taken.filter { $0.intersects(display) }
            // If there is room, there is room against an edge of the display or of another module.
            let lefts: [CGFloat] = [area.minX, area.maxX - width] + near.flatMap { [$0.maxX + gap, $0.minX - gap - width] }
            let tops: [CGFloat] = [area.maxY, area.minY + height] + near.flatMap { [$0.minY - gap, $0.maxY + gap + height] }
            for y in Set(tops).sorted(by: >) where y <= area.maxY && y - height >= area.minY {
                for x in Set(lefts).sorted() where x >= area.minX && x + width <= area.maxX {
                    let place = CGRect(x: x, y: y - height, width: width, height: height)
                    let blocked = near.filter { $0.insetBy(dx: 1 - gap, dy: 1 - gap).intersects(place) }
                    if blocked.isEmpty { return place }
                    let covered: CGFloat = blocked.reduce(0) { sum, other in
                        let shared = other.intersection(place)
                        return sum + (shared.isNull ? 0 : shared.width * shared.height)
                    }
                    if display == displays.first, fallback.map({ covered < $0.covered }) ?? true { fallback = (place, covered) }
                }
            }
        }
        return fallback?.frame
    }
}

extension IslandDashboardModule {
    private static let pictures = NSCache<NSString, CGImage>()

    /// A picture of the card with sample readings, from `Resources/CardPictures`.
    var picture: CGImage? {
        let key = rawValue as NSString
        if let picture = Self.pictures.object(forKey: key) { return picture }
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "jpg", subdirectory: "CardPictures"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let picture = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        Self.pictures.setObject(picture, forKey: key)
        return picture
    }
}

/// Shows the picker for a new module, or for a module that wants more cards. One window serves both.
@MainActor
final class CardPicker {
    enum Purpose: Equatable {
        case create
        case add(to: String, has: [ModuleCard])
    }

    enum Choice {
        case cards([ModuleCard])
        case set(CardSet)
        case empty
    }

    private var window: NSWindow?

    func show(_ purpose: Purpose, chosen: @escaping (Choice) -> Void) {
        let view = CardPickerView(purpose: purpose) { [weak self] choice in
            self?.close()
            if let choice { chosen(choice) }
        }
        // A fresh view each time, so an earlier search or selection doesn't linger.
        let content = NSHostingController(rootView: view)
        let window = self.window ?? NSWindow(contentViewController: content)
        window.contentViewController = content
        window.title = view.title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        if self.window == nil || !window.isVisible { window.center() }
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func close() { window?.close() }
}

struct CardPickerView: View {
    enum Page: String, CaseIterable {
        case cards = "Cards"
        case sets = "Card Sets"
    }

    let purpose: CardPicker.Purpose
    let finish: (CardPicker.Choice?) -> Void
    @State var page = Page.cards
    /// Nil shows every category.
    @State var category: CardCategory?
    @State var search = ""
    @State var picked: [ModuleCard] = []
    @State var set: CardSet?

    init(purpose: CardPicker.Purpose, finish: @escaping (CardPicker.Choice?) -> Void) {
        self.purpose = purpose
        self.finish = finish
    }

    var title: String {
        if case .add(let name, _) = purpose { return "Add to \(name)" }
        return "New Card Module"
    }

    private var present: [ModuleCard] {
        if case .add(_, let cards) = purpose { return cards }
        return []
    }

    private struct Group: Identifiable {
        let category: CardCategory
        let cards: [ModuleCard]
        var id: CardCategory { category }
    }

    /// A search looks through every category.
    private var groups: [Group] {
        let shown: [CardCategory] = search.isEmpty ? (category.map { [$0] } ?? CardCategory.allCases) : CardCategory.allCases
        return shown.map { Group(category: $0, cards: $0.cards(matching: search)) }.filter { !$0.cards.isEmpty }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            footer
        }
        .frame(width: 820, height: 640)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: Top

    @ViewBuilder private var toolbar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if purpose == .create {
                    Picker("Show", selection: $page) {
                        ForEach(Page.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                Spacer()
                if page == .cards { searchField }
            }
            .frame(height: 28)
            if page == .cards { categories }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").quietText().accessibilityHidden(true)
            TextField("Search", text: $search).textFieldStyle(.plain)
            if !search.isEmpty {
                Button { search = "" } label: { Image(systemName: "xmark.circle.fill").quietText() }
                    .buttonStyle(.plain).accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 9)
        .frame(width: 210, height: 28)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
    }

    private var categories: some View {
        HStack(spacing: 7) {
            categoryButton("All", nil)
            ForEach(CardCategory.allCases) { categoryButton($0.rawValue, $0) }
        }
    }

    private func categoryButton(_ name: String, _ value: CardCategory?) -> some View {
        let selected: Bool = search.isEmpty && category == value
        return Button {
            category = value
            search = ""
        } label: {
            Text(name).font(.system(size: 13, weight: .medium))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .padding(.horizontal, 13).frame(height: 28)
                .background(selected ? Color.accentColor : Color.primary.opacity(0.08), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Cards

    @ViewBuilder private var content: some View {
        if page == .sets {
            setGrid
        } else if groups.isEmpty {
            Text("No cards match that name.").quietText()
        } else {
            // A new identity starts each category at the top.
            ScrollView { cardGroups }.id(category)
        }
    }

    private var cardGroups: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 9) {
                    if groups.count > 1 || !search.isEmpty {
                        Text(group.category.rawValue).font(.system(size: 14, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                    }
                    cardGrid(group.cards)
                }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 16)
    }

    private func cardGrid(_ cards: [ModuleCard]) -> some View {
        let column = GridItem(.flexible(), spacing: 14)
        return LazyVGrid(columns: Array(repeating: column, count: 4), spacing: 14) {
            ForEach(cards) { cardTile($0) }
        }
    }

    private func cardTile(_ card: ModuleCard) -> some View {
        let added: Bool = present.contains(card)
        let selected: Bool = picked.contains(card)
        return Button { toggle(card) } label: {
            VStack(spacing: 6) {
                PickerPicture(card: card, radius: 12)
                    .modifier(PickerRing(selected: selected, radius: 12))
                    .overlay(alignment: .topTrailing) { if selected { check } }
                Text(added ? "\(card.rawValue) (added)" : card.rawValue).font(.system(size: 12)).lineLimit(1)
            }
            .opacity(added ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(added)
        .accessibilityLabel(added ? "\(card.rawValue), added" : card.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var check: some View {
        Image(systemName: "checkmark.circle.fill").font(.system(size: 20))
            .symbolRenderingMode(.palette).foregroundStyle(Color.white, Color.accentColor)
            .padding(7)
    }

    /// Cards go into the module in the order they were picked.
    private func toggle(_ card: ModuleCard) {
        if let index = picked.firstIndex(of: card) { picked.remove(at: index) } else { picked.append(card) }
    }

    // MARK: Sets

    private var setGrid: some View {
        let column = GridItem(.flexible(), spacing: 18, alignment: .top)
        return LazyVGrid(columns: Array(repeating: column, count: 3), spacing: 20) {
            ForEach(CardSet.all) { setTile($0) }
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func setTile(_ item: CardSet) -> some View {
        let selected: Bool = set == item
        return Button { set = item } label: {
            VStack(alignment: .leading, spacing: 4) {
                setPictures(item)
                    .modifier(PickerRing(selected: selected, radius: 14))
                    .overlay(alignment: .topTrailing) { if selected { check } }
                    .padding(.bottom, 5)
                Text(item.name).font(.system(size: 14, weight: .semibold))
                Text(item.note).font(.system(size: 12)).quietText()
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.name). \(item.note)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func setPictures(_ item: CardSet) -> some View {
        let cards: [ModuleCard] = Array(item.tabs[0].cards.prefix(4))
        let column = GridItem(.flexible(), spacing: 6)
        return LazyVGrid(columns: [column, column], spacing: 6) {
            ForEach(cards) { PickerPicture(card: $0, radius: 7) }
        }
        .padding(8)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Bottom

    private var footer: some View {
        HStack(spacing: 10) {
            Text(hint).quietText()
            Spacer()
            if purpose == .create, page == .cards, picked.isEmpty {
                Button("Start Empty…") { finish(.empty) }
            }
            Button("Cancel") { finish(nil) }.keyboardShortcut(.cancelAction)
            Button(actionName) { act() }
                .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                .disabled(page == .cards ? picked.isEmpty : set == nil)
        }
        .controlSize(.large)
        .padding(.horizontal, 20).frame(height: 58)
    }

    private var hint: String {
        if page == .sets { return "Adds a new module in free space. Your modules stay where they are." }
        switch picked.count {
        case 0: return "Click the cards you want."
        case 1: return "1 card selected"
        default: return "\(picked.count) cards selected"
        }
    }

    private var actionName: String {
        if page == .sets { return set.map { "Add \($0.name)" } ?? "Add Set" }
        if purpose == .create { return "Create Module" }
        return picked.count > 1 ? "Add \(picked.count) Cards" : "Add Card"
    }

    private func act() {
        if page == .cards { finish(.cards(picked)) } else if let set { finish(.set(set)) }
    }
}

/// A card's picture, or its name if the picture is missing.
private struct PickerPicture: View {
    let card: ModuleCard
    let radius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        Color.primary.opacity(0.1)
            .aspectRatio(IslandWidth.medium.card / ModuleCard.cardHeight, contentMode: .fit)
            .overlay {
                if let picture = card.picture {
                    Image(decorative: picture, scale: 2).resizable().interpolation(.high).scaledToFill()
                } else {
                    Text(card.rawValue).font(.system(size: 11)).multilineTextAlignment(.center).padding(4)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.15)))
    }
}

private struct PickerRing: ViewModifier {
    let selected: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            if selected {
                RoundedRectangle(cornerRadius: radius + 3).strokeBorder(Color.accentColor, lineWidth: 3).padding(-3)
            }
        }
    }
}
