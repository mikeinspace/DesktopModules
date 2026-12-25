import SwiftUI

/// One of the Mac's cards at its own size of 224 × 140, magnified as a whole to the width of the page.
struct PhoneCard: View {
    static let size = CGSize(width: IslandWidth.medium.card, height: IslandDashboardModule.cardHeight)

    let card: Card
    let theme: IslandTheme
    let session: CardSession
    let scale: CGFloat
    let options: () -> Void
    @ObservedObject private var weather: IslandWeather
    @AppStorage("IslandAccent") private var accentName = "Orange"

    init(card: Card, theme: IslandTheme, session: CardSession, scale: CGFloat, options: @escaping () -> Void) {
        self.card = card
        self.theme = theme
        self.session = session
        self.scale = scale
        self.options = options
        weather = session.weather
    }

    private var surface: CardSurface { CardSurface(card, theme: theme, custom: nil) }
    private var radius: CGFloat { surface.cardTheme.craft?.cardRadius ?? IslandDashboardModule.cardRadius }

    var body: some View {
        styled
            .frame(width: Self.size.width, height: Self.size.height)
            .transformEnvironment(\.displayScale) { (display: inout CGFloat) in display *= max(1, scale) }
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: Self.size.width * scale, height: Self.size.height * scale, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("card." + card.rawValue)
    }

    private var styled: some View {
        let surface = surface
        let craft: ThemeCraft? = surface.craft
        let highlight: Color = theme.accent ?? IslandOptions.color(accentName)
        let accent: Color = surface.accent(system: .dark, highlight: highlight)
        let font: Font? = craft?.isPixel == true ? PixelFont.font(13, bold: false) : nil
        return framed(surface)
            .environment(\.themeCraft, craft)
            .environment(\.macAccent, surface.macAccent)
            .environment(\.islandAccent, accent)
            .tint(accent)
            .environment(\.colorScheme, surface.scheme(system: .dark))
            .font(font)
    }

    private func framed(_ surface: CardSurface) -> some View {
        content
            // Every card keeps the same height, whatever its content asks for.
            .frame(width: Self.size.width, height: Self.size.height - IslandDashboardModule.headerHeight)
            .padding(.top, IslandDashboardModule.headerHeight)
            .overlay(alignment: .top) { header(surface) }
            .craftInk(surface.craft)
            .background {
                CardSurfaceFill(surface: surface, system: .dark, background: surface.background(weather: weather.forecast?.current))
            }
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay {
                CardEdge(craft: surface.cardTheme.craft, radius: radius, top: surface.edge(system: .dark), bottom: 0.04)
                    .allowsHitTesting(false)
            }
            .contentShape(.dragPreview, RoundedRectangle(cornerRadius: radius))
    }

    private func header(_ surface: CardSurface) -> some View {
        let craft: ThemeCraft? = surface.craft
        let ink: Color = surface.headerInk(system: .dark)
        let font: Font = craft?.headerFont ?? .system(size: 13, weight: .semibold, design: surface.headerDesign)
        let height: CGFloat = IslandDashboardModule.headerHeight
        return HStack(spacing: 0) {
            IslandGripDots().fill(ink.opacity(0.48))
                .frame(width: IslandDashboardModule.gripSize, height: IslandDashboardModule.gripSize)
                .padding(IslandDashboardModule.gripInset)
            Text(card.rawValue).font(font).lineLimit(1).minimumScaleFactor(0.82).foregroundStyle(ink).layoutPriority(1)
            if craft == nil { Spacer(minLength: 0) } else { CraftHeaderRule(craft: craft) }
            Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                .foregroundStyle(ink.opacity(0.48)).frame(width: height, height: height)
        }
        .frame(height: height)
        .offset(y: ((craft?.headerBand ?? height) - height) / 2)
        .background(alignment: .top) {
            if let craft { CraftHeaderBand(craft: craft).frame(height: craft.headerBand) }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: options)
        .draggable(card.rawValue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(card.rawValue), card options")
        .accessibilityAddTraits([.isButton, .isHeader])
        .accessibilityAction(.default, options)
        .accessibilityIdentifier("header." + card.rawValue)
    }

    private var content: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            CardContent(card: card, now: tick.date, session: session, themed: surface.themed)
        }
    }
}

private struct CardContent: View {
    let card: Card
    let now: Date
    let session: CardSession
    let themed: Bool

    var body: some View {
        switch card {
        case .weather: IslandWeatherView(weather: session.weather, native: themed, activateEditor: {})
        case .bitcoin: IslandBitcoinCard(bitcoin: session.bitcoin)
        case .news: IslandNewsCard(news: session.news, now: now, activateEditor: {}, interactionChanged: { _ in })
        case .mempool: MempoolCard(now: now)
        case .worldClock: IslandWorldClockCard(now: now)
        case .calculator: PhoneCalculator(session: session)
        case .notepad: IslandNotepadCard(keepOpen: {})
        case .convert:
            ConverterCard(keepOpen: {}).cardFont(size: 12, design: .rounded).controlSize(.small)
                .padding(.horizontal, 10).padding(.bottom, 8)
        case .kitchenTimer: KitchenTimerCard(now: now)
        case .radio: PocketRadioCard()
        case .mixer: SoundMixerCard()
        case .beatBox: BeatBoxCard()
        case .moonDial: MoonDialCard(now: now)
        case .qrMaker: QRMakerCard()
        case .paintChips: PaintChipsCard()
        case .rubberStamps: RubberStampsCard()
        case .sweets: BoiledSweetsCard(session: session.sweets, wide: false)
        case .blockfall: BlockfallCard(session: session.blocks, wide: false, keepOpen: {})
        case .minefield: MinefieldCard(session: session.mines, wide: false)
        case .golf: PocketGolfCard(session: session.golf)
        case .life: LifeCard(session: session.life, wide: false)
        case .diceTray: DiceTrayCard(session: session.dice)
        case .glimmerBay: GlimmerBayCard(session: session.bay, keepOpen: {})
        case .honeyRoad: HoneyRoadCard(session: session.trail)
        default: EmptyView()
        }
    }
}

private struct PhoneCalculator: View {
    @ObservedObject var session: CardSession
    var body: some View { IslandCalculatorCard(calculator: $session.calculator) }
}
