import AppKit
import CoreAudio

struct PlaybackSource: Identifiable, Equatable {
    let id: String
    let name: String
    let pid: pid_t
    @MainActor func openApplication() async throws {
        // A browser can replace its process between the last audio poll and the click.
        let workspace = NSWorkspace.shared
        guard let url = app?.bundleURL ?? workspace.urlForApplication(withBundleIdentifier: id) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.createsNewApplicationInstance = false
        let opened = try await workspace.openApplication(at: url, configuration: configuration)
        if opened.isHidden { opened.unhide() }
        if !opened.isActive { opened.activate(options: []) }
    }

    var app: NSRunningApplication? {
        guard let app = NSRunningApplication(processIdentifier: pid), app.bundleIdentifier == id else { return nil }
        return app
    }
}

// An output client can be a browser helper, rather than the GUI app that owns it.
enum SystemOutput {
    struct Client {
        let pid: pid_t
        let bundleID: String?
    }

    static func clients() -> [Client] {
        guard #available(macOS 14.2, *) else { return [] }
        var list = address(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr, size > 0 else { return [] }
        let stride = MemoryLayout<AudioObjectID>.stride
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / stride)
        let status = ids.withUnsafeMutableBytes {
            AudioObjectGetPropertyData(system, &list, 0, nil, &size, $0.baseAddress!)
        }
        guard status == noErr else { return [] }
        return ids.prefix(Int(size)/stride).compactMap { id in
            var running: UInt32 = 0
            var pid: pid_t = 0
            guard read(id, kAudioProcessPropertyIsRunningOutput, &running), running != 0,
                  read(id, kAudioProcessPropertyPID, &pid), pid > 0, pid != getpid() else { return nil }
            var value: Unmanaged<CFString>?
            let bundle = read(id, kAudioProcessPropertyBundleID, &value) ? value?.takeRetainedValue() as String? : nil
            return Client(pid: pid, bundleID: bundle)
        }
    }

    private static func address(_ key: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        .init(mSelector: key, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    private static func read<T>(_ id: AudioObjectID, _ key: AudioObjectPropertySelector, _ value: inout T) -> Bool {
        var property = address(key)
        var size = UInt32(MemoryLayout<T>.size)
        return withUnsafeMutableBytes(of: &value) {
            AudioObjectGetPropertyData(id, &property, 0, nil, &size, $0.baseAddress!) == noErr
        }
    }

    @MainActor static func sources(_ clients: [Client]) -> [PlaybackSource] {
        guard !clients.isEmpty else { return [] }
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.processIdentifier != getpid()
        }
        var result: [String: PlaybackSource] = [:]
        for client in clients {
            let process = NSRunningApplication(processIdentifier: client.pid)
            let bundle = client.bundleID ?? process?.bundleIdentifier ?? ""
            let owner = apps.first { $0.processIdentifier == client.pid }
                ?? apps.first { $0.bundleIdentifier == bundle }
                ?? apps.first { app in
                    guard let id = app.bundleIdentifier, let path = app.bundleURL?.path else { return false }
                    return bundle.hasPrefix(id + ".") || process?.executableURL?.path.hasPrefix(path + "/") == true
                }
            guard let app = owner, let id = app.bundleIdentifier, let name = app.localizedName,
                  !["com.apple.finder","com.apple.systempreferences","com.apple.Siri"].contains(id) else { continue }
            result[id] = PlaybackSource(id: id, name: name, pid: app.processIdentifier)
        }
        return result.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

// One-second polling. Short system sounds should not displace a track or wake the Island.
struct SustainedOutput {
    private var started: [String: Date] = [:]
    private var lastPoll: Date?
    mutating func update(_ sources: [PlaybackSource], now: Date) -> [PlaybackSource] {
        if let lastPoll, now.timeIntervalSince(lastPoll) > 2.5 { started.removeAll() }
        lastPoll = now
        let ids = Set(sources.map(\.id))
        started = started.filter { ids.contains($0.key) }
        return sources.filter { source in
            if started[source.id] == nil { started[source.id] = now }
            return now.timeIntervalSince(started[source.id]!) >= 1.5
        }
    }
}

enum BrowserMedia {
    static let safari = "com.apple.Safari"
    static let chrome = "com.google.Chrome"
    static func youtubeTitle(url: String, title: String) -> String? {
        guard let address = URL(string: url), address.scheme == "https",
              let host = address.host?.lowercased(), host == "youtube.com" || host.hasSuffix(".youtube.com"),
              address.path == "/watch" || address.path.hasPrefix("/shorts/") || address.path.hasPrefix("/live/") else { return nil }
        let name = title.replacingOccurrences(of: #"^\(\d+\)\s*|\s+- YouTube$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name == "YouTube" ? nil : String(name.prefix(240))
    }

    // Only the front tab, only when explicitly enabled. Never execute page scripts.
    static func title(for id: String) async -> String? {
        guard id == safari || id == chrome else { return nil }
        let tab = id == safari ? "current tab" : "active tab"
        let label = id == safari ? "name" : "title"
        let script = """
        if application id "\(id)" is not running then return ""
        tell application id "\(id)"
            with timeout of 2 seconds
                if (count windows) is 0 then return ""
                set currentPage to \(tab) of front window
                set pageURL to URL of currentPage
                if pageURL does not contain "youtube.com/" then return ""
                return pageURL & (character id 31) & (\(label) of currentPage)
            end timeout
        end tell
        """
        return await Task.detached(priority: .utility) {
            guard let result = IslandPlayback.runScript(script) else { return nil }
            let fields = result.components(separatedBy: "\u{1f}")
            guard fields.count == 2 else { return nil }
            return youtubeTitle(url: fields[0], title: fields[1])
        }.value
    }
}
