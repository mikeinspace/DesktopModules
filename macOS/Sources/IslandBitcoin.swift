import SwiftUI

@MainActor
final class IslandBitcoin: ObservableObject {
    struct Quote: Codable {
        let price: Double
        let change: Double?
        let series: [Double]
        let timestamp: Date?
        var times: [Date?] = []
    }

    struct Chart: Decodable {
        struct Payload: Decodable { let result: [Result]? }
        struct Result: Decodable {
            struct Meta: Decodable {
                let currency: String
                let regularMarketPrice: Double
                let chartPreviousClose: Double?
                let regularMarketTime: TimeInterval?
            }
            struct Indicators: Decodable {
                struct Prices: Decodable { let close: [Double?]? }
                let quote: [Prices]
            }
            let timestamp: [TimeInterval]?
            let meta: Meta
            let indicators: Indicators
        }
        let chart: Payload
    }

    enum Span: String, CaseIterable {
        case day = "1D", week = "1W", month = "1M", year = "1Y"
        var query: (String,String) {
            switch self {
            case .day: ("1d","5m")
            case .week: ("7d","60m")
            case .month: ("1mo","1h")
            case .year: ("1y","1d")
            }
        }
    }

    @Published private(set) var span = Span.day
    private var cache: [Span: Quote] = [:]
    @Published private(set) var tickerQuote: Quote?
    @Published private(set) var tickerStale = true
    private var tickerTask: Task<Void, Never>?
    private var nextTickerRefresh = Date.distantPast

    // Keep the ticker on the daily series without changing the selected Home chart.
    func refreshTicker() {
        if span == .day { refresh(); return }
        guard tickerTask == nil, Date() >= nextTickerRefresh else { return }
        tickerTask = Task { [weak self] in
            let latest = try? await Self.fetch(.day)
            guard let self else { return }
            tickerTask = nil
            storeDaily(latest)
            if span == .day {
                quote = tickerQuote
                unavailable = tickerStale
                nextRefresh = nextTickerRefresh
            }
        }
    }

    private func storeDaily(_ latest: Quote?) {
        tickerStale = latest == nil
        nextTickerRefresh = Date().addingTimeInterval(tickerStale ? 90 : 300)
        if let latest {
            tickerQuote = latest
            cache[.day] = latest
            UserDefaults.standard.set(try? JSONEncoder().encode(latest), forKey: Self.cacheKey + Span.day.rawValue)
        }
    }
    private static let cacheKey = "IslandBitcoinLast-"
    init() {
        for range in Span.allCases {
            if let data = UserDefaults.standard.data(forKey: Self.cacheKey + range.rawValue),
               let last = try? JSONDecoder().decode(Quote.self, from: data),
               let timestamp = last.timestamp, Date().timeIntervalSince(timestamp) < 86400 {
                cache[range] = last
            }
        }
        if let last = cache[.day] { quote = last; tickerQuote = last; unavailable = true }
    }
    func select(_ choice: Span) {
        guard span != choice else { return }
        task?.cancel()
        task = nil
        span = choice
        quote = cache[choice]
        unavailable = quote != nil
        nextRefresh = .distantPast
        refresh()
    }

    @Published private(set) var quote: Quote?
    @Published private(set) var unavailable = false
    private var task: Task<Void, Never>?
    private var nextRefresh = Date.distantPast

    func refresh() {
        guard task == nil, span != .day || tickerTask == nil, Date() >= nextRefresh else { return }
        let range = span
        task = Task { [weak self] in
            let latest = try? await Self.fetch(range)
            guard let self, !Task.isCancelled else { return }
            task = nil
            unavailable = latest == nil
            if range == .day { storeDaily(latest) }
            if let latest {
                quote = latest
                if range != .day {
                    cache[range] = latest
                    UserDefaults.standard.set(try? JSONEncoder().encode(latest), forKey: Self.cacheKey + range.rawValue)
                }
            }
            nextRefresh = Date().addingTimeInterval(unavailable ? 90 : 300)
        }
    }

    nonisolated static func decode(_ data: Data, requireCAD:Bool=true) throws -> Quote {
        guard let item = try JSONDecoder().decode(Chart.self, from: data).chart.result?.first,
              (!requireCAD || item.meta.currency.uppercased() == "CAD"), item.meta.regularMarketPrice.isFinite
        else { throw URLError(.cannotParseResponse) }
        let meta = item.meta
        let change = meta.chartPreviousClose.flatMap { close in
            close > 0 ? (meta.regularMarketPrice / close - 1) * 100 : nil
        }
        let values = item.indicators.quote.first?.close ?? []
        let indices = values.indices.filter { values[$0]?.isFinite == true }
        let series = indices.compactMap { values[$0] }
        let timestamps = item.timestamp ?? []
        let dates: [Date?] = indices.map { timestamps.indices.contains($0) ? Date(timeIntervalSince1970: timestamps[$0]) : nil }
        return Quote(price: meta.regularMarketPrice,
                     change: change.flatMap { $0.isFinite ? $0 : nil },
                     series: series, timestamp: meta.regularMarketTime.map(Date.init(timeIntervalSince1970:)), times: dates)
    }

    private nonisolated static func fetch(_ span: Span) async throws -> Quote {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "query1.finance.yahoo.com"
        components.path = "/v8/finance/chart/BTC-CAD"
        components.queryItems = [URLQueryItem(name: "range", value: span.query.0), URLQueryItem(name: "interval", value: span.query.1)]
        guard let url = components.url else { throw URLError(.badURL) }
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try decode(data)
    }
}

struct IslandBitcoinCard: View {
    @Environment(\.macAccent) private var macAccent
    @ObservedObject var bitcoin: IslandBitcoin
    @State private var point: Int?

    private var stale: Bool {
        guard let quote = bitcoin.quote else { return false }
        return bitcoin.unavailable || (quote.timestamp.map { Date().timeIntervalSince($0) > 1800 } ?? true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text("BTC/CAD").foregroundStyle(.secondary)
                Spacer()
                ForEach(IslandBitcoin.Span.allCases, id: \.self) { range in
                    Button(range.rawValue) { point = nil; bitcoin.select(range) }
                        .buttonStyle(.plain).frame(width: 24, height: 16)
                        .foregroundStyle(range == bitcoin.span ? (macAccent ?? IslandColors.accent) : .secondary)
                }
            }.font(.system(size: 10, weight: .semibold))
            if let quote = bitcoin.quote {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Self.price(point.flatMap { quote.series.indices.contains($0) ? quote.series[$0] : nil } ?? quote.price))
                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if let point, quote.times.indices.contains(point), let date = quote.times[point] {
                        Text(date, format: .dateTime.month().day().hour().minute()).font(.system(size: 9))
                    } else if let change = quote.change {
                        Text(change.formatted(.number.sign(strategy: .always()).precision(.fractionLength(2))) + "%")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Self.changeColor(change))
                            .fixedSize()
                    }
                }
                .help(quoteTime(quote))
                if quote.series.count > 1 {
                    GeometryReader { geo in
                        Self.sparkline(quote.series, color: Self.changeColor(quote.change))
                            .overlay(alignment: .leading) {
                                if let point, quote.series.indices.contains(point) {
                                    Rectangle().fill(.primary.opacity(0.6)).frame(width: 1)
                                        .offset(x: geo.size.width * CGFloat(point) / CGFloat(quote.series.count - 1))
                                }
                            }.contentShape(Rectangle())
                            .onContinuousHover { phase in
                                if case .active(let location) = phase {
                                    let fraction = min(1, max(0, location.x / max(1, geo.size.width)))
                                    point = Int((fraction * CGFloat(quote.series.count - 1)).rounded())
                                } else { point = nil }
                            }
                    }.frame(height: 30)
                }
            } else {
                Text(bitcoin.unavailable ? "Price unavailable" : "Loading price…")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            HStack(spacing: 3) {
                Text(stale ? "Last available price" : "Price may be delayed").foregroundStyle(stale ? (macAccent ?? IslandColors.accent) : Color.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Link("Yahoo Finance", destination: URL(string: "https://finance.yahoo.com/quote/BTC-CAD/")!)
                    .buttonStyle(.plain).fixedSize()
            }
            .font(.system(size: 8)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func quoteTime(_ quote: IslandBitcoin.Quote) -> String {
        guard let timestamp = quote.timestamp else { return "" }
        return "Quote as of \(timestamp.formatted(date: .abbreviated, time: .shortened))"
    }

    static func price(_ value: Double) -> String {
        let precision = value >= 1000 ? 0 : 2
        return "C$" + value.formatted(.number.precision(.fractionLength(precision)))
    }

    static func changeColor(_ change: Double?) -> Color {
        guard let change, change != 0 else { return .secondary }
        return change > 0 ? IslandColors.green : Color(red: 1, green: 0.35, blue: 0.35)
    }

    static func sparkline(_ values: [Double], color: Color) -> some View {
        Canvas { context, size in
            guard let minimum = values.min(), let maximum = values.max(), values.count > 1 else { return }
            let range = max(maximum - minimum, 0.001)
            let points = values.enumerated().map { index, value in
                let x = 1 + CGFloat(index) / CGFloat(values.count - 1) * max(0, size.width - 2)
                let y = maximum == minimum ? size.height / 2
                    : size.height - 2 - (value - minimum) / range * max(0, size.height - 4)
                return CGPoint(x: x, y: y)
            }
            guard let start = points.first, let end = points.last else { return }
            var line = Path()
            line.addLines(points)
            var area = line
            area.addLine(to: CGPoint(x: end.x, y: size.height))
            area.addLine(to: CGPoint(x: start.x, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(
                Gradient(colors: [color.opacity(0.32), color.opacity(0)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
