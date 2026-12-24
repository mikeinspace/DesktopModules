import AppKit
import Combine
import SwiftUI

typealias ModuleCard = IslandDashboardModule

extension IslandDashboardModule {
    static let pasteboardType = NSPasteboard.PasteboardType("local.desktopmodules.sidebar-card")

    static func dragged(in info: NSDraggingInfo) -> ModuleCard? {
        guard let source = info.draggingSource as? IslandCardDragView,
              let value = info.draggingPasteboard.string(forType: pasteboardType),
              Self(rawValue: value) == source.card else { return nil }
        return source.card
    }
}

struct ModuleCardSidebar: Codable, Equatable {
    var cards: [ModuleCard] = []
    var showsCards = false
    /// Cards enlarged to the space of four in a card module.
    private(set) var doubled: [ModuleCard] = []

    private enum CodingKeys: String, CodingKey { case cards, showsCards, doubled }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Card availability evolves independently of saved layouts. An unknown,
        // retired or duplicate card must not prevent the module from loading.
        let names = try container.decodeIfPresent([String].self, forKey: .cards) ?? []
        var seen = Set<ModuleCard>()
        cards = names.compactMap(ModuleCard.init(rawValue:))
            .filter { ModuleCard.available.contains($0) && seen.insert($0).inserted }
        showsCards = try container.decodeIfPresent(Bool.self, forKey: .showsCards) ?? false
        let large = try container.decodeIfPresent([String].self, forKey: .doubled) ?? []
        doubled = cards.filter { large.contains($0.rawValue) }
    }

    static func displayWidth(in contentWidth: CGFloat) -> CGFloat {
        max(0, min(IslandWidth.medium.card, contentWidth))
    }

    /// Adds a card at the end, or at a position counted before the card leaves its old place.
    mutating func insert(_ card: ModuleCard, at position: Int? = nil) {
        guard ModuleCard.available.contains(card) else { return }
        showsCards = true
        let current = cards.firstIndex(of: card)
        guard var target = position ?? (current == nil ? cards.count : nil) else { return }
        if let current {
            cards.remove(at: current)
            if target > current { target -= 1 }
        }
        cards.insert(card, at: min(max(0, target), cards.count))
    }

    mutating func move(_ card: ModuleCard, by offset: Int) {
        guard let index = cards.firstIndex(of: card), cards.indices.contains(index + offset) else { return }
        cards.swapAt(index, index + offset)
    }

    mutating func remove(_ card: ModuleCard) {
        cards.removeAll { $0 == card }
        doubled.removeAll { $0 == card }
    }

    mutating func toggleDouble(_ card: ModuleCard) {
        if doubled.contains(card) { doubled.removeAll { $0 == card } } else if cards.contains(card) { doubled.append(card) }
    }
}

/// Where a dragged card would land among the cards on show. Frames run down from the top.
struct CardDropGap: Equatable {
    typealias Slot = (index: Int, frame: CGRect)
    let index: Int
    let marker: CGRect

    init?(at point: CGPoint, among slots: [Slot]) {
        func distance(_ slot: Slot) -> CGFloat { max(slot.frame.minY - point.y, point.y - slot.frame.maxY, 0) }
        guard let nearest = slots.min(by: { distance($0) < distance($1) }) else { return nil }
        let thickness: CGFloat = 3, offset: CGFloat = 4
        let heights: [CGFloat] = slots.map(\.frame.height)
        if let tallest = heights.max(), let shortest = heights.min(), tallest > shortest * 1.5 {
            // Beside a double-size card there are no plain rows, so go by the card under or closest to the pointer.
            func reach(_ slot: Slot) -> CGFloat {
                hypot(max(slot.frame.minX - point.x, point.x - slot.frame.maxX, 0), distance(slot))
            }
            let slot: Slot = slots.min(by: { reach($0) < reach($1) }) ?? nearest
            let after: Bool = point.x >= slot.frame.midX
            let x: CGFloat = after ? slot.frame.maxX + offset : slot.frame.minX - offset
            index = after ? slot.index + 1 : slot.index
            marker = CGRect(x: x - thickness / 2, y: slot.frame.minY, width: thickness, height: slot.frame.height)
            return
        }
        func sharesRow(_ first: Slot, _ second: Slot) -> Bool { abs(first.frame.minY - second.frame.minY) < 1 }
        let sideBySide = slots.contains { slot in slots.contains { $0.index != slot.index && sharesRow($0, slot) } }
        let line = (sideBySide ? slots.filter { sharesRow($0, nearest) } : slots).sorted { $0.index < $1.index }
        let next = line.first { slot in
            sideBySide ? point.x < slot.frame.midX && point.y <= slot.frame.maxY + offset : point.y < slot.frame.midY
        }
        guard let slot = next ?? line.last else { return nil }
        let frame = slot.frame
        index = next == nil ? slot.index + 1 : slot.index
        if sideBySide {
            let x = next == nil ? frame.maxX + offset : frame.minX - offset
            marker = CGRect(x: x - thickness / 2, y: frame.minY, width: thickness, height: frame.height)
        } else {
            let y = next == nil ? frame.maxY + offset : frame.minY - offset
            marker = CGRect(x: frame.minX, y: y - thickness / 2, width: frame.width, height: thickness)
        }
    }
}

@MainActor
final class DesktopCardReadings: ObservableObject {
    static let shared = DesktopCardReadings()
    let weather = IslandWeather()
    let playback = IslandPlayback()
    let bitcoin = IslandBitcoin()
    let news = IslandNews()
    @Published private(set) var batteries: [IslandBattery] = []
    /// The Mac's own light or dark setting. A panel forces its appearance to suit its theme.
    @Published private(set) var systemScheme: ColorScheme = .dark
    private var appearance: AnyCancellable?
    private var lastRead = Date.distantPast
    private var batteryTask: Task<[IslandBattery], Never>?

    private init() {
        appearance = NSApplication.shared.publisher(for: \.effectiveAppearance)
            .map(Self.scheme(for:)).removeDuplicates()
            .sink { [weak self] scheme in self?.systemScheme = scheme }
    }

    nonisolated static func scheme(for appearance: NSAppearance) -> ColorScheme {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
    }

    func refreshBatteries(maxAge: TimeInterval) async -> [IslandBattery] {
        if let batteryTask { return await batteryTask.value }
        guard Date().timeIntervalSince(lastRead) >= maxAge else { return batteries }
        let task = Task.detached(priority: .utility) { IslandBattery.read() }
        batteryTask = task
        batteries = await task.value
        lastRead = Date()
        batteryTask = nil
        return batteries
    }
}

/// Games and sums that outlive the card views, which are removed whenever a panel is hidden.
@MainActor
final class ModuleCardSession: ObservableObject {
    let keyboard = KeyboardNavigation()
    let blocks = BlockSession()
    let life = LifeSession()
    let sweets = SweetSession()
    let golf = GolfSession()
    let mines = MineSession()
    let dice = DiceSession()
    let trail = TrailSession()
    let bay = BaySession()
    @Published var calculator = IslandCalculator()

    func pause() {
        blocks.pause()
        bay.pause()
        if life.playing { life.playing = false }
    }
}

/// How far cards can scale, and in how many columns, when they keep their own proportions.
struct CardFit: Equatable {
    /// A card with its header and padding at the size it is drawn for.
    static let card = CGSize(width: IslandWidth.medium.card, height: 152)
    static let spacing: CGFloat = 10
    static let largest: CGFloat = 5
    let columns: Int
    let scale: CGFloat

    /// The arrangement with the largest cards that all fit. Too many cards for that scroll at their usual size.
    static func grid(_ count: Int, in size: CGSize, inset: CGFloat) -> CardFit {
        grid(spans: Array(repeating: 1, count: count), in: size, inset: inset)
    }

    /// Double-size cards span two columns and two rows.
    static func grid(spans: [Int], in size: CGSize, inset: CGFloat) -> CardFit {
        let fewest: Int = spans.max() ?? 1
        let cells: Int = spans.reduce(0) { $0 + $1 * $1 }
        var best = CardFit(columns: max(fewest, Int((size.width + spacing) / (card.width + spacing))), scale: 1)
        for columns in fewest...max(fewest, cells) {
            let rows: Int = CardGrid.places(spans, columns: columns).map { $0.row + $0.rows }.max() ?? 1
            let width = (size.width - CGFloat(columns - 1) * spacing) / CGFloat(columns) / card.width
            let height = (size.height - 2 * inset - CGFloat(rows - 1) * spacing) / CGFloat(rows) / card.height
            let scale = min(largest, width, height)
            if scale > best.scale { best = CardFit(columns: columns, scale: scale) }
        }
        return best
    }

    /// The tallest card in any theme, without the room to spare that the grid leaves. Most cards are 146.
    static let tallest: CGFloat = 149

    /// One card in a module of any shape. It also shrinks, so the whole card stays in view.
    static func single(in size: CGSize, inset: CGFloat) -> CardFit {
        let height = (size.height - 2 * inset) / tallest
        return CardFit(columns: 1, scale: max(0.1, min(largest, size.width / card.width, height)))
    }

    static func column(in size: CGSize) -> CardFit {
        CardFit(columns: 1, scale: max(1, size.width / card.width))
    }
}

/// Lays out cards in equal columns, with double-size cards covering two columns and two rows.
struct CardGrid: Layout {
    let spans: [Int]
    let columns: Int
    let width: CGFloat
    let spacing: CGFloat

    /// Larger text needs wider cards, so fewer fit.
    static func columns(in width: CGFloat, spacing: CGFloat, zoom: CGFloat = 1) -> Int {
        max(1, Int((width + spacing) / (IslandWidth.small.card * zoom + spacing)))
    }

    /// Each card takes the first space it fits, so smaller cards fill in around larger ones.
    static func places(_ spans: [Int], columns: Int) -> [CardLayout.Place] {
        var taken = Set<Int>()
        return spans.map { wanted in
            let span = min(wanted, columns)
            var cell = 0
            func covered(_ start: Int) -> [Int] {
                (0..<span).flatMap { row in (0..<span).map { start + row * columns + $0 } }
            }
            while cell % columns + span > columns || !taken.isDisjoint(with: covered(cell)) { cell += 1 }
            taken.formUnion(covered(cell))
            return CardLayout.Place(column: cell % columns, row: cell / columns, columns: span, rows: span)
        }
    }

    private func span(_ count: Int) -> CGFloat { CGFloat(count) * width + CGFloat(count - 1) * spacing }

    private func rowHeights(_ places: [CardLayout.Place], _ subviews: Subviews) -> [CGFloat] {
        var heights: [CGFloat] = Array(repeating: 0, count: places.map { $0.row + $0.rows }.max() ?? 0)
        let natural: [CGFloat] = zip(places, subviews).map { place, view in
            view.sizeThatFits(ProposedViewSize(width: span(place.columns), height: nil)).height
        }
        for (place, height) in zip(places, natural) where place.rows == 1 {
            heights[place.row] = max(heights[place.row], height)
        }
        for (place, height) in zip(places, natural) where place.rows == 2 {
            let missing: CGFloat = height - spacing - heights[place.row] - heights[place.row + 1]
            guard missing > 0 else { continue }
            // Fill an empty row first, so a card in the other one doesn't get a gap below it.
            let halves: CGFloat = (height - spacing) / 2
            let upper: CGFloat = max(heights[place.row], min(halves, height - spacing - heights[place.row + 1]))
            heights[place.row] = upper
            heights[place.row + 1] = max(heights[place.row + 1], height - spacing - upper)
        }
        return heights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let heights: [CGFloat] = rowHeights(Self.places(spans, columns: columns), subviews)
        let gaps: CGFloat = CGFloat(max(0, heights.count - 1)) * spacing
        return CGSize(width: span(columns), height: heights.reduce(gaps, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let places: [CardLayout.Place] = Self.places(spans, columns: columns)
        let heights: [CGFloat] = rowHeights(places, subviews)
        var tops: [CGFloat] = []
        var top: CGFloat = bounds.minY
        for height in heights {
            tops.append(top)
            top += height + spacing
        }
        for (place, view) in zip(places, subviews) {
            let last: Int = place.row + place.rows - 1
            let origin = CGPoint(x: bounds.minX + CGFloat(place.column) * (width + spacing), y: tops[place.row])
            let height: CGFloat = tops[last] + heights[last] - tops[place.row]
            view.place(at: origin, proposal: ProposedViewSize(width: span(place.columns), height: height))
        }
    }
}

/// Gives a card its usual width to lay out in, and the magnified size to occupy.
private struct ScaledCard: Layout {
    let scale: CGFloat
    /// A double-size card is as tall as the two rows beside it.
    var fillsHeight = false

    private func content(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { $0 / scale }, height: fillsHeight ? proposal.height.map { $0 / scale } : nil)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(content(proposal)) ?? .zero
        return CGSize(width: size.width * scale, height: size.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: content(ProposedViewSize(bounds.size)))
    }
}

/// Keeps magnified cards sharp. SwiftUI draws text and symbols for the window's scale and then stretches them,
/// so each layer that draws itself is given the pixels it covers on screen.
@MainActor
enum LayerSharpness {
    /// Returns whether any layer was drawn for more than the window's scale.
    static func match(_ layer: CALayer, in root: CALayer, backing: CGFloat) -> Bool {
        var magnified = false
        // AppKit's controls already follow the magnification.
        if !(layer.delegate is NSView), drawsItself(layer) {
            magnified = layer.contentsScale != backing
            let origin: CGPoint = layer.convert(CGPoint.zero, to: root)
            let unit: CGPoint = layer.convert(CGPoint(x: 1, y: 0), to: root)
            let scale: CGFloat = backing * max(1, hypot(unit.x - origin.x, unit.y - origin.y))
            if abs(layer.contentsScale - scale) > 0.01 {
                layer.contentsScale = scale
                layer.setNeedsDisplay()
            }
        }
        for sublayer in layer.sublayers ?? [] where match(sublayer, in: root, backing: backing) { magnified = true }
        return magnified
    }

    /// Redrawing a layer that was handed its contents would only erase them.
    private static func drawsItself(_ layer: CALayer) -> Bool {
        [#selector(CALayer.draw(in:)), #selector(CALayer.display)].contains { (selector: Selector) -> Bool in
            layer.method(for: selector) != CALayer.instanceMethod(for: selector)
        }
    }
}

final class ModuleCardsHost: NSHostingView<ModuleCardsView> {
    private var sharpened = false
    private var lastScroll: TimeInterval = 0

    /// The cards that are at least partly in view, with their frames in this view.
    var visibleSlots: [CardDropGap.Slot] {
        CardSlotView.all(in: self).compactMap { slot in
            let frame = slot.convert(slot.bounds, to: self)
            guard frame.intersects(bounds), let index = rootView.cards.firstIndex(of: slot.card) else { return nil }
            return (index, frame)
        }
    }

    /// Scrolls while a card is held near the top or bottom edge, so it can reach cards out of view.
    func scrollForDrag(at point: CGPoint) {
        let edge: CGFloat = 24
        let direction: CGFloat = point.y < bounds.minY + edge ? -1 : point.y > bounds.maxY - edge ? 1 : 0
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = min(0.05, now - lastScroll)
        lastScroll = now
        guard direction != 0, bounds.contains(point),
              let scroll = CardSlotView.all(in: self).first?.enclosingScrollView else { return }
        let clip = scroll.contentView
        var target = clip.bounds
        target.origin.y += direction * 320 * elapsed * (clip.isFlipped ? 1 : -1)
        clip.scroll(to: clip.constrainBoundsRect(target).origin)
        scroll.reflectScrolledClipView(clip)
    }

    override func layout() {
        super.layout()
        let scales: Bool = rootView.scalesCards
        guard scales || sharpened, let layer, let backing: CGFloat = window?.backingScaleFactor else { return }
        // Once cards are back at their usual size, continue until every layer has returned to the window's own scale.
        let magnified: Bool = LayerSharpness.match(layer, in: layer, backing: backing)
        sharpened = scales || magnified
    }
}

/// Marks the space a card takes up in its module, at the size it is shown.
private struct CardSlot: NSViewRepresentable {
    let card: ModuleCard

    func makeNSView(context: Context) -> CardSlotView { CardSlotView() }
    func updateNSView(_ view: CardSlotView, context: Context) { view.card = card }
}

final class CardSlotView: NSView {
    var card = ModuleCard.weather

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    static func all(in view: NSView) -> [CardSlotView] {
        view.subviews.flatMap { subview in (subview as? CardSlotView).map { [$0] } ?? all(in: subview) }
    }
}

struct ModuleCardsView: View {
    /// Space above and below the list, inside its scroll view.
    static let listInset: CGFloat = 5
    var cards: [ModuleCard]
    let session: ModuleCardSession
    let move: (ModuleCard, Int) -> Void
    let remove: (ModuleCard) -> Void
    var playVideo: (String) -> Void = { _ in }
    var focusGame: () -> Void = {}
    var showMenu: (ModuleCard) -> Void = { _ in }
    var standalone = false
    var theme: ModuleTheme?
    /// Full screen magnifies each card to use the room, keeping its own proportions.
    var expanded = false
    var doubled: [ModuleCard] = []
    var toggleDouble: (ModuleCard) -> Void = { _ in }
    /// A card alone in its module keeps its proportions at any size, rather than stretching to the module's width.
    private var single: Bool { standalone && cards.count == 1 }
    /// Double size needs other cards to stand beside. A card on its own already fills its module.
    private var mixesSizes: Bool { standalone && !single && cards.contains(where: doubled.contains) }
    var scalesCards: Bool { !cards.isEmpty && (expanded || single || mixesSizes || Readability.shared.cardScale > 1) }
    @ObservedObject var keyboard: KeyboardNavigation
    @ObservedObject private var readability = Readability.shared
    @ObservedObject private var readings = DesktopCardReadings.shared
    @ObservedObject private var weather = DesktopCardReadings.shared.weather
    @AppStorage(PlaybackCassette.preference) private var cassetteMode = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var playbackHovered = false
    @State private var playbackInteraction = false

    init(cards: [ModuleCard], session: ModuleCardSession, move: @escaping (ModuleCard, Int) -> Void,
         remove: @escaping (ModuleCard) -> Void, playVideo: @escaping (String) -> Void = { _ in },
         focusGame: @escaping () -> Void = {}, showMenu: @escaping (ModuleCard) -> Void = { _ in },
         standalone: Bool = false, theme: ModuleTheme? = nil, expanded: Bool = false,
         doubled: [ModuleCard] = [], toggleDouble: @escaping (ModuleCard) -> Void = { _ in }) {
        self.cards = cards
        self.session = session
        self.move = move
        self.remove = remove
        self.playVideo = playVideo
        self.focusGame = focusGame
        self.showMenu = showMenu
        self.standalone = standalone
        self.theme = theme
        self.expanded = expanded
        self.doubled = doubled
        self.toggleDouble = toggleDouble
        keyboard = session.keyboard
    }

    /// As on the Island, the cassette fills the card until the pointer reaches it.
    private var cassetteAtRest: Bool {
        cassetteMode && !playbackHovered && !playbackInteraction && !voiceOver && !keyboard.active && !NSApp.isFullKeyboardAccessEnabled
    }

    var body: some View {
        GeometryReader { area in
            cardList(in: area.size)
        }
        .environment(\.strongContrast, readability.strong)
        .environment(\.keyboardNavigation, keyboard.active)
        .task(id: cards) { await refreshReadings() }
    }

    private func cardList(in size: CGSize) -> some View {
        let zoom: CGFloat = readability.cardScale
        let spans: [Int] = cards.map { mixesSizes && doubled.contains($0) ? 2 : 1 }
        let fit: CardFit? = single ? .single(in: size, inset: Self.listInset)
            : cards.isEmpty || !expanded ? nil
            : standalone ? .grid(spans: spans, in: size, inset: Self.listInset) : .column(in: size)
        let grid: CardGrid? = mixesSizes ? cardGrid(spans, fit: fit, in: size.width) : nil
        // Double size has nothing to show for itself in a single column.
        let roomy: Bool = standalone && !single && CardGrid.columns(in: size.width, spacing: 8, zoom: zoom) > 1
        return ScrollView {
            VStack(spacing: 6) {
                if cards.isEmpty {
                    Text(standalone ? "Drag a card here from the Island or click + to add one." :
                         "Drag a card here from the Island.")
                        .font(.system(size: 11)).multilineTextAlignment(.center)
                        .quietText().padding(8)
                }
                if let grid {
                    grid { gridCards(grid, fit: fit, roomy: roomy) }
                } else {
                    LazyVGrid(columns: columns(fit), alignment: fit == nil ? .leading : .center, spacing: fit != nil ? CardFit.spacing : standalone ? 8 : 6) {
                        ForEach(Array(cards.enumerated()), id: \.element) { index, card in
                            ScaledCard(scale: fit?.scale ?? zoom) {
                                magnified(cardView(card, index: index, roomy: roomy), by: fit?.scale ?? zoom)
                            }
                            .background { CardSlot(card: card) }
                        }
                    }
                }
            }
            .padding(.vertical, Self.listInset)
            .frame(maxWidth: .infinity, minHeight: expanded && standalone ? size.height : nil)
            // A single card always fits, so rounding must not leave a point to scroll.
            .frame(height: single ? size.height : nil, alignment: .top)
        }
    }

    private func cardGrid(_ spans: [Int], fit: CardFit?, in width: CGFloat) -> CardGrid {
        if let fit {
            return CardGrid(spans: spans, columns: fit.columns, width: CardFit.card.width * fit.scale, spacing: CardFit.spacing)
        }
        // Scroll bars that are always visible take their width from the list.
        let bar: CGFloat = NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        let room: CGFloat = max(1, width - bar)
        let spacing: CGFloat = 8
        let columns: Int = CardGrid.columns(in: room, spacing: spacing, zoom: readability.cardScale)
        let card: CGFloat = (room - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        return CardGrid(spans: spans, columns: columns, width: card, spacing: spacing)
    }

    private func gridCards(_ grid: CardGrid, fit: CardFit?, roomy: Bool) -> some View {
        ForEach(Array(cards.enumerated()), id: \.element) { index, card in
            let double: Bool = grid.columns > 1 && doubled.contains(card)
            let usual: CGFloat = fit?.scale ?? readability.cardScale
            let enlargement: CGFloat = double ? (2 * grid.width + grid.spacing) / grid.width : 1
            let scale: CGFloat = usual * enlargement
            ScaledCard(scale: scale, fillsHeight: double) {
                magnified(cardView(card, index: index, roomy: roomy, enlargement: enlargement), by: scale)
            }
            .background { CardSlot(card: card) }
        }
    }

    private func magnified<Card: View>(_ card: Card, by scale: CGFloat?) -> some View {
        // Symbols that arrive as images are chosen for this scale. ModuleCardsHost sharpens the rest.
        card.transformEnvironment(\.displayScale) { (display: inout CGFloat) in display *= max(1, scale ?? 1) }
            .scaleEffect(scale ?? 1, anchor: .topLeading)
    }

    private func columns(_ fit: CardFit?) -> [GridItem] {
        if let fit {
            let item = GridItem(.fixed(CardFit.card.width * fit.scale), spacing: CardFit.spacing, alignment: .top)
            return Array(repeating: item, count: fit.columns)
        }
        return standalone
            ? [GridItem(.adaptive(minimum: IslandWidth.small.card * readability.cardScale), spacing: 8, alignment: .top)]
            : [GridItem(.flexible(minimum: 0), spacing: 6, alignment: .top)]
    }

    private func refreshReadings() async {
        guard !cards.isEmpty else { return }
        while !Task.isCancelled {
            if cards.contains(.weather) { readings.weather.refresh() }
            if cards.contains(.bitcoin) { readings.bitcoin.refresh() }
            if cards.contains(.news) { readings.news.refresh() }
            if cards.contains(.playback) {
                readings.playback.refresh()
                readings.playback.pollOutput(at: .now)
            }
            if cards.contains(.battery) { _ = await readings.refreshBatteries(maxAge: 10) }
            try? await Task.sleep(for: .seconds(cards.contains(.playback) ? 2 : 10))
        }
    }

    // Split up so older compilers can type-check it.
    private func cardView(_ card: ModuleCard, index: Int, roomy: Bool, enlargement: CGFloat = 1) -> some View {
        let surface = surface(card)
        let craft: ThemeCraft? = surface.craft
        let highlight: Color = surface.theme.accent ?? IslandColors.accent
        let accent: Color = keepsCraftArtwork(card) ? highlight
            : surface.accent(system: readings.systemScheme, highlight: highlight)
        let scheme: ColorScheme = surface.scheme(system: readings.systemScheme)
        let font: Font? = craft?.isPixel == true ? PixelFont.font(13, bold: false) : nil
        return cardBody(card, index: index, roomy: roomy, enlargement: enlargement)
            .environment(\.themeCraft, craft)
            .environment(\.macAccent, surface.macAccent)
            .environment(\.islandAccent, accent)
            .tint(accent)
            .environment(\.colorScheme, scheme)
            .font(font)
    }

    /// A double-size card is magnified by its enlargement, so its corners and edge are drawn that much finer to match the others.
    private func cardBody(_ card: ModuleCard, index: Int, roomy: Bool, enlargement: CGFloat) -> some View {
        let corner: CGFloat = radius(card) / enlargement
        let resting: Bool = card == .playback && cassetteAtRest
        let surface = surface(card)
        let ink: Color? = keepsCraftArtwork(card) ? headerInk(card) : nil
        return VStack(alignment: .leading, spacing: 4) {
            cardHeader(card, index: index, roomy: roomy)
                .opacity(resting ? 0 : 1)
                .allowsHitTesting(!resting)
                .accessibilityHidden(resting)
            cardContent(card, resting: resting, corner: corner)
                .frame(height: IslandDashboardModule.cardHeight - IslandDashboardModule.headerHeight)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: enlargement > 1 ? .infinity : nil, alignment: .topLeading)
        .craftInk(surface.craft, otherwise: ink)
        .background { background(card) }
        .overlay { if resting { playbackView(atRest: true, corner: corner) } }
        .background { if card == .playback { playbackHoverArea } }
        .clipShape(RoundedRectangle(cornerRadius: corner))
        // The same lit edge as a card on the Island.
        .overlay {
            GeometryReader { area in
                CardEdge(craft: surface.craft, radius: radius(card), top: edge(card), bottom: 0.04)
                    .frame(width: area.size.width * enlargement, height: area.size.height * enlargement)
                    .scaleEffect(1 / enlargement, anchor: .topLeading)
            }
            .allowsHitTesting(false)
        }
        .onKeyPress(phases: .down) { event in
            guard keyboard.active, event.key == .return, event.modifiers.contains(.control) else { return .ignored }
            showMenu(card)
            return .handled
        }
    }

    @ViewBuilder private func cardContent(_ card: ModuleCard, resting: Bool, corner: CGFloat) -> some View {
        if resting {
            Color.clear
        } else if card == .playback {
            playbackView(atRest: false, corner: corner)
        } else {
            let themed: Bool = surface(card).themed
            TimelineView(.periodic(from: .now, by: 1)) { tick in
                SidebarCardContent(card: card, now: tick.date, session: session, themed: themed,
                                   playVideo: playVideo, focusGame: focusGame)
            }
            // The clouds run to the edge of the card, and full artwork needs the room in a narrow panel.
            .padding(.horizontal, card == .weather && !themed ? -8 : Self.roomy.contains(card) ? -6 : 0)
        }
    }

    private static let roomy: Set<ModuleCard> = [.sweets, .mixer, .radio, .paintChips, .rubberStamps, .kitchenTimer,
                                                .golf, .minefield, .beatBox, .diceTray, .moonDial,
                                                .honeyRoad, .glimmerBay, .stackReader, .qrMaker]

    private func playbackView(atRest: Bool, corner: CGFloat) -> some View {
        IslandPlaybackView(playback: readings.playback, interactionChanged: { _ in }, sourceOpened: {},
                           cassetteRadius: corner, cassetteAtRest: atRest,
                           playbackInteraction: $playbackInteraction) {
            IslandCover(playback: readings.playback).frame(width: 44, height: 44)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var playbackHoverArea: some View {
        let hovered = Binding<Bool>(get: { playbackHovered }, set: { inside in
            guard playbackHovered != inside else { return }
            withAnimation(motion && !reducedMotion ? .easeInOut(duration: 0.16) : nil) { playbackHovered = inside }
        })
        return PhotoHoverArea(inside: hovered).onDisappear { playbackHovered = false }
    }

    private func cardHeader(_ card: ModuleCard, index: Int, roomy: Bool) -> some View {
        let surface = surface(card)
        let craft: ThemeCraft? = surface.craft
        let ink: Color = headerInk(card)
        let font: Font = craft?.headerFont ?? .system(size: 13, weight: .semibold, design: surface.headerDesign)
        return HStack {
            cardGrip(card, ink: ink)
            Text(card.rawValue).font(font).lineLimit(1)
                .foregroundStyle(ink).layoutPriority(1)
                .keyStop { showMenu(card) }
                .accessibilityAddTraits(.isHeader)
            CraftHeaderRule(craft: craft)
            if card == .playback { CassetteToggle(ink: ink) }
            Menu {
                Button(standalone ? "Move Earlier" : "Move Up") { move(card, -1) }.disabled(index == 0)
                Button(standalone ? "Move Later" : "Move Down") { move(card, 1) }.disabled(index == cards.count - 1)
                Divider()
                if standalone {
                    let double = Binding<Bool>(get: { doubled.contains(card) }, set: { _ in toggleDouble(card) })
                    Toggle("Double Size", isOn: double).disabled(!roomy)
                    Divider()
                }
                Button("Remove Card") { remove(card) }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: IslandDashboardModule.gripSize, weight: .semibold))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .tint(ink.opacity(0.60))
            .accessibilityLabel("\(card.rawValue) card options")
        }
        .padding(.horizontal, 4)
    }

    /// The Island's grip. The card's menu offers the same moves to VoiceOver.
    private func cardGrip(_ card: ModuleCard, ink: Color) -> some View {
        IslandGripDots()
            .fill(ink.opacity(0.5))
            .frame(width: IslandDashboardModule.gripSize, height: IslandDashboardModule.gripSize)
            .overlay { IslandCardDragGrip(card: card, radius: radius(card)).padding(-7) }
            .help("Drag to reorder or copy to another module")
            .accessibilityHidden(true)
    }

    /// The Island's rules. A card's own surface setting still wins over the panel's theme.
    private func surface(_ card: ModuleCard) -> CardSurface {
        CardSurface(card, panel: theme, custom: CardLayout.override(card))
    }

    /// Artwork a craft leaves alone sits on the same dark card in each of those themes.
    private func keepsCraftArtwork(_ card: ModuleCard) -> Bool {
        theme?.craft != nil && card.keepsOwnArtwork && CardLayout.override(card) == nil
    }

    private func radius(_ card: ModuleCard) -> CGFloat { surface(card).craft?.cardRadius ?? 12 }

    private func edge(_ card: ModuleCard) -> Double {
        let surface = surface(card)
        if surface.craft != nil || keepsCraftArtwork(card) { return 0.18 }
        return surface.edge(system: readings.systemScheme)
    }

    private func headerInk(_ card: ModuleCard) -> Color {
        if keepsCraftArtwork(card) { return CardArtwork.ink(card) ?? .white }
        return surface(card).headerInk(system: readings.systemScheme)
    }

    @ViewBuilder private func background(_ card: ModuleCard) -> some View {
        let surface = surface(card)
        if let craft = surface.craft {
            craft.card.overlay(alignment: .top) { CraftHeaderBand(craft: craft).frame(height: craft.headerBand + 1) }
        } else if keepsCraftArtwork(card) {
            CardArtwork.surface(card, fallback: Color(white: 0.16))
        } else {
            let color: Color = surface.background(weather: weather.forecast?.current)
            CardSurfaceFill(surface: surface, system: readings.systemScheme, background: color, playback: readings.playback)
                .background {
                    // The panel behind may not suit a macOS surface chosen for one card.
                    if let custom = surface.custom, surface.themed, custom.isMac, custom != surface.theme {
                        Color(nsColor: MacGlassView.columnFill)
                    }
                }
        }
    }
}

private struct SidebarCardContent: View {
    let card: ModuleCard
    let now: Date
    let session: ModuleCardSession
    let themed: Bool
    let playVideo: (String) -> Void
    let focusGame: () -> Void
    @ObservedObject private var readings = DesktopCardReadings.shared
    @State private var photoHovered = false

    private func activate() { NSApp.activate() }

    var body: some View {
        Group {
            switch card {
            case .weather:
                IslandWeatherView(weather: readings.weather, native: themed, activateEditor: activate)
            case .battery:
                if readings.batteries.isEmpty {
                    Text("No battery data").font(.system(size: 11)).quietText()
                } else if themed {
                    MacBatteryGauges(batteries: readings.batteries)
                } else {
                    IslandBatteryReadings(batteries: readings.batteries)
                }
            case .playback: EmptyView() // Drawn by ModuleCardsView, where the cassette can fill the card.
            case .calculator: SidebarCalculatorCard(session: session)
            case .notepad: IslandNotepadCard(keepOpen: activate)
            case .worldClock: IslandWorldClockCard(now: now)
            case .mempool: MempoolCard(now: now)
            case .bitcoin: IslandBitcoinCard(bitcoin: readings.bitcoin)
            case .news: IslandNewsCard(news: readings.news, now: now, activateEditor: activate, interactionChanged: { _ in })
            case .selfieCamera:
                SidebarCameraCard(activate: activate)
            case .photos:
                FileShelf(module: .photos, now: now, keepOpen: activate, interaction: { _ in }, photoHovered: photoHovered)
                    .background(PhotoHoverArea(inside: $photoHovered))
            case .calendar, .monitor, .launch, .reminders, .downloads, .stocks, .packages, .convert, .capture, .habits, .internet:
                UtilityCard(module: card, now: now, keepOpen: activate, interaction: { _ in })
            case .rarePepe: RarePepeCard(date: now)
            case .sahur: SahurCard(presented: true, interaction: { _ in }, playVideo: playVideo)
            case .blockfall:
                BlockfallCard(session: session.blocks, wide: false, keepOpen: {
                    activate()
                    focusGame()
                })
            case .life: LifeCard(session: session.life, wide: false)
            case .sweets: BoiledSweetsCard(session: session.sweets, wide: false)
            case .mixer: SoundMixerCard()
            case .radio: PocketRadioCard()
            case .paintChips: PaintChipsCard()
            case .rubberStamps: RubberStampsCard()
            case .kitchenTimer: KitchenTimerCard(now: now)
            case .golf: PocketGolfCard(session: session.golf)
            case .minefield: MinefieldCard(session: session.mines, wide: false)
            case .beatBox: BeatBoxCard()
            case .diceTray: DiceTrayCard(session: session.dice)
            case .moonDial: MoonDialCard(now: now)
            case .honeyRoad: HoneyRoadCard(session: session.trail)
            case .glimmerBay:
                GlimmerBayCard(session: session.bay, keepOpen: {
                    activate()
                    focusGame()
                })
            case .stackReader: StackReaderCard()
            case .qrMaker: QRMakerCard()
            case .wordClues: IslandWordCluesCard(day: IslandWordPuzzle.day(for: now), activateEditor: activate)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SidebarCalculatorCard: View {
    @ObservedObject var session: ModuleCardSession
    var body: some View { IslandCalculatorCard(calculator: $session.calculator) }
}

private struct SidebarCameraCard: View {
    let activate: () -> Void
    @StateObject private var camera = IslandSelfieCamera()
    var body: some View {
        IslandSelfieCameraCard(presented: true, keepOpen: activate, camera: camera)
            .onDisappear { camera.turnOff() }
    }
}

struct IslandCardDragGrip: NSViewRepresentable {
    let card: ModuleCard
    var cardSize = CGSize(width: IslandWidth.medium.card, height: IslandDashboardModule.cardHeight)
    let radius: CGFloat
    var began: () -> Void = {}
    var moved: (CGSize?) -> Void = { _ in }
    var ended: (CGSize?) -> Void = { _ in }

    func makeNSView(context: Context) -> IslandCardDragView { IslandCardDragView() }

    func updateNSView(_ view: IslandCardDragView, context: Context) {
        view.card = card
        view.cardSize = cardSize
        view.radius = radius
        view.began = began
        view.moved = moved
        view.ended = ended
    }
}

final class IslandCardDragView: NSView, NSDraggingSource {
    var card = ModuleCard.weather
    var cardSize = CGSize(width: IslandWidth.medium.card, height: IslandDashboardModule.cardHeight)
    var radius = IslandDashboardModule.cardRadius
    var began: (() -> Void)?
    var moved: ((CGSize?) -> Void)?
    var ended: ((CGSize?) -> Void)?
    private var origin: CGPoint?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) {
        origin = window?.convertPoint(toScreen: event.locationInWindow)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let origin, let window else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        guard hypot(point.x - origin.x, point.y - origin.y) >= 4 else { return }
        let pasteboard = NSPasteboardItem()
        pasteboard.setString(card.rawValue, forType: ModuleCard.pasteboardType)
        let item = NSDraggingItem(pasteboardWriter: pasteboard)
        let image = cardPreview(in: window)
        let local = convert(event.locationInWindow, from: nil)
        // Full screen magnifies the grip along with its card, but the picture keeps its size.
        let unit = abs(convert(CGSize(width: 1, height: 1), from: nil).width)
        item.setDraggingFrame(CGRect(x: local.x - 18 * unit, y: local.y - (image.size.height - 18) * unit,
                                     width: image.size.width * unit, height: image.size.height * unit), contents: image)
        began?()
        beginDraggingSession(with: [item], event: event, source: self)
    }

    /// The card's place in a desktop module. The Island gives the size of its card instead.
    private var slot: CardSlotView? {
        var ancestor = superview
        while let view = ancestor, !(view is ModuleCardsHost) { ancestor = view.superview }
        return ancestor.flatMap { host in CardSlotView.all(in: host).first { $0.card == card } }
    }

    func cardPreview(in window: NSWindow) -> NSImage {
        let slot = slot
        let cardSize = slot?.convert(slot?.bounds ?? .zero, to: nil).size ?? cardSize
        let scale = min(1, IslandWidth.medium.card / cardSize.width)
        let padding: CGFloat = 10
        let face = CGRect(x: padding, y: padding, width: cardSize.width * scale, height: cardSize.height * scale)
        let size = CGSize(width: face.width + 2 * padding, height: face.height + 2 * padding)
        // A double-size card on the Island magnifies this view, so measure the card in the view's own units.
        let unit = abs(convert(CGSize(width: 1, height: 1), from: nil).width)
        let cardRect = CGRect(x: 0, y: bounds.maxY - cardSize.height * unit, width: cardSize.width * unit, height: cardSize.height * unit)
        // The window shows only part of a card at the edge of the list, so draw that card from the list itself.
        let cutOff = slot.map { !$0.visibleRect.insetBy(dx: -1, dy: -1).contains($0.bounds) } ?? false
        let host = cutOff ? slot?.enclosingScrollView?.documentView : window.contentView
        let content = slot?.convert(slot?.bounds ?? .zero, to: host) ?? convert(cardRect, to: host)
        let bitmap = host?.bitmapImageRepForCachingDisplay(in: content)
        if let host, let bitmap { host.cacheDisplay(in: content, to: bitmap) }
        let capture = NSImage(size: cardSize)
        if let bitmap { capture.addRepresentation(bitmap) }
        let title = card.rawValue
        let radius = slot == nil ? radius * scale : radius
        return NSImage(size: size, flipped: false) { _ in
            let outline = NSBezierPath(roundedRect: face, xRadius: radius, yRadius: radius)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = .black.withAlphaComponent(0.38)
            shadow.shadowBlurRadius = 9
            shadow.shadowOffset = CGSize(width: 0, height: -2)
            shadow.set()
            NSColor(white: 0.12, alpha: 0.94).setFill()
            outline.fill()
            NSGraphicsContext.restoreGraphicsState()
            NSGraphicsContext.saveGraphicsState()
            outline.addClip()
            if bitmap != nil {
                capture.draw(in: face, from: .zero, operation: .sourceOver, fraction: 0.94)
            } else {
                (title as NSString).draw(at: CGPoint(x: face.minX + 12, y: face.maxY - 25),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white])
            }
            NSGraphicsContext.restoreGraphicsState()
            NSColor.white.withAlphaComponent(0.20).setStroke()
            outline.stroke()
            return true
        }
    }

    func draggingSession(_ session: NSDraggingSession, movedTo point: NSPoint) {
        let inside = window?.frame.contains(point) == true
        moved?(inside ? dragDelta(to: point) : nil)
    }

    private func dragDelta(to point: NSPoint) -> CGSize? {
        origin.map { CGSize(width: point.x - $0.x, height: $0.y - point.y) }
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? [.copy, .move] : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) {
        let delta = dragDelta(to: point)
        origin = nil
        ended?(operation == .move ? delta : nil)
    }
}

final class CardDropHighlight: NSView {
    /// A plain bar between two cards, instead of an outline around the whole area.
    var isMarker = false { didSet { needsDisplay = true } }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        if isMarker {
            let radius = min(bounds.width, bounds.height) / 2
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
            return
        }
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 9, yRadius: 9)
        let accent = NSColor.controlAccentColor
        accent.withAlphaComponent(0.17).setFill()
        path.fill()
        accent.setStroke()
        path.lineWidth = 1.5
        path.setLineDash([4, 3], count: 2, phase: 0)
        path.stroke()
        let label = "Copy card here" as NSString
        let style: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        let size = label.size(withAttributes: style)
        let labelRect = CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                               width: size.width, height: size.height)
        NSColor.windowBackgroundColor.setFill()
        NSBezierPath(roundedRect: labelRect.insetBy(dx: -9, dy: -5), xRadius: 6, yRadius: 6).fill()
        label.draw(in: labelRect, withAttributes: style)
    }
}
