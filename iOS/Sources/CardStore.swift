import SwiftUI

typealias Card = IslandDashboardModule

/// Which cards the iPhone shows, in order. Every three fill a page.
struct CardOrder: Equatable {
    static let perPage = 3
    /// Cards that make sense on an iPhone. The rest need a Mac's files, windows or permissions.
    static let available: [Card] = [
        .weather, .kitchenTimer, .bitcoin, .radio, .sweets, .qrMaker, .worldClock, .news, .mempool,
        .mixer, .beatBox, .moonDial, .blockfall, .minefield, .golf, .calculator, .convert, .notepad,
        .life, .diceTray, .glimmerBay, .honeyRoad, .paintChips, .rubberStamps
    ]
    static let starters = Array(available.prefix(15))

    private(set) var cards: [Card]

    init(_ cards: [Card] = starters) { self.cards = cards }

    /// Nothing saved means a first run. Unknown, repeated and Mac-only names are skipped.
    init(saved: [String]?) {
        var seen = Set<Card>()
        cards = saved.map { names in
            names.compactMap(Card.init(rawValue:)).filter { Self.available.contains($0) && seen.insert($0).inserted }
        } ?? Self.starters
    }

    var saved: [String] { cards.map(\.rawValue) }
    var unused: [Card] { Self.available.filter { !cards.contains($0) } }
    var pages: [[Card]] {
        guard !cards.isEmpty else { return [[]] }
        return stride(from: 0, to: cards.count, by: Self.perPage).map { Array(cards[$0..<min($0 + Self.perPage, cards.count)]) }
    }

    func page(of card: Card) -> Int? { cards.firstIndex(of: card).map { $0 / Self.perPage } }

    mutating func add(_ card: Card) {
        guard Self.available.contains(card), !cards.contains(card) else { return }
        cards.append(card)
    }

    mutating func remove(_ card: Card) { cards.removeAll { $0 == card } }

    /// Trades places with the card a number of places away, or the last one if there aren't that many.
    mutating func shift(_ card: Card, by places: Int) {
        guard let index = cards.firstIndex(of: card) else { return }
        cards.swapAt(index, min(cards.count - 1, max(0, index + places)))
    }

    /// Puts a dragged card where another one is, and moves the cards between them along.
    mutating func move(_ card: Card, to target: Card) {
        guard card != target, let from = cards.firstIndex(of: card), let to = cards.firstIndex(of: target) else { return }
        cards.remove(at: from)
        cards.insert(card, at: to)
    }

    mutating func move(fromOffsets source: IndexSet, toOffset target: Int) { cards.move(fromOffsets: source, toOffset: target) }
}

@MainActor
final class CardStore: ObservableObject {
    static let cardsKey = "PhoneCards"
    /// The themes a card can take here. The two macOS themes copy the Mac's own windows.
    static let themes = IslandTheme.allCases.filter { !$0.isMac && $0 != .custom }

    @Published var order: CardOrder {
        didSet {
            defaults.set(order.saved, forKey: Self.cardsKey)
            page = min(page, order.pages.count - 1)
        }
    }
    @Published var theme: IslandTheme { didSet { defaults.set(theme.rawValue, forKey: IslandTheme.key) } }
    @Published var page = 0
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        order = CardOrder(saved: defaults.stringArray(forKey: Self.cardsKey))
        let saved = IslandTheme(rawValue: defaults.string(forKey: IslandTheme.key) ?? "") ?? .standard
        theme = Self.themes.contains(saved) ? saved : .standard
    }
}

/// Live readings and unfinished games, which outlast the pages that show them.
@MainActor
final class CardSession: ObservableObject {
    let weather = IslandWeather()
    let bitcoin = IslandBitcoin()
    let news = IslandNews()
    let blocks = BlockSession()
    let life = LifeSession()
    let sweets = SweetSession()
    let golf = GolfSession()
    let mines = MineSession()
    let dice = DiceSession()
    let trail = TrailSession()
    let bay = BaySession()
    @Published var calculator = IslandCalculator()

    /// Each reading decides for itself whether it is old enough to load again.
    func refresh(_ cards: [Card]) {
        if cards.contains(.weather) { weather.refresh() }
        if cards.contains(.bitcoin) { bitcoin.refresh() }
        if cards.contains(.news) { news.refresh() }
    }

    /// Stops whatever would play on out of sight.
    func pause(except cards: [Card] = []) {
        if !cards.contains(.blockfall) { blocks.pause() }
        if !cards.contains(.glimmerBay) { bay.pause() }
        if !cards.contains(.life), life.playing { life.playing = false }
    }
}
