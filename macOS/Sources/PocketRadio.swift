import AVFoundation
import Combine
import SwiftUI

struct RadioStation: Codable, Equatable {
    static let limit = 8
    var name: String
    var url: URL

    /// Accepts a secure stream or playlist address and falls back to its host for a name.
    init?(name: String, address: String) {
        guard let url = IslandNewsFeed.httpsURL(address) else { return nil }
        self.url = url
        self.name = name.isEmpty ? url.host ?? address : name
    }

    /// Stations on the dial until the owner changes them. Each uses the stream address its broadcaster publishes for players.
    static let starters: [RadioStation] = [
        ("KEXP", "https://kexp.streamguys1.com/kexp160.aac"),
        ("WFMU", "https://stream0.wfmu.org/freeform-128k"),
        ("Swiss Jazz", "https://stream.srg-ssr.ch/srgssr/rsj/mp3/128"),
        ("Swiss Classic", "https://stream.srg-ssr.ch/srgssr/rsc_de/mp3/128"),
        ("Swiss Pop", "https://stream.srg-ssr.ch/srgssr/rsp/mp3/128")
    ].compactMap { RadioStation(name: $0.0, address: $0.1) }

    /// A .pls or .m3u file lists streams. Other addresses, including HLS, play as they are.
    var isPlaylist: Bool { ["pls", "m3u"].contains(url.pathExtension.lowercased()) }

    static func stream(inPlaylist text: String) -> URL? {
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isFile = trimmed.lowercased().hasPrefix("file")
            let address = isFile ? trimmed.split(separator: "=", maxSplits: 1).dropFirst().first.map(String.init) : trimmed
            if let address, let url = IslandNewsFeed.httpsURL(address) { return url }
        }
        return nil
    }
}

/// Spreads the saved stations along the dial.
enum RadioDial {
    static func position(_ station: Int, of count: Int) -> Double {
        (Double(station) + 0.5) / Double(max(1, count))
    }

    static func station(at position: Double, of count: Int) -> Int? {
        guard let near = nearest(to: position, of: count) else { return nil }
        let reach = min(0.06, 0.3 / Double(count))
        return abs(Self.position(near, of: count) - position) <= reach ? near : nil
    }

    static func nearest(to position: Double, of count: Int) -> Int? {
        guard count > 0 else { return nil }
        return min(count - 1, max(0, Int(position * Double(count))))
    }
}

/// One radio for the whole app. It connects only after the owner picks a station.
@MainActor
final class RadioTuner: ObservableObject {
    static let shared = RadioTuner()
    enum Signal { case off, tuning, playing, lost }

    @Published private(set) var stations: [RadioStation]
    @Published private(set) var current: Int?
    @Published private(set) var signal = Signal.off
    @Published private(set) var needle: Double
    private let defaults: UserDefaults
    private var player: AVPlayer?
    private var lookup: Task<Void, Never>?
    private var watchers: Set<AnyCancellable> = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Nothing saved means a first run. An emptied dial is saved, so removed stations stay away.
        let data: Data? = defaults.data(forKey: "RadioStations")
        let saved: [RadioStation] = data == nil ? RadioStation.starters
            : data.flatMap { try? JSONDecoder().decode([RadioStation].self, from: $0) } ?? []
        let list = Array(saved.filter { IslandNewsFeed.httpsURL($0.url.absoluteString) != nil }.prefix(RadioStation.limit))
        stations = list
        needle = list.isEmpty ? 0.5 : RadioDial.position(0, of: list.count)
    }

    private func save() { defaults.set(try? JSONEncoder().encode(stations), forKey: "RadioStations") }

    /// Adds a station without connecting to it.
    @discardableResult
    func add(_ station: RadioStation) -> Bool {
        guard stations.count < RadioStation.limit else { return false }
        stations.append(station)
        save()
        // The others move along the dial to make room.
        needle = RadioDial.position(current ?? stations.count - 1, of: stations.count)
        return true
    }

    func remove(_ index: Int) {
        guard stations.indices.contains(index) else { return }
        if current == index { turnOff() }
        stations.remove(at: index)
        if let playing = current, playing > index { current = playing - 1 }
        save()
        needle = stations.isEmpty ? 0.5 : RadioDial.position(current ?? 0, of: stations.count)
    }

    /// Moves the needle. Nothing connects until it is let go.
    func slide(to position: Double) { needle = min(1, max(0, position)) }

    func letGo() {
        if let station = RadioDial.nearest(to: needle, of: stations.count) { tune(station) }
    }

    func tune(_ index: Int) {
        guard stations.indices.contains(index) else { return }
        needle = RadioDial.position(index, of: stations.count)
        if current == index, signal == .playing || signal == .tuning { return }
        disconnect()
        CardSound.stopAll(except: .radio)
        current = index
        signal = .tuning
        let station = stations[index]
        guard station.isPlaylist else { return connect(station.url) }
        lookup = Task { [weak self] in
            let text: String? = try? await RadioTuner.playlist(at: station.url)
            guard let self, !Task.isCancelled else { return }
            if let text, let url = RadioStation.stream(inPlaylist: text) {
                connect(url)
            } else {
                signal = .lost
            }
        }
    }

    /// Limits the size and time, in case the address turns out to be an endless stream.
    private nonisolated static func playlist(at url: URL) async throws -> String {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        let (bytes, _) = try await URLSession.shared.bytes(for: request)
        let deadline = Date().addingTimeInterval(12)
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count == 65_536 || Date() > deadline { throw CocoaError(.fileReadTooLarge) }
        }
        return String(decoding: data, as: UTF8.self)
    }

    func turnOff() {
        disconnect()
        if current != nil { current = nil }
        if signal != .off { signal = .off }
    }

    private func disconnect() {
        lookup?.cancel()
        lookup = nil
        watchers.removeAll()
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
    }

    private func connect(_ url: URL) {
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        self.player = player
        player.publisher(for: \.timeControlStatus).receive(on: DispatchQueue.main).sink { [weak self] status in
            guard let self, signal != .lost else { return }
            if status == .playing { signal = .playing } else if status == .waitingToPlayAtSpecifiedRate { signal = .tuning }
        }.store(in: &watchers)
        item.publisher(for: \.status).receive(on: DispatchQueue.main).sink { [weak self] status in
            if status == .failed { self?.lose() }
        }.store(in: &watchers)
        for name in [Notification.Name.AVPlayerItemFailedToPlayToEndTime, .AVPlayerItemDidPlayToEndTime] {
            NotificationCenter.default.publisher(for: name, object: item).receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.lose() }.store(in: &watchers)
        }
        player.play()
    }

    private func lose() {
        disconnect()
        signal = .lost
    }
}

struct PocketRadioCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var radio = RadioTuner.shared
    @State private var sliding = false
    private let ink = CardArtwork.color(0x3b3321)

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 8) {
                if proxy.size.width > 150 { grille.frame(width: proxy.size.width * (proxy.size.width > 195 ? 0.27 : 0.22)) }
                VStack(spacing: 6) {
                    display
                    keys.frame(height: 28)
                }
            }
        }
        .padding(.horizontal, 9).padding(.bottom, 9)
        .contextMenu { stationMenu }
    }

    /// A clear dark wood behind the card, shared with the Walnut theme.
    static var surface: some View {
        CardArtwork.color(0x3d2010).overlay {
            if let wood = ModuleTheme.walnut.headerTexture {
                Canvas { context, size in
                    let image = context.resolve(Image(nsImage: wood).interpolation(.high))
                    for tile in PremiumTextureGrid.tiles(in: size, imageSize: wood.size) {
                        var copy = context
                        copy.translateBy(x: tile.mirrorX ? tile.rect.maxX : tile.rect.minX,
                                         y: tile.mirrorY ? tile.rect.maxY : tile.rect.minY)
                        copy.scaleBy(x: tile.mirrorX ? -1 : 1, y: tile.mirrorY ? -1 : 1)
                        copy.draw(image, in: CGRect(origin: .zero, size: tile.rect.size))
                    }
                }
            }
        }
    }

    private var grille: some View {
        Canvas { context, size in
            let pitch: CGFloat = 6
            let columns = max(1, Int((size.width - 8) / pitch))
            let rows = max(1, Int((size.height - 8) / pitch))
            let left = (size.width - CGFloat(columns - 1) * pitch) / 2
            let top = (size.height - CGFloat(rows - 1) * pitch) / 2
            var holes = Path()
            for column in 0..<columns {
                for row in 0..<rows {
                    holes.addEllipse(in: CGRect(x: left + CGFloat(column) * pitch - 1.7, y: top + CGFloat(row) * pitch - 1.7,
                                                width: 3.4, height: 3.4))
                }
            }
            context.fill(holes, with: .color(CardArtwork.color(0x3a240e)))
        }
        .background(CardArtwork.color(0xc7a565), in: RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.35), lineWidth: 1) }
        .accessibilityHidden(true)
    }

    private var heading: (String, String) {
        if radio.stations.isEmpty { return ("No stations yet", "Click + to add one") }
        if sliding {
            guard let near = RadioDial.station(at: radio.needle, of: radio.stations.count) else { return ("Between stations", "Let go to tune in") }
            return (radio.stations[near].name, "Let go to tune in")
        }
        guard let current = radio.current, radio.stations.indices.contains(current) else { return ("Off", "Press a key to tune in") }
        let name = radio.stations[current].name
        switch radio.signal {
        case .off, .tuning: return (name, "Tuning…")
        case .playing: return (name, "Tuned in")
        case .lost: return (name, "No signal")
        }
    }

    private var display: some View {
        let (title, detail) = heading
        let lit: Bool = radio.current != nil || sliding
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                Text(title).font(.system(size: 12, weight: .bold)).lineLimit(1).minimumScaleFactor(0.85).truncationMode(.tail)
                Spacer(minLength: 0)
                Menu { stationMenu } label: {
                    Image(systemName: "ellipsis").font(.system(size: 10, weight: .bold))
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().tint(ink)
                .help("Stations").accessibilityLabel("Stations")
            }
            .frame(height: 15)
            Text(detail).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            scale.frame(height: 26)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 7).padding(.top, 5).padding(.bottom, 3)
        .background(CardArtwork.color(lit ? 0xffe09a : 0xc4b48c), in: RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.35), lineWidth: 1) }
    }

    private var scale: some View {
        GeometryReader { proxy in
            let inset: CGFloat = 11
            let width: CGFloat = max(1, proxy.size.width - 2 * inset)
            Canvas { context, size in
                // A dial too tight for three digits at each mark names every other one.
                let widest = context.resolve(Text("100").font(.system(size: 11, weight: .semibold))).measure(in: size).width
                let labelStep: Int = width / 5 < widest + 2 ? 10 : 5
                for tick in 0...25 {
                    let x = inset + width * CGFloat(tick) / 25
                    let height: CGFloat = tick.isMultiple(of: 5) ? 7 : 4
                    context.fill(Path(CGRect(x: x - 0.5, y: 2, width: 1, height: height)), with: .color(ink))
                    if tick.isMultiple(of: labelStep) {
                        let mark = Text("\(88 + tick * 4 / 5)").font(.system(size: 11, weight: .semibold)).foregroundStyle(ink)
                        context.draw(mark, at: CGPoint(x: x, y: 18))
                    }
                }
                let x = inset + width * CGFloat(radio.needle)
                context.fill(Path(CGRect(x: x - 1, y: 0, width: 2, height: 12)), with: .color(CardArtwork.color(0xd1301c)))
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                guard !radio.stations.isEmpty else { return }
                if !sliding { sliding = true; interaction(true) }
                radio.slide(to: Double((event.location.x - inset) / width))
            }.onEnded { _ in
                guard sliding else { return }
                sliding = false
                radio.letGo()
                interaction(false)
            })
        }
        .keyAdjustable { turn($0) }
        .accessibilityElement()
        .accessibilityLabel("Tuning dial")
        .accessibilityValue(heading.0)
        .accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
    }

    private func turn(_ step: Int) {
        radio.tune((radio.current ?? (step > 0 ? -1 : radio.stations.count)) + step)
    }

    private var keys: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<3, id: \.self) { index in
                if radio.stations.indices.contains(index) {
                    let name = radio.stations[index].name
                    RadioKey(title: "\(index + 1)", label: name, selected: radio.current == index, lit: radio.current == index) { radio.tune(index) }
                } else {
                    RadioKey(title: "+", label: "Add a station", action: addStation)
                }
            }
            // Nothing is lit while the radio is off.
            RadioKey(title: "Off", label: "Turn the radio off", selected: radio.current == nil) { radio.turnOff() }
        }
        .padding(2)
        .background {
            let slot = LinearGradient(colors: [CardArtwork.color(0x0c0502), CardArtwork.color(0x24120a)], startPoint: .top, endPoint: .bottom)
            RoundedRectangle(cornerRadius: 6)
                .fill(slot.shadow(.inner(color: .black, radius: 1.5, y: 1.5)))
                .shadow(color: CardArtwork.color(0xffd9a0).opacity(0.18), radius: 0, y: 0.75)
        }
    }

    @ViewBuilder private var stationMenu: some View {
        ForEach(Array(radio.stations.enumerated()), id: \.offset) { index, station in
            Button {
                radio.tune(index)
            } label: {
                if radio.current == index { Label(station.name, systemImage: "checkmark") } else { Text(station.name) }
            }
        }
        Divider()
        Button("Add Station…", action: addStation).disabled(radio.stations.count >= RadioStation.limit)
        Menu("Remove Station") {
            ForEach(Array(radio.stations.enumerated()), id: \.offset) { index, station in
                Button(station.name) { radio.remove(index) }
            }
        }
        .disabled(radio.stations.isEmpty)
    }

    private func addStation() {
        interaction(true)
        defer { interaction(false) }
        var name = ""
        var address = ""
        var note = "Paste the station’s direct stream address. It must start with https. "
            + "Stations and their hosts can see your IP address while you listen."
        while let answers = CardPrompt.ask("Add a Station", note: note, confirm: "Add", fields: [
            .init(label: "Name", value: name), .init(label: "Stream address", value: address)
        ]) {
            name = answers[0]
            address = answers[1]
            if let station = RadioStation(name: name, address: address) {
                radio.add(station)
                return
            }
            note = "That isn’t a complete https address. Look for a link to the stream itself, often ending in .mp3, .aac, .m3u8 or .pls."
        }
    }
}

/// An ivory key that stays in place and lights up from inside while its station plays.
private struct RadioKey: View {
    let title: String
    let label: String
    var selected = false
    var lit = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 11, weight: .bold)).foregroundStyle(CardArtwork.color(0x3b2410))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { cap }
                .contentShape(Rectangle())
        }
        .buttonStyle(.card)
        .help(label).accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var cap: some View {
        let colors: [UInt32] = lit ? [0xfff6cf, 0xffd873, 0xf3a52f] : [0xe3d3ab, 0xefe3c4, 0xfbf3de]
        let stops: [Gradient.Stop] = zip(colors, [0, lit ? 0.45 : 0.55, 1]).map { .init(color: CardArtwork.color($0), location: $1) }
        let face = EllipticalGradient(stops: stops, center: UnitPoint(x: 0.5, y: lit ? 0.55 : 0.62),
                                      startRadiusFraction: 0, endRadiusFraction: lit ? 0.85 : 1)
        let highlight: Color = CardArtwork.color(lit ? 0xfff8de : 0xfffdf4)
        let shade: Color = CardArtwork.color(lit ? 0xb8660f : 0x8f774a)
        let shaped = face
            .shadow(.inner(color: shade.opacity(0.6), radius: 1, y: -2))
            .shadow(.inner(color: shade.opacity(0.35), radius: 0.7, x: -1))
            .shadow(.inner(color: highlight.opacity(0.5), radius: 0.7, x: 1))
            .shadow(.inner(color: highlight, radius: 0.4, y: 1))
        return RoundedRectangle(cornerRadius: 4)
            .fill(shaped)
            // The shadow and glow belong to the key, not its lettering.
            .shadow(color: lit ? CardArtwork.color(0xffac3a).opacity(0.6) : .black, radius: lit ? 4 : 0.8, y: lit ? 0 : 1)
    }
}
