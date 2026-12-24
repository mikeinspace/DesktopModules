import SwiftUI

enum IslandRestStyle: String, CaseIterable {
    case clock = "Digital Clock"
    case calendar = "Calendar"
    case weather = "Local Weather"
    case bitcoin = "BTC Ticker"
    case mempool = "mempool.space"
    case battery = "Battery"

    case daylight = "Daylight"
    case network = "Network Traffic"
    case moon = "Moon Phase"
    case spectrum = "Audio Spectrum"
    case scope = "Oscilloscope"
    case life = "Game of Life"
    case led = "Retro LED Ticker"

    var usesAudio: Bool { self == .spectrum || self == .scope }
    var visualization: Bool {
        switch self {
        case .clock, .calendar, .weather, .bitcoin, .mempool, .battery: false
        default: true
        }
    }
    /// Extra room at each end. A notch's shoulders and the plate's rim take more of it.
    func sideInset(small: Bool, notch: Bool, plate: Bool) -> CGFloat {
        let rimmed: Bool = notch && plate
        if self == .mempool || self == .led { return rimmed ? 4 : 0 }
        guard small && !visualization else { return 0 }
        return rimmed ? (self == .bitcoin ? 20 : 16) : 12
    }
    /// The plate's rim in a small notch, or the mark on an old forecast, leaves too little room for the usual gaps.
    func needsTightSpacing(small: Bool, notch: Bool, plate: Bool, stale: Bool) -> Bool {
        small && (notch && plate || self == .weather && stale)
    }
    static let key = "IslandAtRest"
    static var saved: Self {
        Self(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .calendar
    }
}

private struct BitcoinLogo: View {
    var body: some View {
        Circle()
            .fill(Color(.sRGB, red: 247 / 255, green: 147 / 255, blue: 26 / 255))
            .frame(width: 20, height: 20)
            .overlay {
                Path { path in
                    for x: CGFloat in [7.5, 10] {
                        for y: CGFloat in [3, 15] {
                            path.addRect(CGRect(x: x, y: y, width: 1.2, height: 2))
                        }
                    }
                    path.move(to: CGPoint(x: 5.5, y: 5))
                    path.addLine(to: CGPoint(x: 10.7, y: 5))
                    path.addCurve(to: CGPoint(x: 13.2, y: 9.7), control1: CGPoint(x: 15, y: 5), control2: CGPoint(x: 15.1, y: 8.6))
                    path.addCurve(to: CGPoint(x: 10.7, y: 15), control1: CGPoint(x: 16.4, y: 10.5), control2: CGPoint(x: 15.5, y: 15))
                    for point in [CGPoint(x: 5.5, y: 15), CGPoint(x: 5.5, y: 13.4), CGPoint(x: 7, y: 13.4),
                                  CGPoint(x: 7, y: 6.6), CGPoint(x: 5.5, y: 6.6)] { path.addLine(to: point) }
                    path.closeSubpath()
                    for (y, width) in [(6.6, 12.6), (10.6, 13.4)] {
                        path.move(to: CGPoint(x: 9.3, y: y))
                        path.addCurve(to: CGPoint(x: 9.3, y: y + 2.7), control1: CGPoint(x: width, y: y), control2: CGPoint(x: width, y: y + 2.7))
                        path.closeSubpath()
                    }
                }
                .fill(.white, style: FillStyle(eoFill: true))
                .rotationEffect(.degrees(14))
            }
            .accessibilityHidden(true)
    }
}

struct IslandRestContent: View {
    let style: IslandRestStyle
    let date: Date
    let weather: IslandWeather.Forecast.Current?
    let city: String?
    let weatherStale: Bool
    let quote: IslandBitcoin.Quote?
    let quoteStale: Bool
    let batteries: [IslandBattery]
    var accent: Color = IslandColors.accent
    /// Set where a dark `IslandRestPlate` lies behind this content.
    var plate = false
    var tight = false

    var place: IslandWeather.Place?
    var sample = false
    @ObservedObject var mempool = MempoolFeed.shared
    @Environment(\.themeCraft) private var craft

    private var mempoolRate: String {
        if sample { return "5" }
        guard !mempool.failed, let snapshot = mempool.snapshot, date.timeIntervalSince(snapshot.updated) < 120,
              let next = snapshot.projections.first else { return "—" }
        return MempoolSnapshot.rate(next.medianFee)
    }

    private var newBlock: Int? {
        guard !sample, style == .mempool, date < mempool.alertUntil else { return nil }
        return mempool.snapshot?.block.height
    }
    private var tickerClock: String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = String(format: "%02d", parts.minute ?? 0)
        if DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") == true {
            return "\(hour % 12 == 0 ? 12 : hour % 12):\(minute) " + (hour < 12 ? "AM" : "PM")
        }
        return String(format: "%02d", hour) + ":" + minute
    }
    private var ticker: String {
        var fields = [tickerClock]
        if let weather, !weatherStale { fields.append("\(Int(weather.temperature.rounded()))°C") }
        if let quote, !stale { fields.append("BTC CAD " + String(Int(quote.price.rounded()))) }
        return fields.joined(separator: "   ")
    }
    private var time: String { date.formatted(date: .omitted, time: .shortened) }
    private var shortDate: String { date.formatted(.dateTime.weekday(.abbreviated).day()).uppercased() }
    private var stale: Bool { quoteStale || date.timeIntervalSince(quote?.timestamp ?? .distantPast) > 1800 }
    private var price: String { quote.map { IslandBitcoinCard.price($0.price) } ?? "—" }
    @ViewBuilder private var clock: some View {
        if craft == .departures { FlapClock(date: date) } else { plainClock }
    }
    private var plainClock: some View {
        Text(time).cardFont(size: 16, weight: .semibold, design: .rounded).monospacedDigit()
    }
    private var divider: some View { Rectangle().fill(.primary.opacity(0.24)).frame(width: 1, height: 14) }

    var summary: String {
        switch style {
        case .moon: return MoonReading(date).summary
        case .daylight: return time + ", " + (place?.name ?? "Choose a city on the Weather card")
        case .led: return ticker
        case .life, .network, .scope, .spectrum: return time + ", " + style.rawValue
        case .clock: return time
        case .calendar: return date.formatted(date: .complete, time: .shortened)
        case .weather:
            guard let weather else { return time + (city == nil ? ", choose a city on the Weather card" : ", weather unavailable") }
            let condition = weather.isDay == 0 && weather.code <= 1 ? "Clear night" : IslandWeatherView.condition(weather.code).name
            return [time, city ?? "", weatherStale ? "Last forecast" : "", condition,
                    IslandWeatherView.degrees(weather.temperature) + " Celsius"].filter { !$0.isEmpty }.joined(separator: ", ")
        case .mempool:
            if let newBlock { return "New Bitcoin block " + String(newBlock) }
            return mempoolRate == "—" ? "Next block fee unavailable" : "Next block median fee " + mempoolRate + " satoshis per virtual byte"
        case .bitcoin:
            guard let quote else { return time + ", BTC price unavailable" }
            return "Bitcoin, Canadian dollars, " + price + (stale ? ", last available price" : ", may be delayed")
                + (quote.timestamp.map { ", " + $0.formatted(date: .abbreviated, time: .shortened) } ?? "")
        case .battery:
            if batteries.isEmpty { return time + ", no battery data" }
            return batteries.prefix(4).map { $0.name + " " + String($0.percent) + "%" + ($0.charging ? " charging" : "") }.joined(separator: ", ")
        }
    }

    @ViewBuilder var body: some View {
        if plate {
            content.environment(\.colorScheme, .dark)
        } else {
            content
        }
    }

    private var content: some View {
        Group {
            switch style {
            case .mempool:
                MempoolStrip(rate: mempoolRate, newBlock: newBlock)
                    .task { if !sample { await mempool.watch() } }
            case .led:
                MatrixTicker(message: ticker, clock: tickerClock)
            case .network:
                TrafficStrip(sample: sample, clock: time)
            case .moon:
                MoonStrip(moon: MoonReading(date))
            case .daylight, .life, .spectrum, .scope:
                HStack(spacing: 8) {
                    Text(time).cardFont(size: 14, weight: .semibold).monospacedDigit().layoutPriority(1)
                    switch style {
                    case .daylight:
                        if let place {
                            DaylightStrip(sun: SolarArc(date: date, latitude: place.latitude, longitude: place.longitude))
                        } else { Text("Set city").cardFont(size: 11).quietText() }
                    case .life: LifeStrip()
                    default: SoundStrip(style: style, sample: sample, playing: true, atRest: true)
                    }
                }.frame(height: style == .daylight ? 40 : 28)
            case .clock:
                clock
            case .calendar:
                HStack(spacing: 11) {
                    Text(shortDate).cardFont(size: 11, weight: .bold).tracking(0.4).foregroundStyle(accent)
                    divider
                    clock
                }
            case .weather:
                HStack(spacing: tight ? 6 : 10) {
                    clock
                    divider
                    if let weather {
                        let night = weather.isDay == 0
                        let symbol = night && weather.code <= 1 ? "moon.stars" :
                            night && weather.code == 2 ? "cloud.moon" : IslandWeatherView.condition(weather.code).icon
                        HStack(spacing: tight ? 3 : 5) {
                            WeatherSymbol(name: symbol, pixel: 1.5).cardFont(size: 17)
                            Text(IslandWeatherView.degrees(weather.temperature)).cardFont(size: 15, weight: .semibold)
                            if weatherStale { staleIcon }
                        }
                        .layoutPriority(tight ? 1 : 0)
                    } else {
                        Text(city == nil ? "Set city" : "—°").cardFont(size: 11).quietText()
                    }
                }
            case .bitcoin:
                HStack(spacing: 7) {
                    BitcoinLogo()
                    if let quote {
                        Text(price).cardFont(size: 14, weight: .semibold, design: .rounded).monospacedDigit().layoutPriority(1)
                        if stale { staleIcon }
                        if quote.series.count > 1 {
                            IslandBitcoinCard.sparkline(quote.series, color: stale ? .gray : IslandBitcoinCard.changeColor(quote.change, craft))
                                .frame(minWidth: stale ? 20 : 34, maxWidth: stale ? 38 : 50).frame(height: 18)
                        }
                    } else {
                        Text("BTC/CAD —").cardFont(size: 11)
                    }
                }
            case .battery:
                if batteries.isEmpty {
                    clock
                } else {
                    HStack(spacing: batteries.count > 2 ? 12 : (tight ? 7 : 9)) {
                        ForEach(batteries.prefix(4)) { device in
                            let color = craft == .pocket ? ThemeCraft.signal(craft, good: device.percent > 20 || device.charging) : device.accent
                            ZStack {
                                Circle().strokeBorder(.primary.opacity(0.20), lineWidth: 2)
                                Circle().inset(by: 1).trim(from: 0, to: CGFloat(device.percent) / 100)
                                    .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
                                Image(systemName: device.icon).font(.system(size: 12, weight: .medium))
                            }.frame(width: 27, height: 27)
                            .overlay(alignment: .bottomTrailing) {
                                if device.charging {
                                    Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundStyle(color)
                                        .padding(1).background(.black, in: Circle())
                                }
                            }
                            if batteries.count <= 2 {
                                Text("\(device.percent)%").monospacedDigit().cardFont(size: 13, weight: .semibold)
                                    .foregroundStyle(color)
                            }
                        }
                        if batteries.count == 1 { divider; clock }
                    }
                }
            }
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .foregroundStyle(.primary)
        .frame(maxWidth: style.visualization ? 208 : 172)
        .padding(.horizontal, style == .mempool ? 18 : (style == .led ? 14 : (style.visualization ? 24 : 0))).frame(height: 40)
        .accessibilityElement(children: .ignore).accessibilityLabel(summary)
    }

    private var staleIcon: some View {
        Image(systemName: "clock.arrow.circlepath").foregroundStyle(plate ? .white : accent).font(.system(size: 10))
    }

    static func example(_ style: IslandRestStyle) -> Self {
        let date = Date()
        return Self(style: style, date: date, weather: .init(isDay: 1, time: "", temperature: 2, code: 2),
                    city: "Toronto", weatherStale: false,
                    quote: .init(price: 125000, change: 2, series: [3,5,4,6,5,7,6,8,10,9,12], timestamp: date),
                    quoteStale: false, batteries: [
                        IslandBattery(id: "mouse", name: "Mouse", icon: "computermouse", percent: 72, charging: true),
                        IslandBattery(id: "keyboard", name: "Keyboard", icon: "keyboard", percent: 48, charging: false)
                    ], place: .init(id: 0, name: "Toronto", admin1: nil, country: nil, latitude: 43.65, longitude: -79.38), sample: true)
    }
}

/// Gold is as bright as the status colors, so readouts that use them sit on a dark plate with a gold rim.
struct IslandRestPlate: View {
    static let rim: CGFloat = 3
    let outline: IslandOutline

    var body: some View {
        CardArtwork.color(0x1d130a)
            .mask {
                // Half of the stroke falls inside the shape.
                outline.fill(.white)
                    .overlay { outline.stroke(.black, lineWidth: Self.rim * 2).blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
    }
}

struct IslandThemePreview: View {
    @Environment(\.colorScheme) private var scheme
    @AppStorage(IslandWidth.Mode.collapsed.rawValue) private var width = IslandWidth.saved(.collapsed)
    let theme: IslandTheme
    let notch: Bool
    let style: IslandRestStyle
    @AppStorage("IslandAccent") private var accent = "Orange"

    var body: some View {
        var example = IslandRestContent.example(style)
        example.accent = theme.accent ?? IslandOptions.color(accent)
        example.plate = theme.usesRestPlate(for: style)
        example.tight = style.needsTightSpacing(small: width == .small, notch: notch, plate: example.plate, stale: false)
        return example
            .padding(.horizontal, style.sideInset(small: width == .small, notch: notch, plate: example.plate))
            .frame(width: width.compact, height: 40)
            .background {
                IslandSurface(theme: theme, notch: notch)
                if theme.usesRestPlate(for: style) { IslandRestPlate(outline: IslandOutline(notch: notch, expanded: false)) }
            }
            .clipShape(IslandOutline(notch: notch, expanded: false))
            .foregroundStyle(theme.craft?.ink ?? .primary)
            .environment(\.themeCraft, theme.craft)
            .environment(\.colorScheme, theme.scheme(system: scheme))
            .padding(.vertical, notch ? 0 : 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .top)
            .background(LinearGradient(colors: [.gray.opacity(0.5), .blue.opacity(0.45)], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel("Sample preview for " + style.rawValue)
    }
}

struct IslandRestPicker: View {
    @AppStorage(IslandTheme.key) private var theme = IslandTheme.standard
    @AppStorage(IslandRestStyle.key) private var style = IslandRestStyle.calendar
    let notch: Bool
    var body: some View {
        Section {
            Picker("At Rest", selection: $style) {
                ForEach(IslandRestStyle.allCases, id: \.self) { option in Text(option.rawValue).tag(option) }
            }
            IslandThemePreview(theme: theme, notch: notch, style: style)
        } footer: {
            if style.usesAudio {
                Text("Sample preview. The live display uses macOS system audio capture. Audio is processed on this Mac and never saved. Manage recording access under Live activity.")
            } else if style == .mempool {
                Text("Shows the median fee rate for the next projected Bitcoin block. A new block’s height appears for four seconds when detected.")
            } else if style == .daylight {
                Text("Sample preview. Choose a city on the Weather card for local sunrise and sunset.")
            } else if style == .led {
                Text("Sample preview. Scrolls time, available local temperature and BTC price in CAD.")
            } else {
                Text("Sample preview. Playback, Focus and file drops take priority.")
            }
        }
    }
}
