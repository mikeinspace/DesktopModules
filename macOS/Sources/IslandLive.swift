import AppKit
import CoreAudio
import CoreMedia
import ScreenCaptureKit
import SwiftUI

struct Scoreboard: Decodable {
    struct Game: Decodable {
        struct Competition: Decodable {
            struct Side: Decodable {
                struct Team: Decodable { let abbreviation: String }
                let team: Team
                let score: String?
            }
            let competitors: [Side]
        }
        struct Status: Decodable {
            struct Detail: Decodable {
                let state: String
                let shortDetail: String?
            }
            let type: Detail
        }
        let status: Status
        let competitions: [Competition]
    }
    let events: [Game]
    func line(team: String) -> String? {
        for game in events where game.status.type.state == "in" {
            guard let sides = game.competitions.first?.competitors, sides.count == 2,
                sides.contains(where: { $0.team.abbreviation.uppercased() == team.uppercased() })
            else { continue }
            return sides.map { $0.team.abbreviation + " " + ($0.score ?? "–") }.joined(separator: "  ·  ")
        }
        return nil
    }
}

private enum DeviceLevels {
    static func get<T>(
        _ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope,
        _ initial: T, _ element: UInt32 = 0
    ) -> T? {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        var size = UInt32(MemoryLayout<T>.size)
        var result = initial
        let status = withUnsafeMutableBytes(of: &result) {
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0.baseAddress!)
        }
        return status == noErr ? result : nil
    }
    static func setVolume(_ target: Double) {
        guard let id = get(AudioObjectID(kAudioObjectSystemObject),kAudioHardwarePropertyDefaultOutputDevice,
                           kAudioObjectPropertyScopeGlobal,AudioDeviceID(0)) else { return }
        var address = AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyVolumeScalar,
            mScope:kAudioDevicePropertyScopeOutput,mElement:0)
        var value = Float32(min(1,max(0,target)))
        var writable = DarwinBoolean(false)
        if AudioObjectIsPropertySettable(id,&address,&writable) == noErr && writable.boolValue {
            AudioObjectSetPropertyData(id,&address,0,nil,UInt32(MemoryLayout<Float32>.size),&value)
        }
    }

    static func volume() -> Double? {
        guard
            let id = get(
                AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice,
                kAudioObjectPropertyScopeGlobal, AudioDeviceID(0))
        else { return nil }
        let scope = kAudioDevicePropertyScopeOutput
        if get(id, kAudioDevicePropertyMute, scope, UInt32(0)) == 1 { return 0 }
        for channel: UInt32 in [0, 1] {
            if let n = get(id, kAudioDevicePropertyVolumeScalar, scope, Float32(0), channel) { return Double(n) }
        }
        return nil
    }
    // Optional read-only API. Some external displays do not expose brightness.
    typealias ReadBrightness = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    static let reader: ReadBrightness? = {
        guard
            let handle = dlopen(
                "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
            let symbol = dlsym(handle, "DisplayServicesGetBrightness")
        else { return nil }
        return unsafeBitCast(symbol, to: ReadBrightness.self)
    }()
    static func brightness() -> Double? {
        var value: Float = 0
        guard let reader, reader(CGMainDisplayID(), &value) == 0, value.isFinite, (0...1).contains(value) else {
            return nil
        }
        return Double(value)
    }
}

final class LiveMeter: NSObject, ObservableObject, SCStreamOutput, SCStreamDelegate {
    static let shared = LiveMeter()
    private(set) var bandsUpdatedAt: TimeInterval = 0
    @Published private(set) var status = ""
    @Published private(set) var bands: [Double] = []
    @Published private(set) var trace: [Double] = []
    private let analyzer = AudioAnalyzer()
    private var generation = 0
    private var stream: SCStream?
    private var requested = false
    @Published private(set) var needsAccess = false
    private let hasAccess: () -> Bool

    init(hasAccess: @escaping () -> Bool = CGPreflightScreenCaptureAccess) {
        self.hasAccess = hasAccess
        super.init()
    }

    // Only the explicit Settings button may request recording permission.
    @MainActor func requestAccess() {
        if !hasAccess() { _ = CGRequestScreenCaptureAccess() }
        refreshAccess()
    }

    @MainActor func refreshAccess() {
        let denied = !hasAccess()
        guard denied != needsAccess else { return }
        needsAccess = denied
        if requested {
            setActive(false)
            setActive(true)
        }
    }

    private var lastSound: TimeInterval?
    @MainActor var silent: Bool {
        guard stream != nil else { return false }
        guard let lastSound else { return true }
        return ProcessInfo.processInfo.systemUptime - lastSound > 3
    }
    private let queue = DispatchQueue(label: "local.desktopmodules.levels")
    private var last: TimeInterval = 0

    @MainActor func setActive(_ active: Bool) {
        guard requested != active else { return }
        requested = active
        generation += 1
        let token = generation
        status = ""
        if !active {
            lastSound = nil
            bands = []
            trace = []
            let old = stream
            stream = nil
            old?.stopCapture(completionHandler: nil)
            return
        }
        // Enumerating displays can prompt even before a stream is started.
        needsAccess = !hasAccess()
        guard !needsAccess else { return }
        Task { @MainActor in
            guard requested, token == generation else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                guard requested, token == generation, let display = content.displays.first else { return }
                let filter = SCContentFilter(display: display, excludingWindows: [])
                let configuration = SCStreamConfiguration()
                configuration.capturesAudio = true
                configuration.channelCount = 1
                configuration.sampleRate = 48000
                configuration.excludesCurrentProcessAudio = true
                configuration.width = 2
                configuration.height = 2
                configuration.minimumFrameInterval = CMTime(value: 1, timescale: 1)
                let capture = SCStream(filter: filter, configuration: configuration, delegate: self)
                try capture.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
                stream = capture
                try await capture.startCapture()
                guard token == generation else {
                    // Turned off while starting: the earlier stop came too soon to count.
                    capture.stopCapture(completionHandler: nil)
                    return
                }
                status = "Measuring audio levels"
            } catch {
                guard token == generation else { return }
                stream = nil
                status = "Audio unavailable. Check Screen & System Audio Recording access."
            }
        }
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            if self.stream === stream {
                self.stream = nil
                self.bands = []
                self.trace = []
                self.status = "Audio capture stopped"
            }
        }
    }
    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        let now = ProcessInfo.processInfo.systemUptime
        guard type == .audio, now - last > 0.05, let block = CMSampleBufferGetDataBuffer(buffer),
            let format = CMSampleBufferGetFormatDescription(buffer),
            let formatInfo = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee,
            formatInfo.mBitsPerChannel == 32, formatInfo.mFormatFlags & kAudioFormatFlagIsFloat != 0
        else { return }
        last = now
        let n = min(4096, CMBlockBufferGetDataLength(block) / 4)
        guard n > 0 else { return }
        var samples = [Float](repeating: 0, count: n)
        let code = samples.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: n * 4, destination: $0.baseAddress!)
        }
        guard code == 0 else { return }
        let rms = sqrt(Double(samples.reduce(Float(0)) { $0 + $1 * $1 }) / Double(n))
        guard rms.isFinite else { return }
        let spectrum = analyzer.bands(samples, rate: formatInfo.mSampleRate)
        let waveform = AudioAnalyzer.trace(samples)
        DispatchQueue.main.async {
            guard self.stream === stream else { return }
            if rms > 0.0001 { self.lastSound = now }
            self.bandsUpdatedAt = now
            self.bands = spectrum
            self.trace = waveform
        }
    }
}

struct LiveNotice: Equatable {
    let icon: String
    let text: String
    var level: Double? = nil
    var expires = Date().addingTimeInterval(3)
    var meeting: URL? = nil
}

@MainActor final class IslandLive: ObservableObject {
    static let shared = IslandLive()
    @Published var notice: LiveNotice?
    @Published var progress: Double?
    @Published var sportsStatus = "No live game"
    private var lastVolume: Double?
    private var lastLight: Double?
    private var charging: Bool?
    private var lastPods: String?
    private var score: String?
    private var lastSports = Date.distantPast
    private var lastPower = Date.distantPast
    private var lastBluetooth = Date.distantPast
    private var sportsKey = ""
    private var lastAgenda = ""
    private var lastGlance = Date.distantPast
    private var transferID = 0
    private var downloadNames: Set<String>?
    private var lastDownloadScan = Date.distantPast
    private var scanning = false

    private func checkDownloads(_ now:Date) {
        guard UserDefaults.standard.bool(forKey:"DownloadNotices") else { downloadNames = nil; return }
        guard !scanning, now.timeIntervalSince(lastDownloadScan) >= 6 else { return }
        lastDownloadScan = now
        scanning = true
        Task {
            defer { scanning = false }
            let names = await Task.detached(priority:.utility) {
                try? FileManager.default.contentsOfDirectory(at:.downloadsDirectory,includingPropertiesForKeys:nil,
                    options:[.skipsHiddenFiles]).map(\.lastPathComponent)
            }.value
            guard let names, UserDefaults.standard.bool(forKey:"DownloadNotices") else { return }
            let current = Set(names)
            defer { downloadNames = current }
            guard let old = downloadNames, notice == nil else { return }
            let added = current.subtracting(old)
            let pending = added.filter { ["part","crdownload","download"].contains(($0 as NSString).pathExtension.lowercased()) }
            if let name = added.subtracting(pending).sorted().first {
                notice = LiveNotice(icon:"arrow.down.circle.fill",text:added.count == 1 ? name : "New items in Downloads")
            } else if !pending.isEmpty {
                notice = LiveNotice(icon:"arrow.down.circle",text:"Download started")
            }
        }
    }

    func transfer(_ fraction: Double?) {
        transferID += 1
        let id = transferID
        if let fraction {
            progress = fraction
        } else {
            progress = 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                if self.transferID == id { self.progress = nil }
            }
        }
    }
    func update(now: Date, playing: Bool, showingAudio: Bool) {
        let d = UserDefaults.standard
        if let notice, notice.expires <= now { self.notice = nil }
        checkDownloads(now)
        LiveMeter.shared.setActive(
            ((playing && d.bool(forKey: "LiveBars")) || (showingAudio && notice == nil))
                && d.bool(forKey: "IslandMotion") && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        if d.bool(forKey: "ShowLevels") {
            let volume = DeviceLevels.volume()
            let light = DeviceLevels.brightness()
            if let volume, let lastVolume, abs(volume - lastVolume) > 0.001 {
                notice = LiveNotice(
                    icon: volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", text: "Volume", level: volume
                )
            }
            if let light, let lastLight, abs(light - lastLight) > 0.01 {
                notice = LiveNotice(icon: "sun.max.fill", text: "Brightness", level: light)
            }
            lastVolume = volume
            lastLight = light
        } else {
            lastLight = nil
            lastVolume = nil
        }
        if d.bool(forKey: "ShowPower"), now.timeIntervalSince(lastPower) > 3 {
            lastPower = now
            if let battery = IslandBattery.internalBattery() {
                if charging == false && battery.charging {
                    notice = LiveNotice(icon: "bolt.fill", text: "Charging", level: Double(battery.percent) / 100)
                }
                charging = battery.charging
            }
        }
        if d.bool(forKey: "ShowAirPods"), now.timeIntervalSince(lastBluetooth) > 25 {
            lastBluetooth = now
            Task {
                let result = await Task.detached(priority: .utility) { Self.podSummary() }.value
                if let result, lastPods != result, d.bool(forKey: "ShowAirPods") {
                    notice = LiveNotice(icon: "airpodspro", text: result)
                }
                lastPods = result
            }
        }
        if d.bool(forKey: "ShowAgenda") {
            Agenda.shared.refresh(false, force: false)
            if let event = Agenda.shared.events.first(where: {
                !$0.isAllDay && $0.startDate > now && $0.startDate.timeIntervalSince(now) <= 900
            }) {
                let minutes = Int(ceil(event.startDate.timeIntervalSince(now) / 60))
                let key = (event.eventIdentifier ?? event.title ?? "") + String(minutes)
                if key != lastAgenda && notice == nil {
                    lastAgenda = key
                    notice = LiveNotice(
                        icon: "calendar", text: "\(minutes)m · " + (event.title ?? "Next event"),
                        expires: now.addingTimeInterval(7),meeting:Agenda.meeting(event))
                }
            }
        }
        if d.bool(forKey: "ShowSports") {
            let league = d.string(forKey: "TeamLeague") ?? "hockey/nhl"
            let team = (d.string(forKey: "TeamCode") ?? "TOR").trimmingCharacters(in: .whitespacesAndNewlines)
            let key = league + team
            if key != sportsKey || now.timeIntervalSince(lastSports) >= 60 {
                if key != sportsKey { score = nil }
                sportsKey = key
                lastSports = now
                Task {
                    guard
                        let url = URL(string: "https://site.api.espn.com/apis/site/v2/sports/\(league)/scoreboard")
                    else { return }
                    do {
                        let board = try JSONDecoder().decode(Scoreboard.self, from: await StudioFeed.read(url))
                        guard key == sportsKey else { return }
                        score = board.line(team: team)
                        sportsStatus = score ?? "No live game for " + team
                    } catch {
                        guard key == sportsKey else { return }
                        score = nil
                        sportsStatus = "Scoreboard unavailable"
                    }
                }
            }
            if let score, now.timeIntervalSince(lastGlance) > 24, notice == nil {
                lastGlance = now
                notice = LiveNotice(icon: "sportscourt", text: score, expires: now.addingTimeInterval(6))
            }
        }
    }
    nonisolated static func podSummary() -> String? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json", "-timeout", "8"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return try parsePods(data)
        } catch { return nil }
    }
    nonisolated static func parsePods(_ data: Data) throws -> String? {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let entries = obj["SPBluetoothDataType"] as? [[String: Any]]
        else { return nil }
        for item in entries {
            for device in item["device_connected"] as? [[String: Any]] ?? [] {
                for (name, raw) in device {
                    guard let values = raw as? [String: Any],
                        name.localizedCaseInsensitiveContains("AirPods")
                            || (values["device_minorType"] as? String)?.localizedCaseInsensitiveContains("AirPods")
                                == true
                    else { continue }
                    let levels = ["left", "right", "case", "main"].compactMap { key -> String? in
                        guard let text = values["device_batteryLevel" + key.capitalized] as? String else {
                            return nil
                        }
                        return String(key.prefix(1)).uppercased() + text
                    }
                    return levels.isEmpty ? "AirPods connected" : levels.joined(separator: "  ")
                }
            }
        }
        return nil
    }
}

struct NoticeView: View {
    let notice: LiveNotice
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: notice.icon).foregroundStyle(.tint)
                .symbolEffect(.pulse, options: .repeating, isActive: (notice.icon == "bolt.fill" || notice.icon == "airpodspro") && !reduced)
            if let level = notice.level {
                if notice.text == "Volume" {
                    ProgressView(value:level).progressViewStyle(.linear).frame(width:84,height:24)
                        .contentShape(Rectangle())
                        .highPriorityGesture(DragGesture(minimumDistance:3).onChanged { gesture in
                            DeviceLevels.setVolume(gesture.location.x / 84)
                        }).help("Drag to adjust output volume on supported devices")
                } else {
                    ProgressView(value: max(0, min(1, level))).progressViewStyle(.linear).frame(width: 84)
                }
                Text(level, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            } else {
                Text(notice.text).lineLimit(1).minimumScaleFactor(0.78)
            }
        }.padding(.horizontal, 16).help(notice.text)
    }
}
