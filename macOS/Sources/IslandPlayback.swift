import AppKit
import SwiftUI

@MainActor
final class IslandPlayback: ObservableObject {
    enum Player: String, CaseIterable, Identifiable {
        case music = "com.apple.Music"
        case spotify = "com.spotify.client"
        case vlc = "org.videolan.vlc"

        var id: Self { self }
        var name: String {
            switch self { case .music: "Music"; case .spotify: "Spotify"; case .vlc: "VLC" }
        }
    }

    enum Command: Equatable {
        case previous, toggle, next
        case seek(Double)

        var script: String {
            switch self {
            case .previous: "previous track"
            case .toggle: "playpause"
            case .next: "next track"
            case .seek(let seconds): "set player position to \(seconds.isFinite ? max(0, seconds) : 0)"
            }
        }
    }

    struct Track: Equatable {
        let title: String
        let artist: String
        let playing: Bool
        let elapsed: Double
        let duration: Double
        let artworkData: Data?
        let artworkURL: URL?

        var compactTitle: String {
            let credit = artist.trimmingCharacters(in: .whitespacesAndNewlines)
            return credit.isEmpty ? title : "\(credit) - \(title)"
        }
    }

    @Published private(set) var track: Track?
    @Published private(set) var message: String?
    @Published private(set) var sources: [PlaybackSource] = []
    @Published private(set) var selectedID: String?
    @Published private(set) var preferredID: String?
    private var player: Player?
    private var automaticPlayer: Player?
    private var monitor = SustainedOutput()
    private var outputs: [PlaybackSource] = []
    private var browserTitle: (id: String, title: String)?
    private var titleTask: Task<Void, Never>?
    private var nextTitleCheck = Date.distantPast
    private var pollTask: Task<Void, Never>?
    private var nativeMessage: String?
    var selected: PlaybackSource? { sources.first { $0.id == selectedID } }
    var canControl: Bool { player != nil }
    var hasSystemOutput: Bool { !outputs.isEmpty }
    var showsSpectrum: Bool { UserDefaults.standard.bool(forKey: "LiveBars") && track?.playing == true }

    func choose(_ id: String?) {
        preferredID = id
        reconcile()
    }

    private var systemPlaybackEnabled: Bool {
        UserDefaults.standard.object(forKey: "SystemPlayback") as? Bool != false
    }

    private func clearOutput() {
        browserTitle = nil
        monitor = SustainedOutput()
        if !outputs.isEmpty { outputs = []; reconcile() }
    }

    func pollOutput(at now: Date) {
        guard systemPlaybackEnabled else { clearOutput(); return }
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            let clients = await Task.detached(priority: .utility) { SystemOutput.clients() }.value
            guard let self else { return }
            pollTask = nil
            guard systemPlaybackEnabled else { clearOutput(); return }
            outputs = monitor.update(SystemOutput.sources(clients), now: now)
            reconcile()
            updateBrowser(at: now)
        }
    }

    private func updateBrowser(at now: Date) {
        guard UserDefaults.standard.bool(forKey: "YouTubeTitle"), let id = selectedID,
              id == BrowserMedia.safari || id == BrowserMedia.chrome else {
            browserTitle = nil
            return
        }
        guard titleTask == nil, now >= nextTitleCheck else { return }
        nextTitleCheck = now.addingTimeInterval(4)
        titleTask = Task { [weak self] in
            let title = await BrowserMedia.title(for: id)
            guard let self else { return }
            titleTask = nil
            guard systemPlaybackEnabled, selectedID == id, UserDefaults.standard.bool(forKey: "YouTubeTitle") else { return }
            browserTitle = title.map { (id, $0) }
            reconcile()
        }
    }

    nonisolated static func selection(preferred: String?, current: String?, native: String?,
                                      active: [String], available: [String]) -> String? {
        if let preferred, available.contains(preferred) { return preferred }
        if let native, active.contains(native) { return native }
        if let current, active.contains(current) { return current }
        return active.first ?? native ?? available.first
    }

    private func reconcile() {
        let meter = LiveMeter.shared
        var choices: [PlaybackSource] = []
        var active: [String] = []
        for source in Player.allCases {
            guard let entry = tracks[source],
                  let app = NSRunningApplication.runningApplications(withBundleIdentifier: source.rawValue).first else { continue }
            choices.append(PlaybackSource(id: source.rawValue, name: source.name, pid: app.processIdentifier))
            if entry.playing { active.append(source.rawValue) }
        }
        for source in outputs where !choices.contains(where: { $0.id == source.id }) {
            guard !meter.silent else { continue }
            choices.append(source)
            active.append(source.id)
        }
        if choices != sources { sources = choices }
        let ids = choices.map(\.id)
        if let preferredID, !ids.contains(preferredID) { self.preferredID = nil }
        let id = Self.selection(preferred: preferredID, current: selectedID, native: automaticPlayer?.rawValue,
                                active: active, available: ids)
        if selectedID != id { selectedID = id; browserTitle = nil; nextTitleCheck = .distantPast }
        player = id.flatMap(Player.init(rawValue:)).flatMap { tracks[$0] == nil ? nil : $0 }
        var entry = player.flatMap { tracks[$0] }
        if entry == nil, let source = selected {
            let title = browserTitle?.id == id && UserDefaults.standard.bool(forKey: "YouTubeTitle") ? browserTitle?.title : nil
            entry = Track(title: title ?? source.name, artist: title == nil ? "" : "YouTube",
                          playing: true, elapsed: 0, duration: 0, artworkData: nil, artworkURL: nil)
        }
        if track != entry { track = entry }
        let status = entry == nil ? nativeMessage : nil
        if message != status { message = status }
    }

    private var tracks: [Player: Track] = [:]
    private var retryAfter: [Player: Date] = [:]
    private var task: Task<Void, Never>?
    private var pendingCommand: (Player, Command)?

    func send(_ command: Command) {
        guard let player else { return }
        pendingCommand = (player, command)
        refresh()
    }

    func refresh() {
        guard task == nil else { return }
        var running: [Player: URL] = [:]
        for player in Player.allCases {
            running[player] = NSRunningApplication.runningApplications(withBundleIdentifier: player.rawValue)
                .first?.bundleURL
        }
        tracks = tracks.filter { running[$0.key] != nil }
        retryAfter = retryAfter.filter { running[$0.key] != nil }
        let requests = running.filter { (retryAfter[$0.key] ?? .distantPast) <= Date() }
        guard !requests.isEmpty else {
            automaticPlayer = nil
            nativeMessage = running.isEmpty ? "Waiting for audio" : "Allow controls in Automation"
            pendingCommand = nil
            reconcile()
            return
        }
        let command = pendingCommand
        pendingCommand = nil
        let previous = tracks
        task = Task { [weak self] in
            let results = await withTaskGroup(of: (Player, Result<Track?, QueryError>).self) { group in
                for (source, url) in requests {
                    group.addTask {
                        let action = command?.0 == source ? command?.1 : nil
                        return (source, await Self.query(source, at: url, command: action, previous: previous[source]))
                    }
                }
                var entries: [(Player, Result<Track?, QueryError>)] = []
                for await result in group { entries.append(result) }
                return entries
            }
            guard let self else { return }
            task = nil
            for (source, result) in results {
                switch result {
                case .success(let value):
                    tracks[source] = value
                    retryAfter[source] = nil
                case .failure:
                    retryAfter[source] = Date().addingTimeInterval(30)
                    tracks[source] = nil
                }
            }
            automaticPlayer = Self.activePlayer(in: tracks, previous: previous, selected: automaticPlayer)
            nativeMessage = retryAfter.isEmpty ? "Waiting for audio" : "Allow controls in Automation"
            reconcile()
            if pendingCommand != nil { refresh() }
        }
    }

    nonisolated static func activePlayer(in tracks: [Player: Track], previous: [Player: Track],
                                         selected: Player?) -> Player? {
        let playing = Player.allCases.filter { tracks[$0]?.playing == true }
        if let started = playing.first(where: { previous[$0]?.playing != true }) { return started }
        if let selected, playing.contains(selected) { return selected }
        if let active = playing.first { return active }
        if let selected, tracks[selected] != nil { return selected }
        return Player.allCases.first { tracks[$0] != nil }
    }

    private enum QueryError: LocalizedError {
        case unavailable

    }

    private nonisolated static func query(_ player: Player, at appURL: URL, command: Command?, previous: Track?) async -> Result<Track?, QueryError> {
        await Task.detached(priority: .utility) {
            let divisor = player == .spotify ? 1000 : 1
            func literal(_ text: String) -> String {
                "\"" + text.replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"") + "\""
            }
            let path = literal(appURL.path)
            let artworkQuery = player == .spotify ? """
                try
                    set artworkAddress to artwork url of current track
                end try
                """ : ""
            let script = """
                set fieldDelimiter to character id 31
                if application \(path) is not running then return ""
                set artworkAddress to ""
                tell application \(path)
                    with timeout of 3 seconds
                        \(command?.script ?? "")
                        if player state is stopped then return ""
                        set playingNow to (player state is playing)
                        set elapsedSeconds to player position
                        set trackLength to (duration of current track) / \(divisor)
                        set songName to name of current track
                        set artistName to artist of current track
                        \(artworkQuery)
                    end timeout
                end tell
                return songName & fieldDelimiter & artistName & fieldDelimiter & (playingNow as text) & fieldDelimiter & (elapsedSeconds as text) & fieldDelimiter & (trackLength as text) & fieldDelimiter & artworkAddress
                """
            var query = script
            if player == .vlc {
                let action: String
                switch command {
                case .toggle: action = "play"
                case .previous: action = "previous"
                case .next: action = "next"
                case .seek(let seconds): action = "set current time to \(Int(min(Double(Int32.max), max(0, seconds))))"
                case nil: action = ""
                }
                query = """
                if application \(path) is not running then return ""
                set fieldDelimiter to character id 31
                tell application \(path)
                    with timeout of 3 seconds
                        \(action)
                        set songName to name of current item
                        if songName is missing value or songName is "" then return ""
                        return songName & fieldDelimiter & "VLC" & fieldDelimiter & (playing as text) & fieldDelimiter & (current time as text) & fieldDelimiter & (duration of current item as text) & fieldDelimiter
                    end timeout
                end tell
                """
            }
            guard let result = runScript(query) else { return .failure(.unavailable) }
            let fields = result
                .trimmingCharacters(in: .newlines)
                .split(separator: "\u{1f}", omittingEmptySubsequences: false)
            guard fields.count == 6 else { return .success(nil) }
            func seconds(_ field: Substring) -> Double {
                let value = Double(field.replacingOccurrences(of: ",", with: ".")) ?? 0
                return value.isFinite ? max(0, value) : 0
            }
            let title = String(fields[0])
            let artist = String(fields[1])
            let sameTrack = previous?.title == title && previous?.artist == artist
            let artworkData = sameTrack ? previous?.artworkData : player == .music ? musicArtwork(at: path) : nil
            let url = URL(string: String(fields[5]))
            let allowedURL = url?.scheme == "https" && url?.host == "i.scdn.co" ? url : nil
            return .success(Track(title: title, artist: artist, playing: fields[2] == "true",
                                  elapsed: seconds(fields[3]), duration: seconds(fields[4]),
                                  artworkData: artworkData, artworkURL: allowedURL))
        }.value
    }

    private nonisolated static func musicArtwork(at path: String) -> Data? {
        let script = """
            if application \(path) is not running then return ""
            tell application \(path)
                with timeout of 2 seconds
                    return raw data of artwork 1 of current track
                end timeout
            end tell
            """
        guard let response = runScript(script, sourceForm: true)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              response.hasPrefix("«data "), response.hasSuffix("»") else { return nil }
        // AppleScript renders raw data as a four-character type followed by hexadecimal bytes.
        let hex = Array(response.dropFirst(10).dropLast().utf8)
        guard hex.count.isMultiple(of: 2), hex.count <= 12_000_000 else { return nil }
        var bytes = Data(capacity: hex.count / 2)
        for index in stride(from: 0, to: hex.count, by: 2) {
            guard let byte = UInt8(String(decoding: hex[index...index + 1], as: UTF8.self), radix: 16)
            else { return nil }
            bytes.append(byte)
        }
        return bytes
    }

    nonisolated static func runScript(_ script: String, sourceForm: Bool = false) -> String? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = sourceForm ? ["-s", "s", "-e", script] : ["-e", script]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }
}

struct IslandTrackMarquee: View {
    let text: String
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @AppStorage("IslandMotion") private var motion = true
    private var reduceMotion: Bool { systemReduced || !motion }
    @State private var textWidth: CGFloat = 0
    @State private var started = Date()

    var body: some View {
        GeometryReader { geometry in
            let scrolling = playing && !reduceMotion && textWidth > geometry.size.width
            Group {
                if scrolling {
                    let gap: CGFloat = 24
                    let distance = textWidth + gap
                    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                        let elapsed = max(0, context.date.timeIntervalSince(started))
                        let cycle = 1.2 + distance / 28
                        let position = elapsed.truncatingRemainder(dividingBy: cycle)
                        HStack(spacing: gap) {
                            Text(text).fixedSize()
                            Text(text).fixedSize()
                        }
                        .offset(x: -max(0, position - 1.2) * 28)
                    }
                } else {
                    Text(text).lineLimit(1)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: scrolling ? .leading : .center)
            .clipped()
        }
        .background(alignment: .leading) {
            Text(text).fixedSize().hidden()
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { textWidth = $0 }
        }
        .cardFont(size: 13, weight: .semibold, design: .rounded)
        .onChange(of: text) { _, _ in started = Date() }
        .onChange(of: playing) { _, _ in started = Date() }
        .accessibilityHidden(true)
    }
}

enum PlaybackBars {
    // Group the existing log-scaled spectrum at roughly 210 Hz, 850 Hz and 3 kHz.
    static let ranges = [0..<4, 4..<9, 9..<15, 15..<24]

    static func level(_ index: Int, bands: [Double], time: TimeInterval, age: TimeInterval) -> Double {
        if bands.count == 24 {
            let peak = bands[ranges[index]].max() ?? 0
            // Expand the midrange and let the bars fall if capture stops delivering buffers.
            let fade = min(1, max(0, (0.35 - age) / 0.25))
            return peak * peak * fade
        }

        // Without capture, stagger the beats and vary their strength independently.
        let i = Double(index)
        let beat = time * (2.4 + 0.31 * i) + 0.37 * i
        let phase = beat - floor(beat)
        let pulse = min(phase / 0.18, (1 - phase) / 0.82)
        let strength = 0.72 + 0.28 * sin(2.3 * time + 2.1 * i)
        return pulse * strength
    }
}

struct IslandWaveform: View {
    @Environment(\.islandAccent) private var islandAccent
    @ObservedObject private var meter = LiveMeter.shared
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @AppStorage("IslandMotion") private var motion = true

    var body: some View {
        let active = playing && motion && !systemReduced
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !active)) { context in
            let age = ProcessInfo.processInfo.systemUptime - meter.bandsUpdatedAt
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(PlaybackBars.ranges.indices, id: \.self) { index in
                    let level = active ? PlaybackBars.level(index, bands: meter.bands,
                        time: context.date.timeIntervalSinceReferenceDate, age: age) : 0
                    Capsule()
                        .frame(width: 3, height: active ? 3 + 14 * level : [5, 10, 13, 7][index])
                        .animation(active && !meter.bands.isEmpty ? .easeOut(duration: 0.075) : nil, value: level)
                }
            }
            .frame(height: 18, alignment: .bottom)
            .foregroundStyle(islandAccent)
            .accessibilityHidden(true)
        }
    }
}

struct IslandCover: View {
    @Environment(\.macAccent) private var macAccent
    @Environment(\.themeCraft) private var craft
    @ObservedObject var playback: IslandPlayback

    var body: some View {
        GeometryReader { proxy in
            Group {
                if let data = playback.track?.artworkData, let image = NSImage(data: data) {
                    Image(nsImage: image).resizable().scaledToFill()
                } else if let url = playback.track?.artworkURL {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() }
                        else { placeholder }
                    }
                } else if let icon = playback.selected?.app?.icon {
                    Image(nsImage: icon).resizable().interpolation(.high).scaledToFit()
                } else {
                    placeholder
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipShape(RoundedRectangle(cornerRadius: craft?.isPixel == true ? 0 : 5))
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var placeholder: some View {
        if craft == .riso {
            RisoCover()
        } else if craft == .departures {
            ZStack {
                CardArtwork.color(ThemeCraft.signal)
                Image(systemName: "music.note").font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
            }
        } else if let craft, craft.isRetro {
            retroSleeve(craft)
        } else {
            plainPlaceholder
        }
    }

    private func retroSleeve(_ craft: ThemeCraft) -> some View {
        let (sleeve, note): (Color, Color) = switch craft {
        case .workbench: (.black, craft.accent)
        case .pocket: (CardArtwork.color(ThemeCraft.lcdLight), craft.ink)
        default: (.white, .black)
        }
        return ZStack {
            if craft == .aqua {
                LinearGradient(colors: [CardArtwork.color(0x86bff8), CardArtwork.color(0x1c5fb8)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "music.note").font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
            } else {
                sleeve
                // The same sleeve appears at rest, where it is less than half the size.
                ViewThatFits {
                    CraftIcon(name: "music.note", scale: 2.5).padding(8)
                    CraftIcon(name: "music.note", scale: 1.5).padding(2)
                    CraftIcon(name: "music.note", scale: 1)
                }.foregroundStyle(note)
                Rectangle().strokeBorder(craft.ink, lineWidth: 1.5)
            }
        }
    }

    private var plainPlaceholder: some View {
        ZStack {
            if macAccent == nil {
                Rectangle().fill(Color(red: 0.26, green: 0.18, blue: 0.15))
            } else {
                Rectangle().fill(.primary.opacity(0.09))
            }
            Image(systemName: "music.note").font(.system(size: 12)).foregroundStyle(.tint)
        }
    }
}

struct IslandPlaybackView<Artwork: View>: View {
    @ObservedObject var playback: IslandPlayback
    let interactionChanged: (Bool) -> Void
    let sourceOpened: () -> Void
    var cassetteRadius = IslandDashboardModule.cardRadius
    let cassetteAtRest: Bool
    @Binding var playbackInteraction: Bool
    @State private var seeking = false
    @State private var openError: String?
    @State private var openingSource = false
    @ViewBuilder var artwork: () -> Artwork
    @Environment(\.themeCraft) private var craft

    @AppStorage(PlaybackCassette.preference) private var cassetteMode = false
    @AppStorage("LiveBars") private var liveBars = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var showSpectrum: Bool { liveBars && motion && !reduced && playback.track?.playing == true }

    private var sourceMenu: some View {
        Menu {
            Button { playback.choose(nil) } label: {
                Label("Automatic", systemImage: playback.preferredID == nil ? "checkmark" : "arrow.triangle.2.circlepath")
            }
            Divider()
            ForEach(playback.sources) { source in
                Button { playback.choose(source.id) } label: {
                    Label(source.name, systemImage: playback.selectedID == source.id ? "checkmark" : "speaker.wave.2")
                }
            }
        } label: {
            Image(systemName: "square.stack.3d.up.fill").frame(width: 24, height: 26)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help("Playback source").accessibilityLabel("Playback source")
    }

    var body: some View {
        content
            .onChange(of: seeking || openingSource || openError != nil) { _, active in
                playbackInteraction = active
                interactionChanged(active)
            }
            .onDisappear {
                if playbackInteraction { interactionChanged(false) }
                playbackInteraction = false
            }
            .alert("Playback source", isPresented: Binding(
                get: { openError != nil }, set: { if !$0 { openError = nil } }
            )) {
                Button("OK") { openError = nil }
            } message: { Text(openError ?? "") }
    }

    @ViewBuilder private var content: some View {
        if cassetteAtRest {
            PlaybackCassette(title: playback.track?.title ?? playback.message ?? "Waiting for audio",
                             artist: playback.track?.artist ?? "",
                             spinning: playback.track?.playing == true && motion && !reduced,
                             fillsCard: true, showMeter: playback.track?.playing == true,
                             spectrum: showSpectrum, cardRadius: cassetteRadius)
        } else if let track = playback.track {
            controls(for: track)
        } else if cassetteMode {
            PlaybackCassette(title: playback.message ?? "Waiting for audio", artist: "", spinning: false)
                .padding(.horizontal, 6).padding(.vertical, 2)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "music.note")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 40, height: 40)
                    .background(.primary.opacity(0.09), in: Circle())
                    .accessibilityHidden(true)
                Text(playback.message ?? "Waiting for audio")
                    .cardFont(size: 12, weight: .medium, design: .rounded)
                    .quietText()
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.horizontal, 12).padding(.bottom, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func controls(for track: IslandPlayback.Track) -> some View {
        VStack(spacing: cassetteMode ? 1 : 4) {
            if cassetteMode {
                PlaybackCassette(title: track.title, artist: track.artist,
                                spinning: track.playing && motion && !reduced)
                    .frame(height: track.duration > 0 ? 64 : 74)
                    .offset(y: -3)
            } else {
                HStack(alignment: .center, spacing: 9) {
                    artwork()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .cardFont(size: 13, weight: .semibold, design: .rounded)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .help(track.title)
                        Text(subtitle(for: track))
                            .cardFont(size: 11).quietText().lineLimit(1)
                        if track.duration > 0 {
                            IslandPlaybackProgress(elapsed: track.elapsed, duration: track.duration,
                                                   seek: { playback.send(.seek($0)) }, interactionChanged: { seeking = $0 })
                        } else if showSpectrum {
                            SoundStrip(style: .spectrum, sample: false, playing: true).frame(height: 19)
                                .help("Combined system audio").accessibilityLabel("System audio spectrum")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            let showSources = playback.sources.count > 1 || playback.preferredID != nil
            if playback.canControl {
                // Equal flexible side widths keep play/pause on the card's centerline.
                HStack(spacing: 2) {
                    Color.clear.overlay(alignment: .leading) {
                        if showSources { sourceMenu }
                    }
                    HStack(spacing: cassetteMode ? 3 : 0) {
                        control(.previous, "backward.fill", "Previous track")
                        control(.toggle, track.playing ? "pause.fill" : "play.fill", track.playing ? "Pause" : "Play")
                        control(.next, "forward.fill", "Next track")
                    }.fixedSize()
                    Color.clear.overlay(alignment: .trailing) {
                        if showSpectrum && track.duration > 0 {
                            SoundStrip(style: .spectrum, sample: false, playing: true)
                                .frame(maxWidth: 36, maxHeight: 18).help("Combined system audio")
                        } else {
                            IslandWaveform(playing: track.playing).allowsHitTesting(false)
                        }
                    }
                }.frame(height: cassetteMode ? 24 : 38)
            } else {
                HStack(spacing: 0) {
                    if showSources { sourceMenu }
                    Spacer(minLength: 2)
                    if let source = playback.selected {
                        Button {
                            openingSource = true
                            Task { @MainActor in
                                defer { openingSource = false }
                                do {
                                    try await source.openApplication()
                                    sourceOpened()
                                } catch {
                                    openError = "Couldn’t open " + source.name + ". " + error.localizedDescription
                                }
                            }
                        } label: {
                            Label("Open " + source.name, systemImage: "arrow.up.forward.app")
                                .cardFont(size: 11, weight: .semibold).lineLimit(1)
                                .padding(.horizontal, 10).frame(height: cassetteMode ? 24 : 27)
                                .background(.primary.opacity(0.10), in: Capsule())
                        }
                        .buttonStyle(.card)
                        .disabled(openingSource)
                        .help("Open " + source.name)
                    }
                    if cassetteMode {
                        IslandWaveform(playing: track.playing).padding(.leading, 4)
                            .allowsHitTesting(false)
                    }
                }.frame(height: cassetteMode ? 24 : 38)
            }
            if cassetteMode && track.duration > 0 {
                IslandPlaybackProgress(elapsed: track.elapsed, duration: track.duration,
                                       seek: { playback.send(.seek($0)) }, interactionChanged: { seeking = $0 },
                                       accentOverride: PlaybackCassette.amber)
                    .environment(\.macAccent, nil)
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
        .padding(.horizontal, 12).padding(.vertical, cassetteMode ? 0 : 4)
    }

    private func subtitle(for track: IslandPlayback.Track) -> String {
        if !track.artist.isEmpty { return track.artist }
        return playback.canControl ? (playback.selected?.name ?? "") : "System audio"
    }

    private var retro: ThemeCraft? { !cassetteMode && craft?.isRetro == true ? craft : nil }

    private func control(_ command: IslandPlayback.Command, _ symbol: String, _ label: String) -> some View {
        let primary = command == .toggle
        return Button { playback.send(command) } label: {
            CraftIcon(name: symbol, scale: primary ? 2 : 1.5)
                .font(.system(size: retro == .aqua ? (primary ? 14 : 11) : primary ? (cassetteMode ? 16 : 21) : (cassetteMode ? 14 : 16), weight: .semibold))
                .frame(width: primary ? 38 : 31, height: cassetteMode ? 24 : 38)
                .foregroundStyle(retro.map { AnyShapeStyle(CraftButtonFace.ink($0, active: $0 == .aqua && primary)) } ?? AnyShapeStyle(.primary))
                .background {
                    if let retro {
                        CraftButtonFace(craft: retro, active: retro == .aqua && primary).frame(height: 24).padding(.horizontal, 2)
                    } else {
                        RoundedRectangle(cornerRadius: cassetteMode ? 5 : 19)
                            .fill(.primary.opacity(cassetteMode ? 0.10 : (primary ? 0.15 : 0)))
                    }
                }
        }
        .buttonStyle(.card)
        .accessibilityLabel(label)
        .help(label)
    }
}


private struct IslandPlaybackProgress: View {
    @Environment(\.macAccent) private var macAccent
    @Environment(\.islandAccent) private var islandAccent
    @Environment(\.themeCraft) private var craft
    let elapsed: Double
    let duration: Double
    let seek: (Double) -> Void
    let interactionChanged: (Bool) -> Void
    var accentOverride: Color? = nil
    @GestureState private var scrub: Double?
    private var knob: CGFloat { macAccent == nil ? 9 : 7 }

    private var displayedTime: Double { scrub ?? min(max(0, elapsed), duration) }

    var body: some View {
        let layout = macAccent == nil ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 0))
        return layout {
            if macAccent == nil { Text(timestamp(displayedTime)) }
            GeometryReader { proxy in
                let travel = max(0, proxy.size.width - knob)
                let offset = travel * (displayedTime / duration)
                ZStack(alignment: .leading) {
                    if accentOverride == nil, let craft, craft.isRetro {
                        CraftProgress(craft: craft, fraction: displayedTime / duration).frame(height: 8)
                    } else {
                        Capsule().fill(.primary.opacity(0.17)).frame(height: 4)
                        Capsule().fill(accentOverride ?? islandAccent).frame(width: offset + knob / 2, height: 4)
                        Circle().fill(accentOverride ?? islandAccent).frame(width: knob, height: knob)
                            .scaleEffect(scrub == nil ? 1 : 1.35).offset(x: offset)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($scrub) { value, current, _ in
                            current = position(at: value.location.x, travel: travel)
                        }
                        .onEnded { seek(position(at: $0.location.x, travel: travel)) }
                )
            }
            .frame(height: macAccent == nil ? 19 : 11)
            if macAccent != nil {
                HStack {
                    Text(timestamp(displayedTime))
                    Spacer()
                    Text(timestamp(duration))
                }.cardFont(size: 11, weight: .medium).monospacedDigit()
            } else { Text(timestamp(duration)) }
        }
        .onChange(of: scrub != nil) { _, isScrubbing in interactionChanged(isScrubbing) }
        .onDisappear { if scrub != nil { interactionChanged(false) } }
        .cardFont(size: 11, weight: .medium, design: .monospaced)
        .fadedText(0.67)
        .keyAdjustable { seek(min(duration, max(0, displayedTime + Double($0) * 5))) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(timestamp(displayedTime)) of \(timestamp(duration))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: seek(min(duration, displayedTime + 5))
            case .decrement: seek(max(0, displayedTime - 5))
            @unknown default: break
            }
        }
    }

    private func position(at x: CGFloat, travel: CGFloat) -> Double {
        guard travel > 0 else { return displayedTime }
        return min(max((x - knob / 2) / travel, 0), 1) * duration
    }

    private func timestamp(_ seconds: Double) -> String {
        let whole = Int(min(seconds, Double(Int32.max)))
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }
}
