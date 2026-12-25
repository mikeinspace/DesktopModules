import Darwin
import SwiftUI

enum StudioFeed {
    static func read(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue("DesktopModules/0.18 macOS", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, data.count < 4_000_000 else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

/// The latest price of each stock. One that can't be refreshed keeps its last price, marked as old.
struct StockQuotes {
    private(set) var quotes: [String: IslandBitcoin.Quote] = [:]
    private(set) var currencies: [String: String] = [:]
    private(set) var outdated: Set<String> = []

    /// Takes a reply from Yahoo Finance, or nil if none came.
    mutating func receive(_ data: Data?, for symbol: String) {
        guard let data, let quote = try? IslandBitcoin.decode(data, requireCAD: false) else {
            if quotes[symbol] != nil { outdated.insert(symbol) }
            return
        }
        quotes[symbol] = quote
        currencies[symbol] = (try? JSONDecoder().decode(IslandBitcoin.Chart.self, from: data))?
            .chart.result?.first?.meta.currency
        outdated.remove(symbol)
    }
}

struct StockCard: View {
    let keepOpen: () -> Void
    @AppStorage("QuoteSymbols") var symbols = ""
    @State private var feed = StockQuotes()
    @State private var loading = false
    private var list: [String] { symbols.split(separator: ",").map(String.init) }
    static func clean(_ input: String) -> String {
        var seen = Set<String>()
        return input.uppercased().split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init).filter {
            $0.range(of: "^[A-Z0-9.^=-]{1,16}$", options: .regularExpression) != nil && seen.insert($0).inserted
        }.prefix(10).joined(separator: ",")
    }
    private func edit() {
        keepOpen()
        if let value = studioPrompt(
            "Yahoo Finance symbols (up to 10)", initial: symbols, placeholder: "AAPL, MSFT, SHOP.TO")
        {
            symbols = Self.clean(value)
        }
    }
    private var showsOldPrice: Bool { list.contains { feed.outdated.contains($0) } }
    private func hint(_ symbol: String) -> String {
        guard let quote = feed.quotes[symbol] else { return "Yahoo Finance" }
        let time: String? = quote.timestamp?.formatted()
        guard feed.outdated.contains(symbol) else { return time ?? "Yahoo Finance" }
        return time.map { "Couldn’t refresh. Last price from " + $0 } ?? "Couldn’t refresh. This is the last price."
    }
    private func quoteRow(_ symbol: String) -> some View {
        let old: Bool = feed.outdated.contains(symbol)
        return HStack(spacing: 5) {
            Text(symbol).fontWeight(.semibold)
                .frame(minWidth: 48, alignment: .leading).help(symbol)
            Spacer(minLength: 0)
            if let quote = feed.quotes[symbol] {
                IslandBitcoinCard.sparkline(
                    quote.series, color: (quote.change ?? 0) >= 0 ? IslandColors.green : IslandColors.red
                ).frame(minWidth: 28, idealWidth: 48, maxWidth: 68, maxHeight: 19)
                HStack(spacing: 3) {
                    Text(quote.price, format: .number.precision(.fractionLength(2))).monospacedDigit()
                    Text(feed.currencies[symbol] ?? "").font(.system(size: 11)).quietText()
                }.layoutPriority(1).opacity(old ? Readability.shared.opacity(0.65) : 1)
            } else if loading {
                Text("…")
            } else if let link = URL(string: "https://finance.yahoo.com/quote/" + symbol) {
                Link("Open quote ↗", destination: link).help("Chart unavailable")
            }
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .help(hint(symbol))
    }

    var body: some View {
        VStack(spacing: 3) {
            HStack {
                Button(action: edit) { Label(list.isEmpty ? "Choose stocks" : "Edit", systemImage: "plus.circle") }.fixedSize()
                Spacer()
                ViewThatFits(in: .horizontal) {
                    Text(showsOldPrice ? "Last available price" : "May be delayed").fixedSize()
                    Text(showsOldPrice ? "Last price" : "Delayed").fixedSize()
                }.font(.system(size: 11)).quietText()
                    .help(showsOldPrice ? "Some prices couldn’t be refreshed. They are fainter." : "Prices may be delayed")
            }
            GeometryReader { viewport in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(list, id: \.self) { symbol in
                            quoteRow(symbol)
                                .frame(height: viewport.size.height / 3)
                        }
                    }
                }
            }
        }.buttonStyle(.card)
            .task(id: symbols) {
                while !Task.isCancelled && !list.isEmpty {
                    loading = true
                    for symbol in list {
                        guard !Task.isCancelled,
                            let url = URL(
                                string:
                                    "https://query1.finance.yahoo.com/v8/finance/chart/\(symbol)?range=1d&interval=5m"
                            )
                        else { return }
                        let data = try? await StudioFeed.read(url)
                        guard !Task.isCancelled else { return }
                        feed.receive(data, for: symbol)
                    }
                    loading = false
                    try? await Task.sleep(for: .seconds(300))
                }
            }
    }
}

struct ConverterCard: View {
    @Environment(\.macAccent) private var macAccent
    let keepOpen: () -> Void
    static let groups = [
        ["km", "mi", "m", "ft", "in", "cm"], ["kg", "lb", "g", "oz"], ["°C", "°F", "K"],
        ["CAD", "USD", "EUR", "GBP", "JPY", "AUD", "CHF", "INR", "MXN", "CNY"],
    ]
    static let factors: [String: Double] = [
        "km": 1000, "mi": 1609.344, "m": 1, "ft": 0.3048, "in": 0.0254, "cm": 0.01, "kg": 1000, "lb": 453.59237,
        "g": 1, "oz": 28.349523125,
    ]
    static func convert(_ value: Double, _ from: String, _ to: String) -> Double? {
        if from == to { return value }
        if let a = factors[from], let b = factors[to] { return value * a / b }
        if groups[2].contains(from) {
            let c = from == "K" ? value - 273.15 : from == "°F" ? (value - 32) * 5 / 9 : value
            return to == "K" ? c + 273.15 : to == "°F" ? c * 9 / 5 + 32 : c
        }
        return nil
    }
    struct Rate: Decodable {
        let rate: Double
        let date: String
    }
    /// Seconds before asking again for a rate that didn't come, longer after each failure.
    static func retryDelay(after failures: Int) -> Double { min(300, 15 * pow(2, Double(max(1, failures) - 1))) }
    @State private var input = "1"
    @State private var group = 0
    @State private var source = "km"
    @State private var dest = "mi"
    @State private var rate: Rate?
    @State private var status = ""
    private var result: Double? {
        guard let n = Double(input.replacingOccurrences(of: ",", with: ".")) else { return nil }
        return Self.convert(n, source, dest) ?? rate.map { n * $0.rate }
    }
    func units(_ binding: Binding<String>) -> some View {
        Picker("Unit", selection: binding) { ForEach(Self.groups[group], id: \.self) { Text($0) } }.labelsHidden()
            .frame(width: 72)
    }
    var body: some View {
        VStack(spacing: 5) {
            Picker("Conversion", selection: $group) {
                ForEach(["Distance", "Weight", "Temperature", "Currency"].indices, id: \.self) { i in
                    Text(["Distance", "Weight", "Temperature", "Currency"][i]).tag(i)
                }
            }.labelsHidden().onChange(of: group) {
                source = Self.groups[group][0]
                dest = Self.groups[group][1]
            }
            HStack {
                TextField("Amount", text: $input)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 6).frame(height: 22)
                    .background(macAccent == nil ? .black.opacity(0.22) : .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.primary.opacity(macAccent == nil ? 0.35 : 0.20)))
                    .onTapGesture { keepOpen() }
                units($source)
            }
            HStack {
                Button {
                    (source, dest) = (dest, source)
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .frame(width: 21, height: 21)
                        .background(.primary.opacity(0.16), in: Circle())
                        .accessibilityLabel("Swap units")
                }.buttonStyle(.card)
                if let result {
                    Text(result, format: .number.precision(.fractionLength(0...5)))
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(macAccent ?? CardArtwork.color(0xffe390)).lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    Text("—")
                }
                Spacer()
                units($dest)
            }
            if group == 3 { Text(status).font(.system(size: 11)).quietText() }
        }.task(id: source + ":" + dest) {
            rate = nil
            status = ""
            guard group == 3, source != dest,
                let url = URL(string: "https://api.frankfurter.dev/v2/rate/\(source)/\(dest)")
            else { return }
            status = "Loading reference rate…"
            var failures = 0
            while !Task.isCancelled {
                do {
                    let value = try JSONDecoder().decode(Rate.self, from: await StudioFeed.read(url))
                    guard !Task.isCancelled else { return }
                    rate = value
                    status = "Frankfurter • " + value.date
                    return
                } catch {
                    guard !Task.isCancelled else { return }
                    failures += 1
                    status = "Reference rate unavailable"
                    try? await Task.sleep(for: .seconds(Self.retryDelay(after: failures)))
                }
            }
        }
    }
}

struct HostSample {
    let time = ProcessInfo.processInfo.systemUptime
    var active: Double = 0, total: Double = 0, memory: Double = 0
    let traffic = InterfaceTraffic.read()
    init() {
        var cpu = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: cpu) / 4)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        _ = withUnsafeMutablePointer(to: &cpu) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        let ticks = cpu.cpu_ticks
        active = Double(ticks.0) + Double(ticks.1) + Double(ticks.3)
        total = active + Double(ticks.2)
        var vm = vm_statistics64_data_t()
        count = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / 4)
        _ = withUnsafeMutablePointer(to: &vm) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        memory =
            (Double(vm.active_count) + Double(vm.wire_count) + Double(vm.compressor_page_count))
            * Double(vm_kernel_page_size) / Double(ProcessInfo.processInfo.physicalMemory)
    }
}

struct MetricsCard: View {
    @Environment(\.macAccent) private var macAccent
    @State private var last = HostSample()
    @State private var load = 0.0
    @State private var disk = 0.0
    @State private var inbound = "—"
    @State private var outbound = "—"
    func bar(_ name: String, _ value: Double) -> some View {
        HStack {
            Text(name).frame(width: 30, alignment: .leading)
            Canvas { context, size in
                let count = max(1, Int(size.width / 6))
                let step = size.width / CGFloat(count)
                for i in 0..<count {
                    let position = Double(i) / Double(count)
                    let lit = position < value
                    let color = CardArtwork.color(position >= 0.9 ? 0xff8669 : position >= 0.75 ? 0xffd779 : 0x68eab1)
                    let rect = CGRect(x: step * CGFloat(i), y: 0, width: step - 2, height: size.height)
                    context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(lit ? color : .primary.opacity(0.14)))
                }
            }.frame(height: 11)
            Text(value, format: .percent.precision(.fractionLength(0))).frame(width: 36, alignment: .trailing)
        }
        .font(.system(size: 12, weight: .medium, design: .monospaced))
        .accessibilityElement(children: .combine)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            bar("CPU", load)
            bar("RAM", last.memory)
            bar("Disk", disk)
            HStack {
                Text("↓ \(inbound)")
                Spacer()
                Text("↑ \(outbound)")
            }.font(.system(size: 11, design: .monospaced))
                .foregroundStyle(macAccent ?? CardArtwork.color(0x9ce6cd))
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.top, 4)
                .overlay(alignment: .top) { Rectangle().fill(.primary.opacity(0.2)).frame(height: 1) }
        }.monospacedDigit()
            .task {
                while !Task.isCancelled {
                    if let info = try? URL.homeDirectory.resourceValues(forKeys: [
                        .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
                    ]),
                        let total = info.volumeTotalCapacity, total > 0, let free = info.volumeAvailableCapacity
                    {
                        disk = 1 - Double(free) / Double(total)
                    }
                    do { try await Task.sleep(for: .seconds(2)) } catch { break }
                    let next = HostSample()
                    load = (next.active - last.active) / max(1, next.total - last.total)
                    let rate = InterfaceTraffic.rate(from: last.traffic, to: next.traffic,
                                                     seconds: next.time - last.time)
                    func speed(_ bytesPerSecond: Double?) -> String {
                        guard let bytesPerSecond else { return "—" }
                        return ByteCountFormatter.string(fromByteCount: Int64(bytesPerSecond),
                                                         countStyle: .file) + "/s"
                    }
                    inbound = speed(rate?.down)
                    outbound = speed(rate?.up)
                    last = next
                }
            }
    }
}
