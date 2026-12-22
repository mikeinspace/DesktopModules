import AppKit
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

    private enum CodingKeys: String, CodingKey { case cards, showsCards }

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
    }

    static func displayWidth(in contentWidth: CGFloat) -> CGFloat {
        max(0, min(IslandWidth.medium.card, contentWidth))
    }

    mutating func insert(_ card: ModuleCard) {
        guard ModuleCard.available.contains(card) else { return }
        if !cards.contains(card) { cards.append(card) }
        showsCards = true
    }

    mutating func move(_ card: ModuleCard, by offset: Int) {
        guard let index = cards.firstIndex(of: card), cards.indices.contains(index + offset) else { return }
        cards.swapAt(index, index + offset)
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
    private var lastRead = Date.distantPast
    private var batteryTask: Task<[IslandBattery], Never>?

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

struct ModuleCardsView: View {
    var cards: [ModuleCard]
    let move: (ModuleCard, Int) -> Void
    let remove: (ModuleCard) -> Void
    var playVideo: (String) -> Void = { _ in }
    var standalone = false
    var craft: ThemeCraft?
    @ObservedObject private var readings = DesktopCardReadings.shared

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if cards.isEmpty {
                    Text(standalone ? "Drag a card here from the Island or click + to add one." :
                         "Drag a card here from the Island.")
                        .font(.caption).multilineTextAlignment(.center)
                        .foregroundStyle(.secondary).padding(8)
                }
                LazyVGrid(columns: standalone && cards.count > 1
                    ? [GridItem(.adaptive(minimum: IslandWidth.small.card), spacing: 8, alignment: .top)]
                    : [GridItem(.flexible(minimum: 0), spacing: 6, alignment: .top)],
                          alignment: .leading, spacing: standalone ? 8 : 6) {
                  ForEach(Array(cards.enumerated()), id: \.element) { index, card in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(card.rawValue).font(craft(for: card)?.headerFont ?? .system(size: 13, weight: .semibold, design: CardArtwork.headerDesign(card))).lineLimit(1)
                                .foregroundStyle(craft(for: card)?.headerInk ?? headerInk(card)).layoutPriority(1)
                                .accessibilityAddTraits(.isHeader)
                            CraftHeaderRule(craft: craft(for: card))
                            Menu {
                                Button(standalone ? "Move Earlier" : "Move Up") { move(card, -1) }.disabled(index == 0)
                                Button(standalone ? "Move Later" : "Move Down") { move(card, 1) }.disabled(index == cards.count - 1)
                                Divider()
                                Button("Remove Card") { remove(card) }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: IslandDashboardModule.gripSize, weight: .semibold))
                            }
                            .menuStyle(.borderlessButton)
                            .menuIndicator(.hidden)
                            .fixedSize()
                            .tint((craft(for: card)?.headerInk ?? headerInk(card)).opacity(0.60))
                            .accessibilityLabel("\(card.rawValue) card options")
                        }
                        .padding(.horizontal, 4)
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            SidebarCardContent(card: card, now: tick.date, playVideo: playVideo)
                        }
                        .frame(height: IslandDashboardModule.cardHeight - IslandDashboardModule.headerHeight)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .craftInk(craft(for: card), otherwise: headerInk(card))
                    .background { background(card) }
                    .clipShape(RoundedRectangle(cornerRadius: radius(card)))
                    // The same lit edge as a card on the Island.
                    .overlay {
                        if let craft = craft(for: card), craft.isRetro { CraftCardEdge(craft: craft, radius: radius(card)) }
                        RoundedRectangle(cornerRadius: radius(card))
                            .strokeBorder(LinearGradient(colors: craft(for: card)?.isRetro == true ? [.clear] : [.white.opacity(0.18), .white.opacity(0.04)],
                                                         startPoint: .top, endPoint: .bottom))
                            .allowsHitTesting(false)
                    }
                    .environment(\.themeCraft, craft(for: card))
                    .environment(\.macAccent, craft(for: card)?.accent)
                    .environment(\.islandAccent, craft(for: card)?.accent ?? IslandColors.accent)
                    .tint(craft(for: card)?.accent ?? IslandColors.accent)
                    .environment(\.colorScheme, craft(for: card)?.isLight == true ? .light : .dark)
                    .font(craft(for: card)?.isPixel == true ? PixelFont.font(13, bold: false) : nil)
                  }
                }
            }
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
        }
        .task(id: cards) {
            guard !cards.isEmpty else { return }
            while !Task.isCancelled {
                if cards.contains(.weather) || cards.contains(.garden) { readings.weather.refresh() }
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
    }
    /// A card's own surface setting still wins over the panel's theme.
    private func craft(for card: ModuleCard) -> ThemeCraft? {
        if card.keepsOwnArtwork { return nil }
        if let theme = CardLayout.override(card) { return theme.craft }
        return craft
    }

    private func radius(_ card: ModuleCard) -> CGFloat { craft(for: card)?.cardRadius ?? 12 }

    private func headerInk(_ card: ModuleCard) -> Color {
        if let craft = craft(for: card) { return craft.ink }
        if let theme = CardLayout.override(card) { return theme.accent ?? .white }
        switch card {
        case .notepad: return IslandNotepadCard.ink
        case .news: return IslandNewsCard.ink
        default: return CardArtwork.ink(card) ?? .white
        }
    }

    @ViewBuilder private func background(_ card: ModuleCard) -> some View {
        if let craft = craft(for: card) {
            craft.card.overlay(alignment: .top) { CraftHeaderBand(craft: craft).frame(height: craft.headerBand + 1) }
        } else if let theme = CardLayout.override(card), !theme.usesPanelStyle {
            ZStack {
                IslandSurface(theme: theme, notch: false)
                Color.black.opacity(0.25)
            }
        } else {
            let fill: Color = card == .notepad ? IslandNotepadCard.paper :
                card == .news ? IslandNewsCard.paper : Color(white: 0.16)
            CardArtwork.surface(card, fallback: fill)
        }
    }

}

private struct SidebarCardContent: View {
    let card: ModuleCard
    let now: Date
    let playVideo: (String) -> Void
    @ObservedObject private var readings = DesktopCardReadings.shared
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @AppStorage("IslandMotion") private var motion = true
    @State private var calculator = IslandCalculator()
    @State private var playbackInteraction = false
    @State private var photoHovered = false

    private func activate() { NSApp.activate() }

    var body: some View {
        Group {
            switch card {
            case .weather:
                IslandWeatherView(weather: readings.weather, native: true, activateEditor: activate)
            case .battery:
                if readings.batteries.isEmpty {
                    Text("No battery data").font(.caption).foregroundStyle(.secondary)
                } else { MacBatteryGauges(batteries: readings.batteries) }
            case .playback:
                IslandPlaybackView(playback: readings.playback, interactionChanged: { _ in }, sourceOpened: {},
                                   cassetteAtRest: false, playbackInteraction: $playbackInteraction) {
                    IslandCover(playback: readings.playback).frame(width: 44, height: 44)
                }
            case .calculator: IslandCalculatorCard(calculator: $calculator)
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
            case .blockfall: SidebarBlockfallCard(activate: activate)
            case .garden:
                PixelGardenCard(now: now, code: readings.weather.unavailable ? 0 : (readings.weather.forecast?.current.code ?? 0),
                               southern: (readings.weather.place?.latitude ?? 0) < 0,
                               animate: motion && !reducedMotion, interaction: { _ in })
            case .life: SidebarLifeCard()
            case .wordClues: IslandWordCluesCard(day: IslandWordPuzzle.day(for: now), activateEditor: activate)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SidebarBlockfallCard: View {
    let activate: () -> Void
    @StateObject private var session = BlockSession()
    var body: some View { BlockfallCard(session: session, wide: false, keepOpen: activate) }
}

private struct SidebarLifeCard: View {
    @StateObject private var session = LifeSession()
    var body: some View { LifeCard(session: session, wide: false) }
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
    let cardSize: CGSize
    let radius: CGFloat
    let began: () -> Void
    let moved: (CGSize?) -> Void
    let ended: (CGSize?) -> Void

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
        item.setDraggingFrame(CGRect(x: local.x - 18, y: local.y - image.size.height + 18,
                                     width: image.size.width, height: image.size.height), contents: image)
        began?()
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func cardPreview(in window: NSWindow) -> NSImage {
        let scale = min(1, IslandWidth.medium.card / cardSize.width)
        let padding: CGFloat = 10
        let face = CGRect(x: padding, y: padding, width: cardSize.width * scale, height: cardSize.height * scale)
        let size = CGSize(width: face.width + 2 * padding, height: face.height + 2 * padding)
        let cardRect = CGRect(x: 0, y: bounds.maxY - cardSize.height, width: cardSize.width, height: cardSize.height)
        let host = window.contentView
        let content = convert(cardRect, to: host)
        let bitmap = host?.bitmapImageRepForCachingDisplay(in: content)
        if let host, let bitmap { host.cacheDisplay(in: content, to: bitmap) }
        let capture = NSImage(size: cardSize)
        if let bitmap { capture.addRepresentation(bitmap) }
        let title = card.rawValue
        let radius = radius * scale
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
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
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
