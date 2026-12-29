import AppKit

/// Preview releases are not signed with a publisher identity. Only find them
/// and open the known repository's release page in the user's browser.
struct PreviewVersion: Comparable, CustomStringConvertible {
    let components: [Int]
    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == 3, numbers.allSatisfy({ $0 >= 0 && $0 <= 999_999 }),
              numbers.map(String.init).joined(separator: ".") == text else { return nil }
        components = numbers
    }
    var description: String { components.map(String.init).joined(separator: ".") }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.components.lexicographicallyPrecedes(rhs.components) }
}

struct PreviewUpdate: Equatable {
    let version: PreviewVersion
    let page: URL
    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let state: String; let size: Int64 }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }
    static func newest(in data: Data, installed: PreviewVersion) throws -> PreviewUpdate? {
        try JSONDecoder().decode([Release].self, from: data).compactMap { release -> PreviewUpdate? in
            guard !release.draft, release.prerelease,
                  release.tag_name.hasPrefix("preview-") else { return nil }
            let versions = release.tag_name.dropFirst("preview-".count).components(separatedBy: "-win-")
            guard versions.count == 2, let mac = PreviewVersion(versions[0]), PreviewVersion(versions[1]) != nil,
                  mac > installed,
                  release.assets.contains(where: { $0.name == "Desktop-Modules-macOS.dmg" && $0.state == "uploaded" && $0.size > 0 }) else { return nil }
            // Never use a URL from a release body, asset URL, or response field.
            let page = URL(string: "https://github.com/mikeinspace/DesktopModules/releases/tag/\(release.tag_name)")!
            return PreviewUpdate(version: mac, page: page)
        }.max { $0.version < $1.version }
    }
}

@MainActor
final class PreviewUpdateChecker {
    static let automaticKey = "PreviewAutomaticUpdateChecks"
    private static let lastOffer = "PreviewLastOfferedVersion"
    private static let lastCheck = "PreviewLastUpdateCheck"
    private var timer: Timer?
    private var running = false
    private var task: Task<Void, Never>?
    var automatic: Bool {
        get { UserDefaults.standard.object(forKey: Self.automaticKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.automaticKey) }
    }
    func start() {
        // At most one automatic request a day, even if the app restarts.
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.check(manual: false) }
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(12))
            self?.check(manual: false)
        }
    }
    /// At most once a day. A last check in the future was saved while the clock was wrong, so it doesn't count.
    nonisolated static func isDue(_ last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return !(0..<86400).contains(now.timeIntervalSince(last))
    }
    func stop() { timer?.invalidate(); timer = nil; task?.cancel() }
    func check(manual: Bool) {
        guard !running else { if manual { inform("Checking for updates…", "A check is already in progress.") }; return }
        let defaults = UserDefaults.standard
        if !manual {
            guard automatic, Self.isDue(defaults.object(forKey: Self.lastCheck) as? Date, now: Date()) else { return }
        }
        guard let text = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let installed = PreviewVersion(text) else { return }
        running = true
        defaults.set(Date(), forKey: Self.lastCheck)
        task = Task {
            defer { running = false }
            do {
                let config = URLSessionConfiguration.ephemeral
                config.timeoutIntervalForRequest = 15
                config.timeoutIntervalForResource = 25
                config.httpShouldSetCookies = false
                let session = URLSession(configuration: config)
                defer { session.finishTasksAndInvalidate() }
                var request = URLRequest(url: URL(string: "https://api.github.com/repos/mikeinspace/DesktopModules/releases?per_page=50")!)
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("DesktopModules/\(installed)", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      http.url?.scheme == "https", http.url?.host == "api.github.com",
                      data.count <= 8_000_000 else { throw URLError(.badServerResponse) }
                let found = try PreviewUpdate.newest(in: data, installed: installed)
                guard !Task.isCancelled, manual || automatic else { return }
                if let update = found {
                    guard manual || defaults.string(forKey: Self.lastOffer) != update.version.description else { return }
                    let alert = Self.notice("Desktop Modules \(update.version) is available",
                                            "You’re using \(installed). This preview requires a manual installation. Open the official GitHub release to review and download it.",
                                            buttons: ["View Release…", "Later"])
                    NSApp.activate()
                    let answer = alert.runModal()
                    // Quitting closes the notice unanswered. Leave the offer unsaved then, so it's made again.
                    guard answer != .abort else { return }
                    defaults.set(update.version.description, forKey: Self.lastOffer)
                    if answer == .alertFirstButtonReturn { NSWorkspace.shared.open(update.page) }
                } else if manual { inform("You’re up to date", "Desktop Modules \(installed) is the newest available Mac preview.") }
            } catch {
                if manual && !Task.isCancelled { inform("Couldn’t check for updates", "Try again later or visit the Desktop Modules releases page on GitHub.") }
            }
        }
    }
    private func inform(_ title: String, _ message: String) {
        let alert = Self.notice(title, message, buttons: ["OK"])
        NSApp.activate()
        alert.runModal()
    }
    /// The daily check can open a notice while nobody is at the Mac. By default an open alert makes macOS
    /// ignore a request to quit, which would hold up a restart or an installation until someone answers it.
    private static func notice(_ title: String, _ message: String, buttons: [String]) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        for button in buttons { alert.addButton(withTitle: button) }
        alert.window.preventsApplicationTerminationWhenModal = false
        return alert
    }
    /// Asks the app to quit while a notice is open, with the event a restart or an installer sends. Calling
    /// `terminate` here would prove nothing, because an open alert only holds up the event. The stand-in
    /// delegate records the request and refuses it, so the test carries on.
    static func checkQuitDuringNotice() {
        final class Quitting: NSObject, NSApplicationDelegate {
            var requests = 0
            func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
                requests += 1
                return .terminateCancel
            }
        }
        let quitting = Quitting()
        let previous = NSApp.delegate
        NSApp.delegate = quitting
        defer { NSApp.delegate = previous }
        // The app answers quit events only once it has finished launching.
        NSApp.finishLaunching()
        let quit = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEQuitApplication),
                                          targetDescriptor: .currentProcess(), returnID: AEReturnID(kAutoGenerateReturnID),
                                          transactionID: AETransactionID(kAnyTransactionID))
        let alert = notice("Test Notice", "This closes by itself.", buttons: ["View Release…", "Later"])
        var wasOpen = false
        let timer = Timer(timeInterval: 0.2, repeats: false) { _ in
            MainActor.assumeIsolated {
                wasOpen = NSApp.modalWindow === alert.window
                _ = try? quit.sendEvent(options: [.waitForReply, .neverInteract], timeout: 5)
                NSApp.abortModal()
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
        alert.runModal()
        alert.window.orderOut(nil)
        precondition(wasOpen && quitting.requests == 1)
    }
}
