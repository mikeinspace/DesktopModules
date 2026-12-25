#if os(macOS)
import AppKit
#endif
import SwiftUI

/// One wind-up timer for the whole app. It rings even when no card is in view.
@MainActor
final class KitchenTimer: ObservableObject {
    static let shared = KitchenTimer()
    static let longest: TimeInterval = 59 * 60
    static let bell = Bundle.main.url(forResource: "KitchenTimer", withExtension: "wav")
        .flatMap { NSSound(contentsOf: $0, byReference: false) }

    /// What the dial shows while it isn't running.
    @Published private(set) var setting: TimeInterval
    @Published private(set) var end: Date?
    @Published private(set) var finished = false
    private var last: TimeInterval
    private var wait: Task<Void, Never>?
    private let defaults: UserDefaults
    private let ring: () -> Void
    private let silence: () -> Void

    init(defaults: UserDefaults = .standard, ring: (() -> Void)? = nil, silence: (() -> Void)? = nil) {
        self.defaults = defaults
        self.ring = ring ?? { Self.bell?.stop(); Self.bell?.play() }
        self.silence = silence ?? { Self.bell?.stop() }
        let saved = defaults.double(forKey: "KitchenTimerSeconds")
        last = saved > 0 ? min(saved, Self.longest) : 600
        setting = last
    }

    var running: Bool { end != nil }

    func remaining(at date: Date) -> TimeInterval {
        guard let end else { return setting }
        return max(0, min(Self.longest, end.timeIntervalSince(date)))
    }

    /// Turning the dial stops the clock until it is let go.
    func wind(to seconds: TimeInterval) {
        cancel()
        setting = min(Self.longest, max(0, seconds))
    }

    /// Moves to the next or previous multiple of five minutes and keeps the clock running if it was.
    func step(_ minutes: Double, at date: Date = Date()) {
        let wasRunning = running
        let shown = remaining(at: date) / 60
        let whole = minutes > 0 ? (shown / 5 + 0.001).rounded(.down) * 5 : (shown / 5 - 0.001).rounded(.up) * 5
        wind(to: max(1, whole + minutes) * 60)
        if wasRunning { start(at: date) }
    }

    func start(at date: Date = Date()) {
        guard setting > 0 else { return }
        cancel()
        last = setting
        defaults.set(last, forKey: "KitchenTimerSeconds")
        let end = date.addingTimeInterval(setting)
        self.end = end
        wait = Task { [weak self] in
            while !Task.isCancelled {
                let left = end.timeIntervalSinceNow
                if left <= 0 { break }
                // Wake now and then, so a Mac that slept through the end still rings promptly.
                try? await Task.sleep(for: .seconds(min(left, 20)))
            }
            guard !Task.isCancelled else { return }
            self?.tick(at: Date())
        }
    }

    func stop(at date: Date = Date()) {
        let left = remaining(at: date)
        cancel()
        setting = left
    }

    /// Winds back to the length it was last started with.
    func reset() {
        cancel()
        setting = last
    }

    func tick(at date: Date) {
        guard let end, date >= end else { return }
        cancel()
        setting = 0
        finished = true
        // A notification has already rung on an iPhone that was doing something else when the time ran out.
        if !Platform.touch || date.timeIntervalSince(end) < 5 { ring() }
    }

    private func cancel() {
        wait?.cancel()
        wait = nil
        if end != nil { end = nil }
        if finished {
            finished = false
            silence()
        }
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let whole = Int(seconds.rounded(.up))
        return "\(whole / 60):" + String(format: "%02d", whole % 60)
    }
}

struct KitchenTimerCard: View {
    /// Changes every second, which moves the dial.
    let now: Date
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var timer = KitchenTimer.shared
    @State private var grabbed: Double?
    @State private var wound: Double = 0
    @State private var turned = false
    private let cream = CardArtwork.color(0xfff3e2)

    var body: some View {
        let left: TimeInterval = timer.remaining(at: max(now, Date()))
        GeometryReader { proxy in
            let side: CGFloat = min(proxy.size.height, proxy.size.width * 0.5)
            HStack(spacing: 9) {
                dial(left).frame(width: side, height: side)
                controls(left)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    private func dial(_ left: TimeInterval) -> some View {
        GeometryReader { proxy in
            TimerDial(minutes: left / 60)
                .contentShape(Circle())
                .gesture(DragGesture(minimumDistance: 1).onChanged { event in
                    let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    let angle = Self.angle(event.location, center)
                    guard let previous = grabbed else {
                        interaction(true)
                        wound = left
                        grabbed = Self.angle(event.startLocation, center)
                        return
                    }
                    // Clockwise winds it up. The dial turns with the pointer, six degrees a minute.
                    let turn = (angle - previous + 540).truncatingRemainder(dividingBy: 360) - 180
                    grabbed = angle
                    turned = true
                    wound = min(KitchenTimer.longest, max(0, wound + turn * 10))
                    timer.wind(to: (wound / 60).rounded() * 60)
                }.onEnded { _ in
                    grabbed = nil
                    // A click that never turned the dial leaves a running clock alone.
                    if turned { timer.start() }
                    turned = false
                    interaction(false)
                })
                .dragArea()
        }
        .help("Turn the dial clockwise and let go to start")
        .keyAdjustable { timer.step(Double($0) * 5) }
        .accessibilityElement()
        .accessibilityLabel("Timer dial")
        .accessibilityValue(KitchenTimer.clock(left))
        .accessibilityAdjustableAction { timer.step($0 == .increment ? 5 : -5) }
    }

    private static func angle(_ point: CGPoint, _ center: CGPoint) -> Double {
        atan2(Double(point.y - center.y), Double(point.x - center.x)) * 180 / .pi
    }

    private func controls(_ left: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: Platform.touch ? 2 : 5) {
            Text(KitchenTimer.clock(left)).font(.system(size: 27, weight: .bold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityHidden(true)
            Text(timer.finished ? "Time’s up" : timer.running ? "Winding down" : "Turn the dial")
                .font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            HStack(spacing: 4) {
                stepButton("−5", "Five minutes less", -5)
                stepButton("+5", "Five minutes more", 5)
            }
            Button(action: act) {
                Text(timer.running ? "Stop" : timer.setting > 0 ? "Start" : "Reset").font(.system(size: 11, weight: .bold))
                    .frame(maxWidth: .infinity, minHeight: Platform.touch ? 25 : 21)
                    .foregroundStyle(CardArtwork.color(0x8a1f13))
                    .background(cream, in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .buttonStyle(.card)
        .foregroundStyle(cream)
    }

    private func act() {
        if timer.running {
            timer.stop()
        } else if timer.setting > 0 {
            timer.start()
        } else {
            timer.reset()
        }
    }

    private func stepButton(_ title: String, _ label: String, _ minutes: Double) -> some View {
        Button { timer.step(minutes) } label: {
            Text(title).font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, minHeight: Platform.touch ? 24 : 20)
                .background(CardArtwork.color(0x7c1b11), in: RoundedRectangle(cornerRadius: 6))
        }
        .help(label).accessibilityLabel(label)
    }
}

private struct TimerDial: View {
    let minutes: Double

    var body: some View {
        Canvas { context, size in
            let unit: CGFloat = min(size.width, size.height) / 216
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: unit, y: unit)
            func disc(_ radius: CGFloat, y: CGFloat = 0) -> Path {
                Path(ellipseIn: CGRect(x: -radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
            let ink = CardArtwork.color(0x5b1a12)
            context.fill(disc(102, y: 4), with: .color(.black.opacity(0.25)))
            let steel = Gradient(colors: [.white, CardArtwork.color(0x9aa1a6), CardArtwork.color(0xe8ebed)])
            context.fill(disc(102), with: .linearGradient(steel, startPoint: CGPoint(x: 0, y: -102), endPoint: CGPoint(x: 0, y: 102)))
            context.fill(disc(95), with: .color(CardArtwork.color(0xfff3e2)))

            var face = context
            face.rotate(by: .degrees(minutes * 6))
            // The numbers run anticlockwise, so winding clockwise brings more minutes to the pointer.
            for minute in 0..<60 {
                var mark = face
                mark.rotate(by: .degrees(Double(-minute * 6)))
                let major = minute.isMultiple(of: 5)
                mark.fill(Path(CGRect(x: major ? -1.75 : -1, y: -91, width: major ? 3.5 : 2, height: major ? 14 : 8)), with: .color(ink))
                if minute.isMultiple(of: 10) {
                    let number = Text("\(minute)").font(.system(size: 23, weight: .bold)).foregroundStyle(ink)
                    mark.draw(number, at: CGPoint(x: 0, y: -63))
                }
            }
            let rim = GraphicsContext.Shading.color(CardArtwork.color(0xc4b293))
            face.fill(disc(41), with: .color(CardArtwork.color(0xeadfc9)))
            face.stroke(disc(41), with: rim, lineWidth: 2)
            let grip = Path(roundedRect: CGRect(x: -10, y: -38, width: 20, height: 76), cornerRadius: 10)
            face.fill(grip, with: .color(CardArtwork.color(0xfffdf8)))
            face.stroke(grip, with: rim, lineWidth: 2)
            face.fill(Path(roundedRect: CGRect(x: -2.5, y: -33, width: 5, height: 20), cornerRadius: 2.5),
                      with: .color(CardArtwork.color(0xd9432f)))

            var pointer = Path()
            pointer.addLines([CGPoint(x: -10, y: -106), CGPoint(x: 10, y: -106), CGPoint(x: 0, y: -86)])
            pointer.closeSubpath()
            context.fill(pointer, with: .color(CardArtwork.color(0x22201e)))
            context.stroke(pointer, with: .color(CardArtwork.color(0xfff3e2)), lineWidth: 2)
        }
    }
}
