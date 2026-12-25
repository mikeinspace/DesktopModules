import AVFoundation
import Combine
import UserNotifications

/// Radio, mixer and beat box play on in the background, as music does. Game sounds and the bell mix with
/// whatever else is playing and follow the silent switch.
@MainActor
final class PhoneSound {
    static let shared = PhoneSound()
    private var watchers: Set<AnyCancellable> = []

    func start() {
        guard watchers.isEmpty else { return }
        apply(false)
        Publishers.CombineLatest3(RadioTuner.shared.$current, SoundMixer.shared.$playing, BeatBox.shared.$playing)
            .map { station, mixer, beat in station != nil || mixer || beat }
            .removeDuplicates().dropFirst()
            .sink { [weak self] in self?.apply($0) }.store(in: &watchers)
        NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: DispatchQueue.main)
            .sink { note in
                // A call has taken the speaker. Don't leave a card looking as if it still plays.
                guard note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue else { return }
                RadioTuner.shared.turnOff()
                SoundMixer.shared.stop()
                BeatBox.shared.stop()
            }.store(in: &watchers)
    }

    private func apply(_ music: Bool) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(music ? .playback : .ambient)
        if music { try? session.setActive(true) }
    }
}

/// Rings the Kitchen Timer when the app isn't open. While it is, the card rings by itself.
@MainActor
final class TimerAlert: ObservableObject {
    static let shared = TimerAlert()
    private static let id = "kitchen-timer"
    /// True once the owner has turned notifications down.
    @Published private(set) var refused = false
    private var watcher: AnyCancellable?

    func start() {
        guard watcher == nil, !UserDefaults.standard.bool(forKey: "PhoneSkipsAlerts") else { return }
        check()
        watcher = KitchenTimer.shared.$end.removeDuplicates().sink { [weak self] in self?.plan($0) }
    }

    func check() {
        Task { refused = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied }
    }

    private func plan(_ end: Date?) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.id])
        guard let end, end > Date() else { return }
        Task {
            // Asks the first time a timer starts, which is when the reason is plain.
            let allowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            refused = !allowed
            let wait = end.timeIntervalSinceNow
            guard allowed, wait > 0, KitchenTimer.shared.end == end else { return }
            let content = UNMutableNotificationContent()
            content.title = "Kitchen Timer"
            content.body = "Time’s up"
            content.sound = UNNotificationSound(named: UNNotificationSoundName("KitchenTimer.wav"))
            try? await center.add(UNNotificationRequest(identifier: Self.id, content: content,
                                                        trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
        }
    }
}
