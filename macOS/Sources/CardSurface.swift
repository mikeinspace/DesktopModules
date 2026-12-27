import SwiftUI

/// Decides how a theme reaches a card. The Island and desktop modules share these rules.
struct CardSurface {
    let card: IslandDashboardModule
    let theme: IslandTheme
    /// The card's own surface setting, which wins over the surrounding theme.
    let custom: IslandTheme?

    init(_ card: IslandDashboardModule, theme: IslandTheme, custom: IslandTheme?) {
        self.card = card
        self.theme = theme
        self.custom = custom
    }

    /// Follows a desktop panel's theme. Panels without an Island equivalent use the Default look.
    init(_ card: IslandDashboardModule, panel: ModuleTheme?, custom: IslandTheme?) {
        let match: IslandTheme = panel.flatMap { IslandTheme(rawValue: $0.rawValue) } ?? .standard
        self.init(card, theme: match, custom: custom)
    }

    var cardTheme: IslandTheme { custom ?? theme }
    /// Panel-style themes show through the card, unless it keeps its own artwork.
    var themed: Bool { cardTheme.usesPanelStyle && !card.keepsOwnArtwork }
    var craft: ThemeCraft? { themed ? cardTheme.craft : nil }
    var macAccent: Color? { themed ? cardTheme.accent : nil }
    var headerDesign: Font.Design { themed ? .default : CardArtwork.headerDesign(card) }

    /// Card opacity from Settings. Paper-like cards fade less, so their dark text stays readable.
    func opacity(_ setting: Double) -> Double {
        CardArtwork.stationery(card) || CardArtwork.keepsPaper(card) ? 0.85 + setting * 0.15 : setting
    }

    func scheme(system: ColorScheme) -> ColorScheme {
        themed ? cardTheme.scheme(system: system) : .dark
    }

    func edge(system: ColorScheme) -> Double {
        guard themed else { return 0.12 }
        return scheme(system: system) == .dark ? 0.20 : 0.68
    }

    func headerInk(system: ColorScheme) -> Color {
        if themed { return cardTheme.craft?.ink ?? .primary }
        if card == .photos || card == .artGallery { return .white }
        if let custom, !custom.usesPanelStyle { return custom.accent ?? .white }
        switch card {
        case .notepad: return IslandNotepadCard.ink(at: CardArtwork.opacity)
        case .news: return IslandNewsCard.ink(at: CardArtwork.opacity)
        default:
            if let ink = CardArtwork.ink(card) { return ink }
            // The remaining surfaces are dark, where a light theme's deep accent would disappear.
            let accent: Color? = theme.scheme(system: system) == .dark ? theme.accent : nil
            return accent ?? .white
        }
    }

    func accent(system: ColorScheme, highlight: Color) -> Color {
        // These two draw their controls in the accent on their own dark artwork.
        if card == .life || card == .selfieCamera { return headerInk(system: system) }
        return custom?.accent ?? highlight
    }

    /// The color behind a card without artwork of its own.
    func background(weather: IslandWeather.Forecast.Current?) -> Color {
        switch card {
        case .weather: IslandWeatherView.sky(weather)
        case .sahur: CardArtwork.color(0x171c32)
        case .notepad: IslandNotepadCard.paper
        case .news: IslandNewsCard.paper
        default: theme.usesPanelStyle ? IslandColors.footer : theme.panel
        }
    }
}

struct CardSurfaceFill: View {
    let surface: CardSurface
    let system: ColorScheme
    let background: Color
    let playback: IslandPlayback

    var body: some View {
        ZStack {
            if surface.themed {
                themedFill
            } else if let custom = surface.custom, !custom.usesPanelStyle {
                IslandSurface(theme: custom, notch: false)
                Color.black.opacity(0.25)
            } else {
                CardArtwork.surface(surface.card, fallback: background)
            }
            if !surface.themed, surface.card == .playback { PlaybackGlow(playback: playback) }
            LinearGradient(colors: [.white.opacity(0.045), .clear], startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder private var themedFill: some View {
        if let craft = surface.craft {
            craft.card
        } else {
            let dark: Bool = surface.scheme(system: system) == .dark
            if let custom = surface.custom, !custom.isMac, custom != surface.theme {
                IslandSurface(theme: custom, notch: false)
            }
            MaterialVeil(theme: surface.cardTheme, dark: dark)
        }
    }
}

/// The translucent layer between a theme's background and a card's content.
struct MaterialVeil: View {
    let theme: IslandTheme
    let dark: Bool

    var body: some View {
        ZStack {
            // Quiet the grain of a dark material so small text stays readable.
            let material = ModuleTheme(rawValue: theme.rawValue)
            if dark, let material, material.usesSlabTexture {
                Color.black.opacity(material.cardShade)
            }
            Color.white.opacity(dark ? 0.11 : material?.cardVeil ?? 0.55)
        }
    }
}

private struct PlaybackGlow: View {
    @ObservedObject var playback: IslandPlayback

    var body: some View {
        if playback.track != nil {
            IslandCover(playback: playback).blur(radius: 32).opacity(0.16)
        }
    }
}

/// Colored battery readings for cards that don't take on a panel-style theme.
struct IslandBatteryReadings: View {
    let batteries: [IslandBattery]
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || !motion }

    var body: some View {
        Group {
            if batteries.count == 1, let battery = batteries.first {
                batteryReading(battery, prominent: true)
                    .padding(.horizontal, 15)
                    .padding(.bottom, 6)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 2), spacing: 7) {
                    ForEach(batteries.prefix(4)) { battery in
                        batteryReading(battery, prominent: false)
                            .padding(.horizontal, 6)
                            .frame(height: 43)
                            .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 7)
                .padding(.bottom, 10)
            }
        }
    }

    private func batteryReading(_ battery: IslandBattery, prominent: Bool) -> some View {
        VStack(alignment: .leading, spacing: prominent ? 12 : 0) {
            HStack(spacing: prominent ? 12 : 5) {
                Image(systemName: battery.icon)
                    .font(.system(size: prominent ? 30 : 17, weight: .medium))
                    .foregroundStyle(battery.accent)
                    .frame(width: prominent ? 39 : 20)
                VStack(alignment: .leading, spacing: prominent ? 4 : 1) {
                    Text(battery.cardName)
                        .font(.system(size: prominent ? 14 : 11, weight: .medium))
                        .lineLimit(prominent ? 2 : 1)
                        .minimumScaleFactor(0.85)
                    HStack(spacing: prominent ? 7 : 4) {
                        Text("\(battery.percent)%")
                            .font(.system(size: prominent ? 32 : 14, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.8)
                        if battery.charging {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: prominent ? 18 : 11, weight: .semibold))
                        } else if battery.percent <= 20 {
                            Image(systemName: "exclamationmark.circle.fill").font(.caption2)
                        }
                    }
                    .foregroundStyle(battery.accent)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if prominent {
                GeometryReader { geometry in
                    Capsule().fill(.white.opacity(0.12))
                        .overlay(alignment: .leading) {
                            Capsule().fill(battery.accent)
                                .frame(width: geometry.size.width * CGFloat(battery.percent) / 100)
                        }
                }
                .frame(height: 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: battery.percent)
        .help(battery.name + (battery.charging ? " • Charging" : "") + ((battery.minutes ?? 0) > 0 ? " • \(battery.minutes ?? 0) min " + (battery.charging ? "to full" : "remaining") : ""))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(battery.name), \(battery.percent) percent")
        .accessibilityValue(battery.charging ? "Charging" : "")
    }
}

// MARK: - Double-size headers

private struct CardExtraHeightKey: EnvironmentKey { static let defaultValue: CGFloat = 0 }
private struct CardsRestingKey: EnvironmentKey { static let defaultValue = false }
private struct CardMagnificationKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }

extension EnvironmentValues {
    /// How much taller a card's contents may be than usual, in the card's own points. A double-size card's header stays
    /// as large as its neighbors', so the enlarged contents get the rest of its height.
    var cardExtraHeight: CGFloat {
        get { self[CardExtraHeightKey.self] }
        set { self[CardExtraHeightKey.self] = newValue }
    }
    /// The cards are built but out of sight behind a module's note, so nothing in them should run.
    var cardsResting: Bool {
        get { self[CardsRestingKey.self] }
        set { self[CardsRestingKey.self] = newValue }
    }
    /// How far a card is magnified from its usual 224 points. A card can use it to show more when it is large.
    var cardMagnification: CGFloat {
        get { self[CardMagnificationKey.self] }
        set { self[CardMagnificationKey.self] = newValue }
    }
}

extension IslandDashboardModule {
    /// The extra height under a header drawn at `scale` of its usual size.
    static func extraHeight(headerScale scale: CGFloat) -> CGFloat { max(0, headerHeight * (1 - scale)) }
}

/// Artwork behind a header, exactly as tall as the header.
struct HeaderBand: View {
    let color: Color
    @Environment(\.cardExtraHeight) private var extra
    var body: some View { color.frame(height: IslandDashboardModule.headerHeight - extra) }
}
