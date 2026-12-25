import AppKit

/// The date and time in a full-screen module's top-right corner, where the hidden menu bar has its clock.
/// It follows the menu bar clock's own settings and only runs while it is on screen.
final class FullScreenClock: NSTextField {
    struct Style: Equatable {
        var date = true
        var weekday = true
        var dayPeriod = true
        var seconds = false

        /// The choices in System Settings, Control Center, Clock Options.
        static var system: Style {
            let saved = UserDefaults(suiteName: "com.apple.menuextra.clock")
            func on(_ key: String, _ fallback: Bool) -> Bool { saved?.object(forKey: key) as? Bool ?? fallback }
            // 0 shows the date when there is room, 1 always and 2 never.
            return Style(date: saved?.integer(forKey: "ShowDate") != 2, weekday: on("ShowDayOfWeek", true),
                         dayPeriod: on("ShowAMPM", true), seconds: on("ShowSeconds", false))
        }
    }

    /// Called when the text needs a different width.
    var onResize: (() -> Void)?
    private var timer: Timer?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    var isRunning = false {
        didSet {
            guard oldValue != isRunning else { return }
            isHidden = !isRunning
            if isRunning { start() } else { stop() }
        }
    }

    convenience init() {
        self.init(labelWithString: "")
        isHidden = true
        alignment = .right
        setContentCompressionResistancePriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .horizontal)
    }

    /// Clicks go to the strip below, so a double-click leaves full screen as on the rest of the header.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    static func text(_ date: Date, style: Style, locale: Locale = .autoupdatingCurrent, timeZone: TimeZone = .autoupdatingCurrent) -> String {
        func format(_ template: String) -> String {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = timeZone
            formatter.setLocalizedDateFormatFromTemplate(template)
            return formatter.string(from: date)
        }
        // The menu bar leaves out the comma after the weekday.
        let day = (style.weekday ? "EEE" : "") + (style.date ? "MMMd" : "")
        let time = format((style.dayPeriod ? "j" : "J") + "mm" + (style.seconds ? "ss" : ""))
        return day.isEmpty ? time : format(day).replacingOccurrences(of: ",", with: "") + "  " + time
    }

    private func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        for (center, name) in [(workspace, NSWorkspace.didWakeNotification), (.default, .NSSystemClockDidChange),
                               (.default, .NSSystemTimeZoneDidChange), (.default, NSLocale.currentLocaleDidChangeNotification)] {
            let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            observers.append((center, observer))
        }
        tick()
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        for (center, observer) in observers { center.removeObserver(observer) }
        observers = []
    }

    /// Shows the current time and waits for the next minute, or second.
    private func tick() {
        guard isRunning else { return }
        let style = Style.system, now = Date()
        let next = Self.text(now, style: style)
        if stringValue != next {
            let width = intrinsicContentSize.width
            stringValue = next
            if intrinsicContentSize.width != width { onResize?() }
        }
        let step: TimeInterval = style.seconds ? 1 : 60
        let seconds = now.timeIntervalSinceReferenceDate
        timer?.invalidate()
        let timer = Timer(fire: Date(timeIntervalSinceReferenceDate: (seconds / step).rounded(.down) * step + step + 0.01),
                          interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
