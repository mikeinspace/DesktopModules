import SwiftUI

@MainActor
final class IslandWeather: ObservableObject {
    struct Place: Codable, Identifiable {
        let id: Int
        let name: String
        let admin1: String?
        let country: String?
        let latitude: Double
        let longitude: Double

        var label: String { [name, admin1, country].compactMap { $0 }.joined(separator: ", ") }
    }

    struct Forecast: Codable {
        struct Current: Codable {
            let isDay: Int?
            let time: String
            let temperature: Double
            let code: Int

            enum CodingKeys: String, CodingKey {
                case isDay = "is_day", time, temperature = "temperature_2m", code = "weather_code"
            }
        }

        struct Daily: Codable {
            struct Day: Identifiable {
                let id: String
                let high: Double?
                let low: Double?
                let code: Int?
            }

            let time: [String]
            let maximum: [Double?]
            let minimum: [Double?]
            let code: [Int?]

            enum CodingKeys: String, CodingKey {
                case time, maximum = "temperature_2m_max", minimum = "temperature_2m_min", code = "weather_code"
            }

            var days: [Day] {
                time.prefix(7).enumerated().map { index, date in
                    Day(id: date, high: maximum.indices.contains(index) ? maximum[index] : nil,
                        low: minimum.indices.contains(index) ? minimum[index] : nil,
                        code: code.indices.contains(index) ? code[index] : nil)
                }
            }
        }

        let current: Current
        let daily: Daily
        /// Missing from forecasts saved by earlier versions.
        var timezone: String?
    }

    private struct Matches: Decodable { let results: [Place]? }
    private static let placeKey = "IslandWeatherPlace"
    @Published private(set) var place = UserDefaults.standard.data(forKey: placeKey)
        .flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    private struct Snapshot: Codable {
        let location: Int
        let date: Date
        let forecast: Forecast
    }
    private static let cacheKey = "IslandWeatherLast"
    init() {
        if let data = UserDefaults.standard.data(forKey: Self.cacheKey),
           let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
           snapshot.location == place?.id, Date().timeIntervalSince(snapshot.date) < 86400 {
            forecast = snapshot.forecast
            unavailable = true
        }
    }

    /// The chosen city and its time zone, once a forecast has reported one.
    static func savedCity(_ defaults: UserDefaults) -> (place: Place, zone: String)? {
        guard let data = defaults.data(forKey: placeKey), let place = try? JSONDecoder().decode(Place.self, from: data),
              let last = defaults.data(forKey: cacheKey), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: last),
              snapshot.location == place.id, let zone = snapshot.forecast.timezone else { return nil }
        return (place, zone)
    }

    @Published private(set) var forecast: Forecast?
    @Published private(set) var unavailable = false
    private var task: Task<Void, Never>?
    private var nextRefresh = Date.distantPast

    func select(_ place: Place?) {
        task?.cancel()
        task = nil
        self.place = place
        UserDefaults.standard.set(place.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.placeKey)
        UserDefaults.standard.removeObject(forKey: Self.cacheKey)
        forecast = nil
        unavailable = false
        nextRefresh = .distantPast
        refresh()
    }

    func refresh() {
        guard let place, task == nil, Date() >= nextRefresh else { return }
        task = Task {
            defer { if !Task.isCancelled { task = nil } }
            do {
                let value: Forecast = try await Self.fetch("api.open-meteo.com", path: "/v1/forecast", [
                    "latitude": String(place.latitude),
                    "longitude": String(place.longitude),
                    "current": "temperature_2m,weather_code,is_day",
                    "daily": "temperature_2m_max,temperature_2m_min,weather_code",
                    "forecast_days": "7",
                    "timezone": "auto"
                ])
                guard !Task.isCancelled else { return }
                forecast = value
                let snapshot = Snapshot(location: place.id, date: Date(), forecast: value)
                UserDefaults.standard.set(try? JSONEncoder().encode(snapshot), forKey: Self.cacheKey)
                unavailable = false
                nextRefresh = Date().addingTimeInterval(900)
            } catch {
                guard !Task.isCancelled else { return }
                unavailable = true
                nextRefresh = Date().addingTimeInterval(120)
            }
        }
    }

    func search(_ city: String) async throws -> [Place] {
        let matches: Matches = try await Self.fetch("geocoding-api.open-meteo.com", path: "/v1/search", [
            "name": city.trimmingCharacters(in: .whitespacesAndNewlines),
            "count": "5",
            "language": Locale.current.language.languageCode?.identifier ?? "en"
        ])
        return matches.results ?? []
    }

    private nonisolated static func fetch<Value: Decodable>(_ host: String, path: String,
                                                           _ fields: [String: String]) async throws -> Value {
        var address = URLComponents()
        address.scheme = "https"
        address.host = host
        address.path = path
        address.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = address.url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Value.self, from: data)
    }
}

/// Filled weather symbols. The system's multicolor clouds are white, so light
/// cards draw the cloud in gray and keep the sun and rain in color.
struct WeatherSymbol: View {
    let name: String
    @Environment(\.colorScheme) private var scheme

    static func palette(_ name: String) -> (first: UInt32, second: UInt32, third: UInt32) {
        let cloud: UInt32 = 0x8794a6, sun: UInt32 = 0xe59a00, rain: UInt32 = 0x2f7fd0
        return switch name {
        case "sun.max": (sun, sun, sun)
        case "moon.stars": (0x5a6296, sun, sun)
        case "cloud.sun": (cloud, sun, sun)
        case "cloud.moon": (cloud, 0x5a6296, sun)
        case "cloud.bolt.rain": (cloud, sun, rain)
        case "cloud.fog": (cloud, cloud, cloud)
        default: (cloud, rain, rain)
        }
    }

    var body: some View {
        if scheme == .light {
            let colors = Self.palette(name)
            Image(systemName: name + ".fill").symbolRenderingMode(.palette)
                .foregroundStyle(CardArtwork.color(colors.first), CardArtwork.color(colors.second), CardArtwork.color(colors.third))
        } else {
            Image(systemName: name + ".fill").symbolRenderingMode(.multicolor)
        }
    }
}

struct IslandWeatherView: View {
    @ObservedObject var weather: IslandWeather
    var native = false
    let activateEditor: () -> Void
    @Environment(\.themeCraft) private var craft
    @Environment(\.cardExtraHeight) private var extra
    @FocusState private var cityFieldFocused: Bool
    @State private var editing = false
    @State private var query = ""
    @State private var matches: [IslandWeather.Place] = []
    @State private var searchStatus: String?
    @State private var searching = false

    private static let cloud = Bundle.main.url(forResource: "IslandWeatherCloud", withExtension: "png")
        .flatMap { NSImage(contentsOf: $0) }

    static func showsCloud(for code: Int?) -> Bool { code == 2 || code == 3 }

    static func cardColor(for code: Int?) -> Color {
        switch code {
        case 0, 1: Color(red: 0.16, green: 0.38, blue: 0.69)
        case 2, 3: Color(red: 0.19, green: 0.35, blue: 0.55)
        case 45, 48: Color(red: 0.32, green: 0.38, blue: 0.47)
        default: Color(red: 0.15, green: 0.22, blue: 0.32)
        }
    }

    /// The sky behind a card that isn't drawn on a panel-style surface.
    static func sky(_ current: IslandWeather.Forecast.Current?) -> Color {
        current?.isDay == 0 ? Color(red: 0.08, green: 0.12, blue: 0.26) : cardColor(for: current?.code)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !native || editing || weather.forecast == nil {
                ViewThatFits(in: .horizontal) {
                    titleRow(short: false)
                    titleRow(short: true)
                }
            }
            if editing {
                HStack(spacing: 5) {
                    TextField("City", text: $query)
                        .focused($cityFieldFocused)
                        .onAppear { cityFieldFocused = true }
                        .onSubmit(search)
                    Button("Search", action: search)
                        .disabled(searching || query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(matches) { place in
                            Button {
                                weather.select(place)
                                editing = false
                            } label: {
                                Text(place.label).font(.system(size: 11)).lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.card)
                        }
                        if let searchStatus { Text(searchStatus).font(.system(size: 11)).quietText() }
                        if weather.place != nil {
                            Button("Clear city") {
                                weather.select(nil)
                                editing = false
                            }
                            .buttonStyle(.card).font(.system(size: 11)).quietText()
                        }
                    }
                }
            } else if let forecast = weather.forecast {
                conditions(forecast)
            } else {
                Spacer(minLength: 0)
                if weather.place == nil {
                    Text("Choose a city for local weather.")
                        .font(.system(size: 11)).quietText()
                } else if weather.unavailable {
                    Text("Weather unavailable").font(.system(size: 11)).quietText()
                } else {
                    ProgressView().controlSize(.small).accessibilityLabel("Loading weather")
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 11)
        .padding(.top, 3 + extra / 4)
        .padding(.bottom, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topTrailing) {
            if !native, !editing, Self.showsCloud(for: weather.forecast?.current.code), let cloud = Self.cloud {
                Image(nsImage: cloud)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 153)
                    .mask(alignment: .trailing) {
                        LinearGradient(colors: [.clear, .white, .white], startPoint: .leading, endPoint: .trailing)
                    }
                    .offset(x: 12, y: -13)
                    .opacity(0.85)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .clipped()
    }

    /// In a narrow module the button keeps only its symbol, so the city and the forecast's source still fit.
    private func titleRow(short: Bool) -> some View {
        HStack {
            if let city = weather.place?.name {
                Text(city).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            }
            Spacer(minLength: 2)
            if weather.forecast != nil && !editing {
                Link(destination: URL(string: "https://open-meteo.com/")!) {
                    Text(weather.unavailable ? "Last forecast" : "Open-Meteo")
                        .help(weather.forecast?.current.time.replacingOccurrences(of: "T", with: " ") ?? "")
                }
                .buttonStyle(.card)
                .font(.system(size: 11))
                .quietText()
                .fixedSize()
            }
            Button {
                if editing { editing = false } else { openCityEditor() }
            } label: {
                if short && !editing { Image(systemName: "pencil") } else { Text(editing ? "Done" : "Change City") }
            }
            .buttonStyle(.card)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(.black.opacity(0.17), in: Capsule())
            .fixedSize()
            .help(editing ? "Done" : "Change City")
            .accessibilityLabel(editing ? "Done" : "Change City")
        }
    }

    private func openCityEditor() {
        activateEditor()
        query = weather.place?.name ?? ""
        matches = []
        searchStatus = nil
        editing = true
    }

    private func conditions(_ forecast: IslandWeather.Forecast) -> some View {
        let days = forecast.daily.days
        return VStack(alignment: .leading, spacing: 4 + extra / 2) {
            ViewThatFits(in: .horizontal) {
                today(forecast, symbol: 1)
                today(forecast, symbol: 0.7)
                today(forecast, symbol: 0.7, short: true)
                today(forecast, symbol: 0.5, short: true, temperatureSize: 22)
                today(forecast, symbol: nil, short: true)
            }
            // Two-letter days keep the text at full size where whole names don't fit.
            ViewThatFits(in: .horizontal) {
                dayRow(days, short: false, shrinks: false)
                dayRow(days, short: true, shrinks: false)
                dayRow(days, short: true, shrinks: true)
            }
        }
    }

    private func dayRow(_ days: [IslandWeather.Forecast.Daily.Day], short: Bool, shrinks: Bool) -> some View {
        ColumnRow(sizing: .natural, spacing: 2) {
            ForEach(days) { day in
                let title = weekday(day.id)
                let outlook = day.code.map(Self.condition)
                let high = day.high.map(Self.degrees)
                let low = day.low.map(Self.degrees)
                VStack(spacing: 2 + extra / 8) {
                    Text(short ? String(title.prefix(2)) : title).lineLimit(1).minimumScaleFactor(shrinks ? 0.7 : 1).fixedSize(horizontal: !shrinks, vertical: false)
                    Group {
                        if native, let outlook { WeatherSymbol(name: outlook.icon) }
                        else { Image(systemName: outlook?.icon ?? "minus") }
                    }
                    // Symbols differ in height; a fixed row keeps the days level.
                    .frame(height: 13)
                    Text(high ?? "—").lineLimit(1).minimumScaleFactor(shrinks ? 0.7 : 1).fixedSize(horizontal: !shrinks, vertical: false)
                }
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(title), \(outlook?.name ?? "Conditions unavailable"), high \(high ?? "unavailable"), low \(low ?? "unavailable")")
                .help("\(title)  H: \(high ?? "—")  L: \(low ?? "—")")
            }
        }
    }

    /// `symbol` scales the condition symbol. Without one, the days below still show it.
    private func today(_ forecast: IslandWeather.Forecast, symbol: CGFloat?, short: Bool = false, temperatureSize: CGFloat = 28) -> some View {
        let current = Self.condition(forecast.current.code)
        let days = forecast.daily.days
        return HStack(alignment: .center, spacing: short ? 4 : 6) {
            if let symbol, native {
                WeatherSymbol(name: forecast.current.isDay == 0 && forecast.current.code <= 1 ? "moon.stars" : current.icon)
                    .font(.system(size: 30 * symbol)).accessibilityLabel(current.name).help(current.name)
            }
            temperature(forecast.current.temperature, size: temperatureSize)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Self.degrees(forecast.current.temperature)) Celsius")
            Spacer(minLength: 0)
            if native {
                VStack(alignment: .trailing, spacing: 2) {
                    Button(action: openCityEditor) {
                        HStack(spacing: 3) {
                            Text(weather.place?.name ?? "Change City").lineLimit(1)
                            Image(systemName: "chevron.down").font(.system(size: 8))
                        }
                    }.buttonStyle(.card).font(.system(size: 13, weight: .semibold)).help("Change City")
                    if let today = days.first, let high = today.high, let low = today.low {
                        range(high: high, low: low, short: short).font(.system(size: 11)).quietText()
                    }
                    Link(weather.unavailable ? "Last forecast" : "Open-Meteo", destination: URL(string: "https://open-meteo.com/")!)
                        .font(.system(size: 11)).quietText()
                }
            } else {
                if let symbol {
                    Image(systemName: forecast.current.isDay == 0 && forecast.current.code <= 1 ? "moon.stars.fill" : current.icon).font(.system(size: 19 * symbol, weight: .medium))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(current.name).font(.system(size: 11, weight: .medium)).lineLimit(1)
                    if let today = days.first, let high = today.high, let low = today.low {
                        range(high: high, low: low, short: short).font(.system(size: 11))
                    }
                }
                // This text crosses the cloud photo.
                .shadow(color: .black.opacity(0.55), radius: 2)
            }
        }
    }

    private func range(high: Double, low: Double, short: Bool) -> some View {
        let top = Self.degrees(high), bottom = Self.degrees(low)
        return Text(short ? "\(top) / \(bottom)" : "H: \(top)  L: \(bottom)").accessibilityLabel("High \(top), low \(bottom)")
    }

    @ViewBuilder private func temperature(_ value: Double, size: CGFloat) -> some View {
        if craft == .departures {
            let digits = String(Self.degrees(value).dropLast())
            HStack(alignment: .top, spacing: 1) {
                FlapText(text: digits.count < 2 ? " " + digits : digits, size: .medium, color: CardArtwork.color(ThemeCraft.signal))
                Text("°").font(.system(size: 18, weight: .bold)).foregroundStyle(CardArtwork.color(ThemeCraft.signal))
            }.fixedSize()
        } else {
            Text(Self.degrees(value)).font(.system(size: size, weight: .semibold, design: .rounded))
        }
    }

    private static let dayParser: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()

    private func weekday(_ day: String) -> String {
        guard let date = Self.dayParser.date(from: day) else { return day }
        return date.formatted(Date.FormatStyle(timeZone: .gmt).weekday(.abbreviated))
    }

    static func degrees(_ temperature: Double) -> String {
        let value = temperature.rounded() == 0 ? 0 : temperature
        return value.formatted(.number.precision(.fractionLength(0))) + "°"
    }

    static func condition(_ code: Int) -> (name: String, icon: String) {
        switch code {
        case 0: ("Clear", "sun.max")
        case 1: ("Mostly sunny", "sun.max")
        case 2: ("Partly cloudy", "cloud.sun")
        case 3: ("Cloudy", "cloud")
        case 45, 48: ("Fog", "cloud.fog")
        case 51...67, 80...82: ("Rain", "cloud.rain")
        case 71...77, 85, 86: ("Snow", "cloud.snow")
        case 95...99: ("Thunder", "cloud.bolt.rain")
        default: ("Unknown", "cloud")
        }
    }

    private func search() {
        guard !searching, query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 else { return }
        searching = true
        matches = []
        searchStatus = "Searching…"
        Task {
            defer { searching = false }
            do {
                matches = try await weather.search(query)
                searchStatus = matches.isEmpty ? "No matching cities" : nil
            } catch {
                searchStatus = "Search unavailable"
            }
        }
    }
}
