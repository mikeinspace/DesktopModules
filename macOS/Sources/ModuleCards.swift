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

extension ModuleCard {
    /// Cards that do nothing between ticks of the module's clock, so they can stay built behind the note.
    /// Any other card is removed there, because leaving the window is what stops its sound, camera, game or requests.
    /// Add a card only if its content needs no `onDisappear`, and stops its own tasks and timelines at `cardsResting`.
    var restsInPlace: Bool {
        switch self {
        case .weather, .battery, .worldClock, .calculator, .bitcoin, .news, .mixer, .moonDial, .sunClock, .starMap: true
        default: false
        }
    }
}

/// Once a second, or not at all while the cards are out of sight.
struct CardTicks: TimelineSchedule {
    let resting: Bool

    func entries(from start: Date, mode: Mode) -> AnyIterator<Date> {
        var next: Date? = start
        return AnyIterator {
            defer { next = resting ? nil : next?.addingTimeInterval(1) }
            return next
        }
    }
}

/// How far cards can scale, and in how many columns, when they keep their own proportions.
struct CardFit: Equatable {
    /// The size every card is drawn for, on the Island and in modules.
    static let card = CGSize(width: IslandWidth.medium.card, height: IslandDashboardModule.cardHeight)
    static let spacing: CGFloat = 10
    static let largest: CGFloat = 5
    let columns: Int
    let scale: CGFloat

    /// The arrangement with the largest cards that all fit. Too many cards for that scroll at their usual size,
    /// or smaller where the width has no room for one that size. Larger text raises the usual size.
    static func grid(_ count: Int, in size: CGSize, inset: CGFloat, usual: CGFloat = 1) -> CardFit {
        grid(spans: Array(repeating: 1, count: count), in: size, inset: inset, usual: usual)
    }

    /// Double-size cards span two columns and two rows.
    static func grid(spans: [Int], in size: CGSize, inset: CGFloat, usual: CGFloat = 1) -> CardFit {
        let fewest: Int = spans.max() ?? 1
        let cells: Int = max(fewest, spans.reduce(0) { $0 + $1 * $1 })
        func widest(_ columns: Int) -> CGFloat {
            (size.width - CGFloat(columns - 1) * spacing) / CGFloat(columns) / card.width
        }
        let across: Int = min(cells, max(fewest, Int((size.width + spacing) / (card.width * usual + spacing))))
        var best = CardFit(columns: across, scale: max(0.1, min(usual, widest(across))))
        for columns in fewest...cells {
            let rows: Int = CardGrid.places(spans, columns: columns).map { $0.row + $0.rows }.max() ?? 1
            let height = (size.height - 2 * inset - CGFloat(rows - 1) * spacing) / CGFloat(rows) / card.height
            let scale = min(largest, widest(columns), height)
            if scale > best.scale { best = CardFit(columns: columns, scale: scale) }
        }
        return best
    }

    /// One card in a module of any shape. It also shrinks, so the whole card stays in view.
    static func single(in size: CGSize, inset: CGFloat) -> CardFit {
        let height = (size.height - 2 * inset) / card.height
        return CardFit(columns: 1, scale: max(0.1, min(largest, size.width / card.width, height)))
    }

    /// A file module's sidebar, which scrolls.
    static func column(in size: CGSize) -> CardFit {
        CardFit(columns: 1, scale: max(0.1, size.width / card.width))
    }
}

/// Lays out cards in equal columns, with double-size cards covering two columns and two rows.
struct CardGrid: Layout {
    let spans: [Int]
    let columns: Int
    let width: CGFloat
    let spacing: CGFloat

    static func columns(in width: CGFloat, spacing: CGFloat) -> Int {
        max(1, Int((width + spacing) / (IslandWidth.small.card + spacing)))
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
        // As on the Island, a double-size card is as tall as two cards and the space between them.
        let double: CGFloat = 2 * width * CardFit.card.height / CardFit.card.width + spacing
        let natural: [CGFloat] = zip(places, subviews).map { place, view in
            let height: CGFloat = view.sizeThatFits(ProposedViewSize(width: span(place.columns), height: nil)).height
            return place.rows == 2 ? max(height, double) : height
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
        // A web page keeps its own layers.
        if let view = layer.delegate as? NSView, view is BrowserWebView { return false }
        // AppKit's controls already follow the magnification.
        if drawsItself(layer), !(layer.delegate is NSView) || isFromSwiftUI(layer) {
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

    /// In apps built with the macOS 15 SDK, as GitHub's are, SwiftUI puts a view behind every layer it draws.
    private static func isFromSwiftUI(_ layer: CALayer) -> Bool {
        Bundle(for: type(of: layer)).bundleIdentifier?.hasPrefix("com.apple.SwiftUI") == true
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
    private var matchesAgain = false
    private var lastScroll: TimeInterval = 0

    /// The cards that are at least partly in view, with their frames in this view.
    var visibleSlots: [CardDropGap.Slot] {
        CardSlotView.all(in: self).compactMap { slot in
            let frame = slot.convert(slot.bounds, to: self)
            guard frame.intersects(bounds), let index = rootView.cards.firstIndex(of: slot.card) else { return nil }
            return (index, frame)
        }
    }

    func scrollToFirstCard() {
        guard let scroll = CardSlotView.all(in: self).first?.enclosingScrollView, let document = scroll.documentView else { return }
        let top: CGFloat = document.isFlipped ? 0 : document.bounds.maxY - 1
        document.scrollToVisible(CGRect(x: 0, y: top, width: 1, height: 1))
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
        guard scales, !matchesAgain else { return }
        // Some cards only get their layers after this layout.
        matchesAgain = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.matchesAgain = false
            guard let layer = self.layer, let backing: CGFloat = self.window?.backingScaleFactor else { return }
            _ = LayerSharpness.match(layer, in: layer, backing: backing)
        }
    }
}

extension ModuleCardsHost {
    /// Rests the pointer on a cassette, which must keep its hover area while the controls replace it.
    static func checkCassetteHover() {
        // Turns the cassette on for this process only, without saving the preference.
        let defaults = UserDefaults.standard
        let arguments: [String: Any] = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        func use(_ values: [String: Any]) {
            defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain)
            defaults.setVolatileDomain(values, forName: UserDefaults.argumentDomain)
        }
        use(arguments.merging([PlaybackCassette.preference: true]) { _, new in new })
        defer { use(arguments) }
        precondition(defaults.bool(forKey: PlaybackCassette.preference))

        let size = CGRect(x: 0, y: 0, width: 244, height: 170)
        let panel = NSPanel(contentRect: size, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.alphaValue = 0
        let host = ModuleCardsHost(rootView: ModuleCardsView(cards: [.playback], session: ModuleCardSession(),
                                                             move: { _, _ in }, remove: { _ in }, standalone: true))
        host.sizingOptions = []
        host.frame = size
        panel.contentView = host
        panel.orderFrontRegardless()
        defer { panel.close() }
        func settle() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        }
        func areas(in view: NSView) -> [PhotoHoverArea.TrackingView] {
            view.subviews.flatMap { subview in
                (subview as? PhotoHoverArea.TrackingView).map { [$0] } ?? areas(in: subview)
            }
        }
        settle()
        guard let area = areas(in: host).first else { preconditionFailure("The Playback card has no hover area.") }
        area.pointerInside = { true }
        area.refresh()
        settle()
        let after: [PhotoHoverArea.TrackingView] = areas(in: host)
        precondition(after.count == 1 && after.first === area && area.inside)
        precondition(area.followsWindow)

        // An enlarged card only hears about the pointer everywhere through its window.
        panel.setContentSize(CGSize(width: 692, height: 450))
        settle()
        let enlarged: [PhotoHoverArea.TrackingView] = areas(in: host)
        precondition(enlarged.count == 1 && enlarged[0].followsWindow)
        precondition(enlarged[0].convert(enlarged[0].bounds, to: nil).width > 2 * CardFit.card.width)
    }
}

extension ModuleCardsHost {
    /// Whether everything SwiftUI drew has the pixels it covers. Checked by class, because the kind of owner a layer has
    /// depends on the SDK the app was built with.
    private var drawsSharply: Bool {
        guard let root = layer, let backing = window?.backingScaleFactor else { return false }
        var found = 0, wrong = 0
        func look(_ layer: CALayer) {
            if layer.delegate is BrowserWebView { return }
            if ["CGDrawingLayer", "PaintShapeLayer"].contains(String(describing: type(of: layer))) {
                let width: CGFloat = layer.convert(CGRect(x: 0, y: 0, width: 1, height: 1), to: root).width
                found += 1
                if abs(layer.contentsScale - backing * max(1, width)) > 0.01 { wrong += 1 }
            }
            layer.sublayers?.forEach(look)
        }
        look(root)
        return found > 0 && wrong == 0
    }

    /// Lays out an enlarged card in a window that is never shown.
    static func checkSharpness() {
        let size = CGRect(x: 0, y: 0, width: 900, height: 600)
        let panel = NSPanel(contentRect: size, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isReleasedWhenClosed = false
        let host = ModuleCardsHost(rootView: ModuleCardsView(cards: [.calculator], session: ModuleCardSession(), move: { _, _ in },
                                                             remove: { _ in }, standalone: true, expanded: true))
        host.sizingOptions = []
        host.frame = size
        panel.contentView = host
        let limit = Date().addingTimeInterval(3)
        repeat {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        } while !host.drawsSharply && Date() < limit
        precondition(host.visibleSlots.first.map { $0.frame.width > 2 * CardFit.card.width } == true)
        precondition(host.drawsSharply, "Text in enlarged cards is drawn too small and stretched")
        host.rootView = ModuleCardsView(cards: [.calculator, .notepad, .minefield], session: ModuleCardSession(), move: { _, _ in },
                                        remove: { _ in }, standalone: true, expanded: true, doubled: [.calculator])
        for _ in 0..<10 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        host.checkHeaders()
        panel.contentView = nil
        panel.close()
    }

    /// Every card's grip is as large and as far from its corner as the others', at double size too.
    private func checkHeaders() {
        func grips(_ view: NSView) -> [IslandCardDragView] {
            view.subviews.flatMap { ($0 as? IslandCardDragView).map { [$0] } ?? grips($0) }
        }
        let places: [CGRect] = grips(self).compactMap { grip in
            guard let slot = CardSlotView.all(in: self).first(where: { $0.card == grip.card }) else { return nil }
            let card = slot.convert(slot.bounds, to: nil), place = grip.convert(grip.bounds, to: nil)
            return CGRect(x: place.minX - card.minX, y: card.maxY - place.maxY, width: place.width, height: place.height)
        }
        precondition(places.count == rootView.cards.count)
        for place in places {
            precondition(abs(place.minX - places[0].minX) < 0.5 && abs(place.minY - places[0].minY) < 0.5
                && abs(place.width - places[0].width) < 0.5 && abs(place.height - places[0].height) < 0.5)
        }
    }

    /// A live page is laid out at its real size among magnified cards, and only once.
    static func checkBrowserSize() {
        let name = "local.desktopmodules.browser-check.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        BrowserSession.checking(defaults) { session in
            session.open(URL(string: "about:blank")!)
            let size = CGRect(x: 0, y: 0, width: 1420, height: 700)
            let panel = NSPanel(contentRect: size, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.alphaValue = 0
            @MainActor func show(_ cards: [ModuleCard], doubled: [ModuleCard]) -> ModuleCardsHost {
                let host = ModuleCardsHost(rootView: ModuleCardsView(cards: cards, session: ModuleCardSession(), move: { _, _ in },
                                                                     remove: { _ in }, standalone: true, expanded: true, doubled: doubled))
                host.sizingOptions = []
                host.frame = size
                panel.contentView = host
                panel.orderFrontRegardless()
                for _ in 0..<5 {
                    host.layoutSubtreeIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                }
                return host
            }
            func pages(in view: NSView) -> [BrowserWebView] {
                view.subviews.flatMap { ($0 as? BrowserWebView).map { [$0] } ?? pages(in: $0) }
            }
            let host = show([.browser, .calculator, .notepad], doubled: [.browser])
            let shown = pages(in: host)
            precondition(shown.count == 1 && session.holder != nil)
            let page = shown[0], area = page.convert(page.bounds, to: nil)
            precondition(page.bounds.width > 2 * CardFit.card.width && abs(area.width - page.bounds.width) < 0.5)
            let slots = host.visibleSlots.sorted { $0.index < $1.index }
            precondition(slots.count == 3 && abs(slots[0].frame.width - page.bounds.width) < 1)
            // The header and tabs are as large as on the usual-size cards beside it.
            let scale: CGFloat = slots[1].frame.width / CardFit.card.width
            let controls: CGFloat = (IslandDashboardModule.headerHeight + BrowserCard.tabHeight) * scale
            precondition(scale > 1 && slots[0].frame.width > 2 * slots[1].frame.width && abs(slots[0].frame.height - page.bounds.height - controls) < 1.5)
            precondition(host.drawsSharply)
            host.checkHeaders()
            // The double-size card ends level with the two beside it.
            precondition(abs(slots[0].frame.maxY - slots[2].frame.maxY) < 1.5)
            // The far corner of the page takes clicks too.
            precondition(BrowserWebView.holding(host.hitTest(host.superview!.convert(CGPoint(x: area.maxX - 30, y: area.minY + 30), from: nil))) === page)
            // Scrolling down shrinks the header to a strip, and the page takes the room.
            let start = Date(timeIntervalSinceReferenceDate: 0)
            BrowserTopBar.shared.scrolled(to: .init(top: 100, height: 400, room: 2000), at: start)
            BrowserTopBar.shared.scrolled(to: .init(top: 200, height: 400, room: 2000), at: start)
            @MainActor func settle() { for _ in 0..<10 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.05)) } }
            settle()
            // Someone who gets around by keyboard keeps the whole header.
            let strip: CGFloat = NSApp.isFullKeyboardAccessEnabled ? controls : BrowserCard.stripHeight * scale
            precondition(pages(in: host).first === page && abs(slots[0].frame.height - page.bounds.height - strip) < 1.5)
            // A quick change of direction ends at the right size too.
            BrowserTopBar.shared.show()
            RunLoop.main.run(until: Date().addingTimeInterval(0.08))
            BrowserTopBar.shared.scrolled(to: .init(top: 100, height: 400, room: 2000), at: start + 1)
            BrowserTopBar.shared.scrolled(to: .init(top: 200, height: 400, room: 2000), at: start + 1)
            settle()
            precondition(abs(slots[0].frame.height - page.bounds.height - strip) < 1.5 && page.frame == page.superview?.bounds)
            session.editing = true
            session.editing = false
            settle()
            precondition(abs(slots[0].frame.height - page.bounds.height - controls) < 1.5 && page.frame == page.superview?.bounds)
            // A page that can't be reached keeps its own address to try again, and Back returns to the page before it.
            let nowhere = URL(string: "http://127.0.0.1:59999/")!
            session.open(nowhere)
            let limit = Date().addingTimeInterval(15)
            while session.current.problem == nil, Date() < limit { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            precondition(session.current.problem != nil && session.current.address == nowhere && session.canGoBack)
            // The new address is drawn as sharply as the first.
            precondition(host.drawsSharply)
            session.back()
            precondition(session.current.problem == nil && session.current.address?.absoluteString == "about:blank" && !session.canGoBack)
            panel.contentView = nil
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            precondition(session.holder == nil && page.window == nil)
            panel.close()
        }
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
    var expanded = false
    var doubled: [ModuleCard] = []
    var toggleDouble: (ModuleCard) -> Void = { _ in }
    /// Built, but out of sight behind the note.
    var resting = false
    private var single: Bool { standalone && cards.count == 1 }
    var scalesCards: Bool { !cards.isEmpty }
    @ObservedObject var keyboard: KeyboardNavigation
    @ObservedObject private var readability = Readability.shared
    @ObservedObject private var readings = DesktopCardReadings.shared
    @ObservedObject private var weather = DesktopCardReadings.shared.weather
    @ObservedObject private var browserBar = BrowserTopBar.shared
    @AppStorage(PlaybackCassette.preference) private var cassetteMode = false
    @AppStorage("IslandMotion") private var motion = true
    @AppStorage("IslandAccent") private var accentName = "Orange"
    @AppStorage("StudioGlass") private var glass = 1.0
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var playbackHovered = false
    @State private var photoHovered = false
    @State private var playbackInteraction = false

    init(cards: [ModuleCard], session: ModuleCardSession, move: @escaping (ModuleCard, Int) -> Void,
         remove: @escaping (ModuleCard) -> Void, playVideo: @escaping (String) -> Void = { _ in },
         focusGame: @escaping () -> Void = {}, showMenu: @escaping (ModuleCard) -> Void = { _ in },
         standalone: Bool = false, theme: ModuleTheme? = nil, expanded: Bool = false,
         doubled: [ModuleCard] = [], toggleDouble: @escaping (ModuleCard) -> Void = { _ in }, resting: Bool = false) {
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
        self.resting = resting
        keyboard = session.keyboard
    }

    /// Without a pointer, nothing would bring back a header that hides at rest.
    private var keepsHeaders: Bool { voiceOver || keyboard.active || NSApp.isFullKeyboardAccessEnabled }

    /// As on the Island, the cassette fills the card until the pointer reaches it.
    private var cassetteAtRest: Bool { cassetteMode && !playbackHovered && !playbackInteraction && !keepsHeaders }
    private var showsPhotoControls: Bool { photoHovered || keepsHeaders }
    /// The browser's header makes way for the page in full screen, where it is at its largest.
    private var browserTucked: Bool { expanded && browserBar.isTucked && !keepsHeaders }

    var body: some View {
        GeometryReader { area in
            cardList(in: area.size)
        }
        .environment(\.strongContrast, readability.strong)
        .environment(\.keyboardNavigation, keyboard.active)
        .environment(\.cardsResting, resting)
        .task(id: resting ? [] : cards) { await refreshReadings() }
    }

    /// Cards grow and shrink in proportion. Room they can't use stays empty.
    private func fit(_ spans: [Int], in size: CGSize) -> CardFit {
        if single { return .single(in: size, inset: Self.listInset) }
        // Scroll bars that are always visible take their width from the list.
        let bar: CGFloat = NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
        let room = CGSize(width: max(1, size.width - bar), height: size.height)
        return standalone ? .grid(spans: spans, in: room, inset: Self.listInset, usual: readability.cardScale) : .column(in: room)
    }

    private func cardList(in size: CGSize) -> some View {
        // Double size needs other cards to stand beside, and has nothing to show for itself in a single column.
        let roomy: Bool = standalone && !single && CardGrid.columns(in: size.width, spacing: CardFit.spacing) > 1
        let spans: [Int] = cards.map { roomy && doubled.contains($0) ? 2 : 1 }
        let fit: CardFit = fit(spans, in: size)
        let spacing: CGFloat = standalone || expanded ? CardFit.spacing : 6
        let mixesSizes: Bool = spans.contains(2)
        return ScrollView {
            VStack(spacing: 6) {
                if cards.isEmpty {
                    Text(standalone ? "Drag a card here from the Island or click + to add one." :
                         "Drag a card here from the Island.")
                        .font(.system(size: 11)).multilineTextAlignment(.center)
                        .quietText().padding(8)
                }
                if mixesSizes {
                    let grid = CardGrid(spans: spans, columns: fit.columns, width: CardFit.card.width * fit.scale, spacing: spacing)
                    grid { gridCards(grid, scale: fit.scale, roomy: roomy) }
                } else {
                    LazyVGrid(columns: columns(fit), spacing: spacing) {
                        ForEach(Array(cards.enumerated()), id: \.element) { index, card in
                            if showsPage(card, scale: fit.scale) {
                                livePage(index: index, roomy: roomy, usual: fit.scale, width: CardFit.card.width * fit.scale)
                            } else {
                                ScaledCard(scale: fit.scale) {
                                    magnified(cardView(card, index: index, roomy: roomy), by: fit.scale)
                                }
                                .background { CardSlot(card: card) }
                            }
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

    private func gridCards(_ grid: CardGrid, scale usual: CGFloat, roomy: Bool) -> some View {
        ForEach(Array(cards.enumerated()), id: \.element) { index, card in
            let double: Bool = doubled.contains(card)
            let enlargement: CGFloat = double ? (2 * grid.width + grid.spacing) / grid.width : 1
            let scale: CGFloat = usual * enlargement
            if showsPage(card, scale: scale, doubled: double) {
                livePage(index: index, roomy: roomy, usual: usual, width: CardFit.card.width * scale, fillsHeight: double)
            } else {
                ScaledCard(scale: scale, fillsHeight: double) {
                    magnified(cardView(card, index: index, roomy: roomy, enlargement: enlargement), by: scale)
                }
                .background { CardSlot(card: card) }
            }
        }
    }

    private func showsPage(_ card: ModuleCard, scale: CGFloat, doubled: Bool = false) -> Bool {
        card == .browser && BrowserCard.isLive(width: CardFit.card.width * scale, doubled: doubled)
    }

    /// The browser at its real size. A magnified page would be blurry, and macOS would send it the pointer only over
    /// the card's original area. Its corners and header still match the other cards.
    private func livePage(index: Int, roomy: Bool, usual: CGFloat, width: CGFloat, fillsHeight: Bool = false) -> some View {
        ScaledCard(scale: 1, fillsHeight: fillsHeight) {
            cardView(.browser, index: index, roomy: roomy, enlargement: 1 / usual, liveWidth: width)
        }
        .background { CardSlot(card: .browser) }
    }

    private func magnified<Card: View>(_ card: Card, by scale: CGFloat) -> some View {
        // Symbols that arrive as images are chosen for this scale. ModuleCardsHost sharpens the rest.
        card.transformEnvironment(\.displayScale) { (display: inout CGFloat) in display *= max(1, scale) }
            .environment(\.cardMagnification, scale)
            .scaleEffect(scale, anchor: .topLeading)
    }

    private func columns(_ fit: CardFit) -> [GridItem] {
        let item = GridItem(.fixed(CardFit.card.width * fit.scale), spacing: CardFit.spacing, alignment: .top)
        return Array(repeating: item, count: fit.columns)
    }

    private func refreshReadings() async {
        guard !cards.isEmpty, !resting else { return }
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
    private func cardView(_ card: ModuleCard, index: Int, roomy: Bool, enlargement: CGFloat = 1, liveWidth: CGFloat? = nil) -> some View {
        let surface = surface(card)
        let craft: ThemeCraft? = surface.craft
        let highlight: Color = surface.theme.accent ?? IslandOptions.color(accentName)
        let accent: Color = surface.accent(system: readings.systemScheme, highlight: highlight)
        let scheme: ColorScheme = surface.scheme(system: readings.systemScheme)
        return cardBody(card, index: index, roomy: roomy, enlargement: enlargement, liveWidth: liveWidth)
            .environment(\.themeCraft, craft)
            .environment(\.macAccent, surface.macAccent)
            .environment(\.islandAccent, accent)
            .tint(accent)
            .environment(\.colorScheme, scheme)
    }

    /// The Island's card: the same size, with the header over the top and the content filling the rest.
    /// A double-size card is magnified by its enlargement, so its corners and edge are drawn that much finer to match the others.
    private func cardBody(_ card: ModuleCard, index: Int, roomy: Bool, enlargement: CGFloat, liveWidth: CGFloat?) -> some View {
        let corner: CGFloat = radius(card) / enlargement
        let resting: Bool = card == .playback && cassetteAtRest
        // As large as the headers of the usual-size cards beside it. A live page is laid out at its real size, so its
        // enlargement is below 1 and this magnifies its header.
        let headerScale: CGFloat = 1 / enlargement
        let extra: CGFloat = liveWidth == nil ? IslandDashboardModule.extraHeight(headerScale: headerScale) : 0
        let tucked: Bool = card == .browser && liveWidth != nil && browserTucked
        let header: CGFloat = tucked ? BrowserCard.stripHeight : IslandDashboardModule.headerHeight
        let headerHeight: CGFloat = card == .photos || resting ? 0 : header * headerScale
        let height: CGFloat = liveWidth.map { $0 * CardFit.card.height / CardFit.card.width } ?? CardFit.card.height
        let contentHeight: CGFloat = height - headerHeight
        let showsHeader: Bool = !resting && !tucked && (card != .photos || showsPhotoControls)
        let surface = surface(card)
        return cardContent(card, resting: resting, corner: IslandDashboardModule.cardRadius / enlargement, roomy: roomy, liveWidth: liveWidth, headerScale: headerScale)
            .frame(minHeight: contentHeight, idealHeight: contentHeight, maxHeight: .infinity)
            .padding(.top, headerHeight)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .top) {
                scaledHeader(card, index: index, roomy: roomy, liveWidth: liveWidth, scale: headerScale)
                    .opacity(showsHeader ? 1 : 0)
                    .allowsHitTesting(showsHeader)
                    .accessibilityHidden(!showsHeader)
            }
            .overlay(alignment: .top) {
                if tucked { BrowserStrip(ink: headerInk(card), scale: headerScale) }
            }
            .animation(motion && !reducedMotion ? .easeInOut(duration: 0.2) : nil, value: tucked)
            .craftInk(surface.craft)
            .background { background(card) }
            .environment(\.cardExtraHeight, extra)
            .background { if card == .playback { playbackHoverArea } }
            .clipShape(RoundedRectangle(cornerRadius: corner))
            // The same lit edge as a card on the Island.
            .overlay {
                GeometryReader { area in
                    CardEdge(craft: surface.cardTheme.craft, radius: radius(card), top: surface.edge(system: readings.systemScheme), bottom: 0.04)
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

    /// The header at the size every card in the module shares, over a card or page that is not drawn at that size.
    @ViewBuilder private func scaledHeader(_ card: ModuleCard, index: Int, roomy: Bool, liveWidth: CGFloat?, scale: CGFloat) -> some View {
        if liveWidth != nil || scale < 1 {
            let width: CGFloat = liveWidth ?? CardFit.card.width
            magnified(cardHeader(card, index: index, roomy: roomy, liveWidth: liveWidth).frame(width: width / scale), by: scale)
                .frame(width: width, height: IslandDashboardModule.headerHeight * scale, alignment: .topLeading)
        } else {
            cardHeader(card, index: index, roomy: roomy, liveWidth: nil)
        }
    }

    @ViewBuilder private func cardContent(_ card: ModuleCard, resting: Bool, corner: CGFloat, roomy: Bool, liveWidth: CGFloat?, headerScale: CGFloat) -> some View {
        if resting, !card.restsInPlace {
            Color.clear
        } else if card == .playback {
            playbackView(atRest: resting, corner: corner)
        } else if card == .browser {
            BrowserCard(live: liveWidth != nil, wide: (liveWidth ?? 0) >= BrowserCard.wideWidth,
                        tucked: liveWidth != nil && browserTucked, scale: BrowserCard.scale(width: liveWidth ?? CardFit.card.width), controls: headerScale,
                        keepOpen: { NSApp.activate() },
                        enlarge: roomy && !doubled.contains(.browser) ? { toggleDouble(.browser) } : nil)
        } else {
            let themed: Bool = surface(card).themed
            TimelineView(CardTicks(resting: resting)) { tick in
                SidebarCardContent(card: card, now: tick.date, session: session, themed: themed,
                                   photoHovered: card == .photos && showsPhotoControls,
                                   playVideo: playVideo, focusGame: focusGame)
            }
            .background { if card == .photos { PhotoHoverArea(inside: $photoHovered).onDisappear { photoHovered = false } } }
        }
    }

    private func playbackView(atRest: Bool, corner: CGFloat) -> some View {
        // One container for the cassette and the controls. Without it, SwiftUI also replaces the hover area
        // when they swap, which reports that the pointer left and swaps them back, without end.
        ZStack {
            IslandPlaybackView(playback: readings.playback, interactionChanged: { _ in }, sourceOpened: {},
                               cassetteRadius: corner, cassetteAtRest: atRest,
                               playbackInteraction: $playbackInteraction) {
                IslandCover(playback: readings.playback).frame(width: 56, height: 56)
            }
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

    private func cardHeader(_ card: ModuleCard, index: Int, roomy: Bool, liveWidth: CGFloat?) -> some View {
        let surface = surface(card)
        let craft: ThemeCraft? = surface.craft
        let ink: Color = headerInk(card)
        let font: Font = .system(size: 13, weight: .semibold, design: surface.headerDesign)
        return HStack(spacing: 0) {
            cardGrip(card, ink: ink)
            if let liveWidth {
                BrowserBar(ink: ink, wide: liveWidth >= BrowserCard.wideWidth, keepOpen: { NSApp.activate() })
            } else {
                Text(card.rawValue).font(font).lineLimit(1).minimumScaleFactor(0.82)
                    .foregroundStyle(ink).layoutPriority(1)
                    .keyStop { showMenu(card) }
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            if card == .playback { CassetteToggle(ink: ink) }
            if card == .gita, !(roomy && doubled.contains(.gita)) { GitaTurns() }
            if card.isFidget { FidgetHeader(card: card, ink: ink) }
            Menu {
                Button(standalone ? "Move Earlier" : "Move Up") { move(card, -1) }.disabled(index == 0)
                Button(standalone ? "Move Later" : "Move Down") { move(card, 1) }.disabled(index == cards.count - 1)
                Divider()
                if standalone {
                    let double = Binding<Bool>(get: { doubled.contains(card) }, set: { _ in toggleDouble(card) })
                    Toggle("Double Size", isOn: double).disabled(!roomy)
                    Divider()
                }
                if card == .browser {
                    ForEach(BrowserSession.shared.actions) { action in
                        Button(action.title) { action.run() }.disabled(!action.enabled)
                    }
                    Divider()
                }
                Button("Remove Card") { remove(card) }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: IslandDashboardModule.gripSize, weight: .semibold))
                    .foregroundStyle(ink.opacity(card == .photos ? 0.92 : 0.48))
                    .frame(width: IslandDashboardModule.headerHeight, height: IslandDashboardModule.headerHeight)
                    .contentShape(Rectangle())
            }
            // The borderless style adds space of its own around the label.
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("\(card.rawValue) card options")
        }
        .frame(height: IslandDashboardModule.headerHeight)
        .offset(y: ((craft?.headerBand ?? IslandDashboardModule.headerHeight) - IslandDashboardModule.headerHeight) / 2)
        .background(alignment: .top) {
            if card == .photos {
                LinearGradient(colors: [.black.opacity(0.68), .clear], startPoint: .top, endPoint: .bottom)
                    .allowsHitTesting(false)
            } else if let craft, craft == .aqua {
                AquaHeaderBand().frame(height: craft.headerBand).allowsHitTesting(false)
            }
        }
    }

    /// The Island's grip. The card's menu offers the same moves to VoiceOver.
    private func cardGrip(_ card: ModuleCard, ink: Color) -> some View {
        IslandGripDots()
            .fill(ink.opacity(card == .photos ? 0.9 : card == .notepad ? 0.52 : 0.48))
            .frame(width: IslandDashboardModule.gripSize, height: IslandDashboardModule.gripSize)
            .padding(IslandDashboardModule.gripInset)
            .overlay { IslandCardDragGrip(card: card, radius: radius(card)) }
            .help("Drag to reorder or copy to another module")
            .accessibilityHidden(true)
    }

    /// The Island's rules. A card's own surface setting still wins over the panel's theme.
    private func surface(_ card: ModuleCard) -> CardSurface {
        CardSurface(card, panel: theme, custom: CardLayout.override(card))
    }

    /// A craft sets the corners and edge of every card, also those that keep their own artwork.
    private func radius(_ card: ModuleCard) -> CGFloat {
        surface(card).cardTheme.craft?.cardRadius ?? IslandDashboardModule.cardRadius
    }

    private func headerInk(_ card: ModuleCard) -> Color { surface(card).headerInk(system: readings.systemScheme) }

    private func background(_ card: ModuleCard) -> some View {
        let surface = surface(card)
        let color: Color = surface.background(weather: weather.forecast?.current)
        return CardSurfaceFill(surface: surface, system: readings.systemScheme, background: color, playback: readings.playback)
            .background {
                // The panel behind may not suit a macOS surface chosen for one card.
                if let custom = surface.custom, surface.themed, custom.isMac, custom != surface.theme {
                    Color(nsColor: MacGlassView.columnFill)
                }
            }
            .opacity(surface.opacity(glass))
            .background {
                // These cards are drawn for the Island's dark background, and a light panel would wash out their text.
                if surface.theme == .standard, surface.opacity(glass) < 1 { IslandSurface(theme: .standard, notch: false) }
            }
    }
}

private struct SidebarCardContent: View {
    let card: ModuleCard
    let now: Date
    let session: ModuleCardSession
    let themed: Bool
    let photoHovered: Bool
    let playVideo: (String) -> Void
    let focusGame: () -> Void
    @ObservedObject private var readings = DesktopCardReadings.shared

    private func activate() { NSApp.activate() }

    var body: some View {
        Group {
            switch card {
            case .weather:
                IslandWeatherView(weather: readings.weather, native: themed, activateEditor: activate)
            case .battery:
                if readings.batteries.isEmpty {
                    Label("No battery data", systemImage: "battery.0").font(.system(size: 11)).quietText()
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
            case .browser: EmptyView() // Drawn by ModuleCardsView, which knows how large the card is.
            case .lavaLamp: LavaLampCard()
            case .zenGarden: ZenGardenCard()
            case .rainWindow: RainWindowCard()
            case .fishTank: FishTankCard(now: now)
            case .paint: PaintCard(keepOpen: activate)
            case .pixelPad: PixelPadCard(keepOpen: activate)
            case .spinArt: SpinArtCard(keepOpen: activate)
            case .pocketSynth: PocketSynthCard()
            case .tipSplitter: TipSplitterCard(keepOpen: activate)
            case .luckyBall: LuckyBallCard()
            case .fortuneCookie: FortuneCookieCard(now: now)
            case .whitePaper: WhitePaperCard()
            case .gita: GitaCard()
            case .crossword: MiniCrosswordCard(now: now, keepOpen: activate)
            case .cryptogram: CryptogramCard(keepOpen: activate)
            case .sudoku: MiniSudokuCard(keepOpen: activate)
            case .memoryMatch: MemoryMatchCard()
            case .slidingTiles: SlidingTilesCard(keepOpen: activate)
            case .sunClock: SunClockCard(now: now)
            case .metronome: MetronomeCard()
            case .starMap: StarMapCard(now: now)
            case .threePeaks: ThreePeaksCard()
            case .kaleidoscope: KaleidoscopeCard(keepOpen: activate)
            case .musicBox: MusicBoxCard()
            case .artGallery: ArtGalleryCard()
            case .typewriter: TypewriterCard(keepOpen: activate)
            case .bubbleWrap: BubbleWrapCard()
            case .newtonsCradle: NewtonsCradleCard()
            case .fidgetSpinner: FidgetSpinnerCard()
            case .switchPanel: SwitchPanelCard()
            case .pinArt: PinArtCard()
            case .worryBeads: WorryBeadsCard()
            case .magneticSand: MagneticSandCard()
            case .slime: SlimeCard()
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
    /// The window the drag began in. The Island can turn the page during a drag, which takes this view out of it.
    private(set) weak var home: NSWindow?
    /// Keeps the view until its drag ends.
    private static var dragged: IslandCardDragView?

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
        home = window
        Self.dragged = self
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
        let inside = home?.frame.contains(point) == true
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
        Self.dragged = nil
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
