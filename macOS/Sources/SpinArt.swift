import AppKit
import SwiftUI

/// Paint on spinning paper. Each drip is thrown outward and falls behind the paper as it goes.
struct SpinPaint {
    struct Drip {
        var x: Double, y: Double
        var vx: Double, vy: Double
        var radius: Double
        let color: UInt32
    }

    struct Streak {
        let from: CGPoint, to: CGPoint
        let width: Double
        let color: UInt32
    }

    static let radius = 240.0
    private(set) var drips: [Drip] = []
    private(set) var angle = 0.0
    /// Radians a second.
    private(set) var speed = 0.0

    /// `place` is measured from the middle of the disc, as it is seen.
    mutating func drip(at place: CGPoint, count: Int, size: Double = 1, color: UInt32) {
        let turn = (cos: cos(-angle), sin: sin(-angle))
        for _ in 0..<count {
            let x = Double(place.x) + .random(in: -7...7) * size, y = Double(place.y) + .random(in: -7...7) * size
            drips.append(Drip(x: x * turn.cos - y * turn.sin, y: x * turn.sin + y * turn.cos,
                              vx: .random(in: -14...14), vy: .random(in: -14...14), radius: .random(in: 3...10) * size, color: color))
        }
        if drips.count > 260 { drips.removeFirst(drips.count - 260) }
    }

    mutating func spin(toward goal: Double, _ time: Double) {
        speed += (goal - speed) * min(1, time * (goal > 0 ? 5 : 1.6))
        angle = (angle + speed * time).truncatingRemainder(dividingBy: 2 * .pi)
    }

    mutating func flow(_ time: Double) -> [Streak] {
        let pull = speed * speed
        var streaks: [Streak] = []
        for index in drips.indices {
            var drip = drips[index]
            let start = CGPoint(x: drip.x, y: drip.y)
            drip.vx += (start.x * pull * 0.09 + start.y * speed * 0.5) * time * 4
            drip.vy += (start.y * pull * 0.09 - start.x * speed * 0.5) * time * 4
            let slow = exp(-2.4 * time)
            drip.vx *= slow
            drip.vy *= slow
            drip.x += drip.vx * time
            drip.y += drip.vy * time
            streaks.append(Streak(from: start, to: CGPoint(x: drip.x, y: drip.y), width: drip.radius * 2, color: drip.color))
            drip.radius *= exp(-(0.25 + hypot(drip.vx, drip.vy) / 480) * time)
            drips[index] = drip
        }
        drips.removeAll { $0.radius <= 0.7 || hypot($0.x, $0.y) >= Self.radius + 12 }
        return streaks
    }

    mutating func stop() {
        speed = 0
        drips = []
    }
}

/// One spinner for the whole app.
@MainActor
final class SpinArt: ObservableObject {
    struct Frame {
        let paper: CGImage?
        let angle: Double
    }

    static let shared = SpinArt()
    static let speeds = 3.0...16
    static let colors: [(UInt32, String)] = [
        (0xff2f4e, "Red"), (0xff9417, "Orange"), (0xffdf1b, "Yellow"), (0x19b565, "Green"),
        (0x1a86ff, "Blue"), (0x8a3dff, "Violet"), (0xff66b8, "Pink"), (0x15151b, "Black")
    ]
    @Published private(set) var running = false
    @Published private(set) var speed: Double
    /// Changes when still paper needs drawing again.
    @Published private(set) var revision = 0
    private(set) var paint = SpinPaint()
    private let sheet = Bitmap.context(480, 480)
    private var picture: CGImage?
    private var clock = CalmClock()
    private var finger: CGPoint? { didSet { if held != (finger != nil) { held = finger != nil } } }
    @Published private(set) var held = false
    private var color: UInt32 = 0
    private var idle = 0.0
    private var wet = false
    /// The finished sheet that a new card shows makes way for the first drip.
    private var isSample = false
    private var lastDrawn = Date.distantPast
    private var watch: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.object(forKey: "SpinArtSpeed") as? Double ?? 9
        speed = min(Self.speeds.upperBound, max(Self.speeds.lowerBound, saved))
        sheet?.setLineCap(.round)
        // The paper is round.
        sheet?.addEllipse(in: CGRect(x: 0, y: 0, width: 480, height: 480))
        sheet?.clip()
        sheet?.translateBy(x: SpinPaint.radius, y: SpinPaint.radius)
        clean()
        if let data = defaults.data(forKey: "SpinArtPaper"), let image = NSBitmapImageRep(data: data)?.cgImage {
            sheet?.saveGState()
            sheet?.scaleBy(x: 1, y: -1)
            sheet?.draw(image, in: CGRect(x: -SpinPaint.radius, y: -SpinPaint.radius, width: 480, height: 480))
            sheet?.restoreGState()
        } else {
            paintSample()
        }
        picture = sheet?.makeImage()
    }

    private func clean() {
        sheet?.setFillColor(Bitmap.color(0xfffdf7))
        sheet?.fill(CGRect(x: -SpinPaint.radius, y: -SpinPaint.radius, width: 480, height: 480))
    }

    private func paintSample() {
        isSample = true
        paint.spin(toward: 9, 1)
        let drops: [(Int, Double, Double)] = [
            (4, 150, 0.4), (2, 130, 2.2), (0, 165, 3.6), (6, 140, 5), (5, 110, 1.3), (1, 95, 4.3), (3, 100, 5.7),
            (2, 70, 3), (0, 60, 0.8), (4, 45, 2.4), (6, 40, 4.8), (2, 15, 0), (0, 8, 3)
        ]
        for (index, far, at) in drops {
            paint.drip(at: CGPoint(x: cos(at) * far, y: sin(at) * far), count: 16, size: 1.9, color: Self.colors[index].0)
            for _ in 0..<14 {
                paint.spin(toward: 9, 1 / 60)
                draw(paint.flow(1 / 60))
            }
        }
        for _ in 0..<60 { draw(paint.flow(1 / 60)) }
        paint.stop()
    }

    private func draw(_ streaks: [SpinPaint.Streak]) {
        guard let sheet else { return }
        for streak in streaks {
            sheet.setStrokeColor(Bitmap.color(streak.color))
            sheet.setLineWidth(streak.width)
            sheet.beginPath()
            sheet.move(to: streak.from)
            sheet.addLine(to: streak.to)
            sheet.strokePath()
        }
    }

    // MARK: Pointer

    func press(_ point: CGPoint, color: UInt32) {
        if isSample {
            isSample = false
            clean()
        }
        self.color = color
        finger = point
        wet = true
        idle = 0
        paint.drip(at: point, count: 7, color: color)
        start()
    }

    func move(to point: CGPoint) { if finger != nil { finger = point } }

    func release() {
        finger = nil
        idle = 0
    }

    // MARK: Spinning

    private func start() {
        lastDrawn = .now
        guard !running else { return }
        running = true
        watch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, !Task.isCancelled else { return }
                // Once nothing draws the paper any more, its card is gone.
                let gone: Bool = Date().timeIntervalSince(self.lastDrawn) > 3
                if gone || (self.finger == nil && self.idle > 2 && self.paint.speed < 0.15) { return self.rest() }
            }
        }
    }

    func frame(at date: Date) -> Frame {
        let time = clock.step(to: date)
        if running {
            lastDrawn = .now
            idle += time
            paint.spin(toward: finger != nil || idle < 1.6 ? speed : 0, time)
            if let finger, .random(in: 0..<1) < time * 45 { paint.drip(at: finger, count: 1, color: color) }
            draw(paint.flow(time))
            picture = sheet?.makeImage()
        }
        return Frame(paper: picture, angle: paint.angle)
    }

    /// Stops the paper and saves it.
    func rest() {
        watch?.cancel()
        watch = nil
        finger = nil
        paint.stop()
        if running { running = false }
        guard wet else { return }
        wet = false
        if let data = picture.flatMap(CardPicture.png) { defaults.set(data, forKey: "SpinArtPaper") }
    }

    func newPaper() {
        isSample = false
        clean()
        picture = sheet?.makeImage()
        wet = true
        rest()
        revision += 1
    }

    func set(speed next: Double) { speed = min(Self.speeds.upperBound, max(Self.speeds.lowerBound, next)) }
    func saveSpeed() { defaults.set(speed, forKey: "SpinArtSpeed") }

    /// On white, because a round picture's corners would otherwise be empty.
    var finished: CGImage? {
        guard let picture, let context = Bitmap.context(960, 960, flipped: false) else { return nil }
        let whole = CGRect(x: 0, y: 0, width: 960, height: 960)
        context.setFillColor(Bitmap.color(0xffffff))
        context.fill(whole)
        context.interpolationQuality = .high
        context.draw(picture, in: whole)
        return context.makeImage()
    }
}

struct SpinArtCard: View {
    let keepOpen: () -> Void
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var art = SpinArt.shared
    @AppStorage("SpinArtColor") private var color = 4
    @State private var touches = 0
    private static let felt: UInt32 = 0x14514f
    private var ink: UInt32 { SpinArt.colors.indices.contains(color) ? SpinArt.colors[color].0 : SpinArt.colors[4].0 }

    var body: some View {
        HStack(spacing: 9) {
            disc
            VStack(spacing: 6) {
                inks
                speed
                controls.frame(height: 25)
            }
            .frame(maxWidth: 190)
        }
        .foregroundStyle(CardArtwork.color(0xeafff8))
        .padding(.leading, 9).padding(.trailing, 10).padding(.bottom, 8)
        .onDisappear { art.rest() }
    }

    private var disc: some View {
        GeometryReader { proxy in
            // A black rim surrounds the paper.
            let side: CGFloat = min(proxy.size.width, proxy.size.height)
            let unit: CGFloat = max(0.01, side / 504)
            func place(_ point: CGPoint) -> CGPoint {
                CGPoint(x: (point.x - proxy.size.width / 2) / unit, y: (point.y - proxy.size.height / 2) / unit)
            }
            return CalmTimeline(touches: touches, running: art.running, held: art.held) { date in
                let frame = art.frame(at: date)
                ZStack {
                    Circle().fill(CardArtwork.color(0x0a0b10))
                    if let paper = frame.paper {
                        Image(decorative: paper, scale: 1).resizable().interpolation(.high)
                            .frame(width: 480 * unit, height: 480 * unit)
                            .rotationEffect(.radians(frame.angle))
                    }
                }
                .frame(width: side, height: side)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .pressing(active: interaction, down: { point in
                art.press(place(point), color: ink)
                touches += 1
            }, moved: { point in
                art.move(to: place(point))
                touches += 1
            }, up: {
                art.release()
                touches += 1
            })
        }
        .aspectRatio(1, contentMode: .fit)
        .help("Press and hold to drip paint on the spinning paper")
        .accessibilityElement().accessibilityLabel("Spinning paper")
    }

    private var inks: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow { ForEach(0..<4, id: \.self) { inkButton($0) } }
            GridRow { ForEach(4..<8, id: \.self) { inkButton($0) } }
        }
    }

    private func inkButton(_ index: Int) -> some View {
        InkButton(color: SpinArt.colors[index].0, name: SpinArt.colors[index].1, chosen: color == index, card: Self.felt) { color = index }
    }

    private var speed: some View {
        HStack(spacing: 6) {
            Text("Speed").font(.system(size: 11, weight: .semibold)).accessibilityHidden(true)
            Slider(value: Binding(get: { art.speed }, set: { art.set(speed: $0) }), in: SpinArt.speeds) { editing in
                interaction(editing)
                if !editing { art.saveSpeed() }
            }
            .controlSize(.mini).tint(CardArtwork.color(0xffd84a))
            .keyAdjustable { step in
                art.set(speed: art.speed + Double(step))
                art.saveSpeed()
            }
            .help("How fast the paper spins").accessibilityLabel("Speed")
            .accessibilityValue("\(Int(art.speed.rounded()))")
        }
        .frame(height: 16)
    }

    private var controls: some View {
        HStack(spacing: 4) {
            Button { art.newPaper() } label: {
                Text("New paper").font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.85)
                    .foregroundStyle(CardArtwork.color(Self.felt))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CardArtwork.color(0xeafff8), in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.card)
            PictureMenu(name: "Spin painting", keepOpen: keepOpen) {
                art.rest()
                return art.finished
            }
            .frame(width: 28)
            .background(CardArtwork.color(0x0b3533), in: RoundedRectangle(cornerRadius: 6))
        }
    }
}
