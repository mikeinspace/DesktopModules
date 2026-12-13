import AppKit
import SwiftUI

@MainActor
final class IslandPlayback: ObservableObject {
    enum Player: String, CaseIterable, Identifiable {
        case music = "com.apple.Music"
        case spotify = "com.spotify.client"

        var id: Self { self }
        var name: String { self == .music ? "Music" : "Spotify" }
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
    private var player: Player?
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
        guard !running.isEmpty else {
            player = nil
            track = nil
            message = "Play something in Music or Spotify."
            pendingCommand = nil
            return
        }

        let requests = running.filter { (retryAfter[$0.key] ?? .distantPast) <= Date() }
        guard !requests.isEmpty else {
            player = nil
            track = nil
            message = "Allow access in macOS Automation."
            pendingCommand = nil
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
            player = Self.activePlayer(in: tracks, previous: previous, selected: player)
            track = player.flatMap { self.tracks[$0] }
            if track != nil {
                message = nil
            } else {
                message = retryAfter.isEmpty ? "Nothing playing" : "Allow access in macOS Automation."
            }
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
            guard let result = runScript(script) else { return .failure(.unavailable) }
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

    private nonisolated static func runScript(_ script: String, sourceForm: Bool = false) -> String? {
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
        .font(.system(size: 13, weight: .semibold, design: .rounded))
        .onChange(of: text) { _, _ in started = Date() }
        .onChange(of: playing) { _, _ in started = Date() }
        .accessibilityHidden(true)
    }
}

struct IslandWaveform: View {
    @ObservedObject private var meter=LiveMeter.shared
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @AppStorage("IslandMotion") private var motion = true
    private var reduceMotion: Bool { systemReduced || !motion }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !playing || reduceMotion)) { context in
            HStack(spacing: 2) {
                ForEach(0..<5) { index in
                    let phase = context.date.timeIntervalSinceReferenceDate * 9 + Double(index) * 1.8
                    let level = meter.levels.indices.contains(index) ? meter.levels[index] : abs(sin(phase))
                    let height = playing && !reduceMotion ? 4 + 12 * level : (index == 2 ? 10 : 5)
                    Capsule().frame(width: 2, height: height)
                }
            }
            .frame(height: 18)
            .foregroundStyle(IslandColors.accent)
            .accessibilityHidden(true)
        }
    }
}

struct IslandCover: View {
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
                } else {
                    placeholder
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .accessibilityHidden(true)
    }

    private var placeholder: some View {
        ZStack {
            Rectangle().fill(Color(red: 0.26, green: 0.18, blue: 0.15))
            Image(systemName: "music.note").font(.system(size: 12)).foregroundStyle(.tint)
        }
    }
}

struct IslandPlaybackView<Artwork: View>: View {
    @ObservedObject var playback: IslandPlayback
    let interactionChanged: (Bool) -> Void
    @ViewBuilder var artwork: () -> Artwork

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .top, spacing: 10) {
                artwork()
                VStack(alignment: .leading, spacing: 2) {
                    Text(playback.track?.title ?? "Now Playing")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .help(playback.track?.title ?? "Now Playing")
                    Text(playback.track?.artist ?? playback.message ?? "Waiting for playback")
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    if let track = playback.track, track.duration > 0 {
                        IslandPlaybackProgress(elapsed: track.elapsed, duration: track.duration,
                                               seek: { playback.send(.seek($0)) }, interactionChanged: interactionChanged)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let track = playback.track {
                HStack(spacing: 16) {
                    control(.previous, "backward.fill", "Previous track")
                    control(.toggle, track.playing ? "pause.fill" : "play.fill", track.playing ? "Pause" : "Play")
                    control(.next, "forward.fill", "Next track")
                }
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    IslandWaveform(playing: track.playing)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private func control(_ command: IslandPlayback.Command, _ symbol: String, _ label: String) -> some View {
        let primary = command == .toggle
        return Button { playback.send(command) } label: {
            Image(systemName: symbol)
                .font(.system(size: primary ? 21 : 16, weight: .semibold))
                .frame(width: primary ? 38 : 31, height: 38)
                .background(.white.opacity(primary ? 0.15 : 0), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }
}


private struct IslandPlaybackProgress: View {
    let elapsed: Double
    let duration: Double
    let seek: (Double) -> Void
    let interactionChanged: (Bool) -> Void
    @GestureState private var scrub: Double?
    private let knob: CGFloat = 9

    private var displayedTime: Double { scrub ?? min(max(0, elapsed), duration) }

    var body: some View {
        HStack(spacing: 4) {
            Text(timestamp(displayedTime))
            GeometryReader { proxy in
                let travel = max(0, proxy.size.width - knob)
                let offset = travel * (displayedTime / duration)
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.17)).frame(height: 4)
                    Capsule().fill(IslandColors.accent).frame(width: offset + knob / 2, height: 4)
                    Circle().fill(IslandColors.accent).frame(width: knob, height: knob)
                        .scaleEffect(scrub == nil ? 1 : 1.35).offset(x: offset)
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
            .frame(height: 19)
            Text(timestamp(duration))
        }
        .onChange(of: scrub != nil) { _, isScrubbing in interactionChanged(isScrubbing) }
        .onDisappear { if scrub != nil { interactionChanged(false) } }
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(.white.opacity(0.67))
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
