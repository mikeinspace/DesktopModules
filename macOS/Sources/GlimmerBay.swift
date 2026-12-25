import SwiftUI

/// The harbour at night, 412 by 204 units. Fixed steps make every game repeatable.
struct Bay {
    enum Mood: Equatable { case drifting, diving(Int), carrying(Int) }
    enum Happening: Equatable { case shot, dive, hit(Int), wave, dark }

    struct Glim {
        let slot: Int
        let kind: Int
        var mood = Mood.drifting
        var at = CGPoint.zero
        var lamp: Int? {
            switch mood {
            case .drifting: nil
            case .diving(let lamp), .carrying(let lamp): lamp
            }
        }
        var carrying: Bool { if case .carrying = mood { true } else { false } }
    }

    struct Pop {
        let at: CGPoint
        var age = 0.0
    }

    static let size = CGSize(width: 412, height: 204)
    static let step = 1.0 / 60
    static let lamps: [CGFloat] = [38, 122, 206, 290, 374]
    static let reach: ClosedRange<CGFloat> = 28...384
    static let flares = 4

    private(set) var wave = 1
    private(set) var score = 0
    private(set) var time = 0.0
    private(set) var boat: CGFloat = 176
    private(set) var glims: [Glim] = []
    private(set) var shots: [CGPoint] = []
    private(set) var pops: [Pop] = []
    /// Whether each lamp is on its buoy.
    private(set) var lit = [Bool](repeating: true, count: Bay.lamps.count)
    private var nextDive = 0.0
    private var lastShot = -1.0

    init() { fill() }

    private mutating func fill() {
        glims = (0..<[10, 12, 14][(wave - 1) % 3]).map { Glim(slot: $0, kind: $0 % 3) }
        nextDive = time + 2.2
        drift()
    }

    /// Each wave follows its own ribbon: a long curl, a figure of eight, then two rings.
    private func path(_ slot: Int) -> CGPoint {
        let now = time * (1 + Double(wave - 1) * 0.08)
        let turn = Double(slot) * 2 * .pi / Double([10, 12, 14][(wave - 1) % 3])
        switch (wave - 1) % 3 {
        case 0:
            return CGPoint(x: 206 + 178 * sin(now * 0.45 + Double(slot) * 0.31 - 1.4), y: 50 + 24 * sin(now * 0.9 + Double(slot) * 0.75))
        case 1:
            let angle = now * 0.6 + turn
            return CGPoint(x: 206 + 165 * sin(angle), y: 56 + 32 * sin(2 * angle))
        default:
            let left = slot % 2 == 1
            let angle = (left ? now : -now) * 0.8 + turn
            return CGPoint(x: (left ? 115 : 297) + 68 * cos(angle), y: 56 + 34 * sin(angle))
        }
    }

    private mutating func drift() {
        for index in glims.indices where glims[index].mood == .drifting { glims[index].at = path(glims[index].slot) }
    }

    mutating func advance<Source: RandomNumberGenerator>(toward target: CGFloat, firing: Bool, using source: inout Source) -> [Happening] {
        var happenings: [Happening] = []
        time += Self.step
        let target = min(Self.reach.upperBound, max(Self.reach.lowerBound, target))
        boat += max(-7, min(7, target - boat))
        for index in shots.indices { shots[index].y -= 5 }
        shots.removeAll { $0.y < -10 }
        for index in pops.indices { pops[index].age += Self.step }
        pops.removeAll { $0.age > 0.4 }
        if firing, time - lastShot > 0.26, shots.count < Self.flares {
            lastShot = time
            shots.append(CGPoint(x: boat + 11, y: 168))
            happenings.append(.shot)
        }
        drift()
        if time > nextDive {
            nextDive = time + max(1.1, 2.8 - Double(wave - 1) * 0.2)
            let wanted = Set(glims.compactMap(\.lamp))
            let free = glims.indices.filter { glims[$0].mood == .drifting }
            let lamps = lit.indices.filter { lit[$0] && !wanted.contains($0) }
            if let glim = free.randomElement(using: &source), let lamp = lamps.randomElement(using: &source) {
                glims[glim].mood = .diving(lamp)
                happenings.append(.dive)
            }
        }
        swoop()
        happenings += collide()
        if !lit.contains(true), !glims.contains(where: \.carrying) {
            happenings.append(.dark)
        } else if glims.isEmpty {
            wave += 1
            // A cleared wave wins back one lost lamp.
            if let lost = lit.firstIndex(of: false) { lit[lost] = true }
            fill()
            happenings.append(.wave)
        }
        return happenings
    }

    private mutating func swoop() {
        let speed = min(2.6, 1.03 + Double(wave - 1) * 0.12)
        for index in glims.indices {
            switch glims[index].mood {
            case .drifting: break
            case .diving(let lamp):
                let dx = Self.lamps[lamp] - glims[index].at.x
                let dy = 128 - glims[index].at.y
                let distance = (dx * dx + dy * dy).squareRoot()
                if distance < 4 {
                    glims[index].mood = .carrying(lamp)
                    lit[lamp] = false
                } else {
                    glims[index].at.x += dx / distance * speed + sin(time * 6) * 0.5
                    glims[index].at.y += dy / distance * speed
                }
            case .carrying:
                glims[index].at.x += sin(time * 4) * 0.7
                glims[index].at.y -= speed * 0.75
            }
        }
        glims.removeAll { $0.at.y < -26 }
    }

    private mutating func collide() -> [Happening] {
        var happenings: [Happening] = []
        for shot in shots.indices.reversed() {
            let flare = shots[shot]
            guard let struck = glims.firstIndex(where: { glim in
                let dx = glim.at.x - flare.x
                let dy = glim.at.y - flare.y
                return dx * dx + dy * dy < 256
            }) else { continue }
            let glim = glims.remove(at: struck)
            shots.remove(at: shot)
            pops.append(Pop(at: glim.at))
            if let lamp = glim.lamp { lit[lamp] = true }
            switch glim.mood {
            case .drifting: score += 10
            case .diving: score += 30
            case .carrying: score += 50
            }
            happenings.append(.hit(glim.kind))
        }
        return happenings
    }
}

@MainActor
final class BaySession: ObservableObject {
    enum Mode { case ready, playing, paused, over }
    @Published private(set) var bay = Bay()
    @Published private(set) var mode = Mode.ready
    @Published private(set) var best: Int
    private var target: CGFloat = 176
    private var firing = false
    private var tapped = false
    private var work: Task<Void, Never>?
    private let defaults: UserDefaults
    private let play: GameSound.Player
    private let key = "GlimmerBayBest"

    init(defaults: UserDefaults = .standard, play: @escaping GameSound.Player = { GameSound.play($0) }) {
        self.defaults = defaults
        self.play = play
        best = defaults.integer(forKey: key)
    }

    func start() {
        guard mode != .playing else { return }
        if mode != .paused { bay = Bay() }
        best = max(best, defaults.integer(forKey: key))
        target = bay.boat
        // A click on the bay before the game began isn't a flare.
        firing = false
        tapped = false
        mode = .playing
        work?.cancel()
        work = Task { [weak self] in
            var last = ContinuousClock.now
            var owed = 0.0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(15))
                guard let self, mode == .playing, !Task.isCancelled else { return }
                let now = ContinuousClock.now
                owed = min(4, owed + (now - last) / .seconds(1) / Bay.step)
                last = now
                advance(Int(owed))
                owed -= owed.rounded(.down)
            }
        }
    }

    func pause() {
        firing = false
        tapped = false
        guard mode == .playing else { return }
        work?.cancel()
        mode = .paused
    }

    func steer(to x: CGFloat) { target = min(Bay.reach.upperBound, max(Bay.reach.lowerBound, x)) }

    func fire(_ held: Bool) {
        firing = held
        // A quick click still sends up one flare.
        if held { tapped = true }
    }

    func advance(_ steps: Int) {
        guard steps > 0, mode == .playing else { return }
        var next = bay
        var source = SystemRandomNumberGenerator()
        for _ in 0..<steps {
            let happenings = next.advance(toward: target, firing: firing || tapped, using: &source)
            if happenings.contains(.shot) { tapped = false }
            happenings.forEach(sound)
            if happenings.contains(.dark) {
                mode = .over
                work?.cancel()
                break
            }
        }
        bay = next
        if bay.score > best {
            // The Island and each desktop module play separate games with one saved best.
            best = max(bay.score, defaults.integer(forKey: key))
            defaults.set(best, forKey: key)
        }
    }

    private func sound(_ happening: Bay.Happening) {
        switch happening {
        case .shot: play(GameSound.Tune(notes: [523], voice: .bell, length: 0.12))
        case .dive: play(GameSound.Tune(notes: [233], voice: .bell, length: 0.5))
        case .hit(let kind): play(GameSound.Tune(notes: [[659, 784, 988][kind]], voice: .bell, length: 0.35))
        case .wave: play(GameSound.Tune(notes: [523, 659, 784], voice: .bell, gap: 0.11))
        case .dark: play(GameSound.Tune(notes: [147], voice: .bell, length: 1.2))
        }
    }

    /// Takes the same keys whether the Island or a desktop module has focus.
    func handle(_ key: UInt16, repeating: Bool) -> Bool {
        guard mode == .playing else { return false }
        switch key {
        case 123: steer(to: target - 26)
        case 124: steer(to: target + 26)
        case 49: tapped = true
        case 35: if !repeating { pause() }
        default: return false
        }
        return true
    }
}

struct GlimmerBayCard: View {
    @ObservedObject var session: BaySession
    let keepOpen: () -> Void
    private var bay: Bay { session.bay }

    var body: some View {
        VStack(spacing: 3) {
            BayScene(bay: bay)
                .overlay {
                    BayPointer(steer: { session.steer(to: $0) }, fire: { session.fire($0) }, left: { session.pause() })
                }
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay { if session.mode != .playing { invitation } }
                .help("Move the pointer to steer and click or hold to fire. Arrow keys and Space also work, and P pauses.")
                .accessibilityElement(children: .contain).accessibilityLabel("Glimmer Bay, wave \(bay.wave), score \(bay.score)")
            HStack(spacing: 5) {
                Text("Wave \(bay.wave)").fontWeight(.bold)
                Text("\(bay.score)")
                Spacer(minLength: 0)
                Text("Best \(session.best)").opacity(0.85)
                GameSoundButton()
            }
            .font(.system(size: 11, weight: .medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(CardArtwork.color(0xd3ecff)).frame(height: 13)
        }
        .padding(.horizontal, 9).padding(.bottom, 7)
        .onDisappear { session.pause() }
    }

    private var invitation: some View {
        VStack(spacing: 3) {
            if session.mode == .over {
                Text("The bay went dark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(CardArtwork.color(0x0b2145), in: RoundedRectangle(cornerRadius: 5))
            }
            Button {
                keepOpen()
                session.start()
            } label: {
                Text(session.mode == .paused ? "Carry on" : session.mode == .over ? "Play again" : "Start")
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(CardArtwork.color(0x0b2145))
                    .frame(width: 72, height: 22)
                    .background(CardArtwork.color(0xffd36b), in: RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.card)
        }
    }
}

/// The Island is rarely the key window, so SwiftUI's own hover would miss the pointer.
private struct BayPointer: NSViewRepresentable {
    let steer: (CGFloat) -> Void
    let fire: (Bool) -> Void
    let left: () -> Void

    func makeNSView(context: Context) -> PointerView { PointerView() }
    func updateNSView(_ view: PointerView, context: Context) { view.actions = self }

    final class PointerView: NSView {
        var actions: BayPointer?
        /// Whether the pointer is over the bay, and whether a button is down. The self-test supplies its own answers.
        lazy var pointerInside: () -> Bool = { [weak self] in self?.containsPointer == true }
        var buttonHeld: () -> Bool = { NSEvent.pressedMouseButtons != 0 }
        private(set) var inside = false
        private var watch: Timer?
        private let windowTracking = WindowPointerTracking()

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            windowTracking.follow(self)
            guard trackingAreas.isEmpty else { return }
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved], owner: self))
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            windowTracking.follow(self)
            if window == nil {
                inside = false
                stopWatching()
            }
        }

        /// Events arrive from the whole window, so only those over the bay may steer.
        private func track(_ event: NSEvent) {
            if visibleRect.contains(convert(event.locationInWindow, from: nil)) {
                enter()
                follow(event)
            } else {
                leave()
            }
        }

        private var containsPointer: Bool {
            guard let window, window.isVisible else { return false }
            return visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        }

        private func enter() {
            inside = true
            guard watch == nil else { return }
            // Scrolling the bay away from a still pointer, or letting go outside it, sends no event.
            let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                if !pointerInside() { leave() }
            }
            RunLoop.main.add(timer, forMode: .common)
            watch = timer
        }

        private func leave() {
            // A drag may slip past the edge without ending the game.
            guard inside, !buttonHeld() else { return }
            inside = false
            stopWatching()
            actions?.left()
        }

        private func stopWatching() {
            watch?.invalidate()
            watch = nil
        }

        private func follow(_ event: NSEvent) {
            let fit = BayScene.fit(bounds.size)
            guard fit.scale > 0 else { return }
            actions?.steer((convert(event.locationInWindow, from: nil).x - fit.left) / fit.scale)
        }

        override func mouseMoved(with event: NSEvent) { track(event) }
        override func mouseEntered(with event: NSEvent) { track(event) }
        override func mouseDragged(with event: NSEvent) { follow(event) }
        override func mouseDown(with event: NSEvent) {
            enter()
            follow(event)
            actions?.fire(true)
        }
        override func mouseUp(with event: NSEvent) { actions?.fire(false) }
        override func mouseExited(with event: NSEvent) {
            // In an enlarged card, the pointer can leave this view's own area and still be over the bay.
            if event.trackingArea === windowTracking.area { leave() } else { track(event) }
        }
    }
}

extension GlimmerBayCard {
    /// Moves the bay out from under a still pointer, and lets go of a drag outside it.
    static func checkPointerLeaves() {
        let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 40, height: 40), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.alphaValue = 0
        let view = BayPointer.PointerView(frame: CGRect(x: 0, y: 0, width: 40, height: 40))
        var over = true, held = false, departures = 0
        view.pointerInside = { over }
        view.buttonHeld = { held }
        view.actions = BayPointer(steer: { _ in }, fire: { _ in }, left: { departures += 1 })
        panel.contentView?.addSubview(view)
        panel.orderFrontRegardless()
        let wait = { RunLoop.main.run(until: Date().addingTimeInterval(0.3)) }
        let point = { (x: CGFloat) -> NSEvent in
            NSEvent.mouseEvent(with: .mouseMoved, location: CGPoint(x: x, y: 20), modifierFlags: [], timestamp: 0,
                               windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!
        }
        view.mouseMoved(with: point(20))
        wait()
        precondition(view.inside && departures == 0)
        over = false
        wait()
        precondition(!view.inside && departures == 1)
        over = true
        view.mouseMoved(with: point(20))
        held = true
        over = false
        view.mouseMoved(with: point(60))
        wait()
        precondition(view.inside && departures == 1)
        held = false
        wait()
        precondition(!view.inside && departures == 2)
        panel.close()
    }
}

private struct BayScene: View {
    let bay: Bay

    private static let hills = Path(drawing: "M0 158l30-12 26 5 34-16 40 17 30-6 44 9 40-14 36 13 40-9 34 8 28-8 30 13v26H0z")
    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (30, 22, 1.5), (96, 58, 1), (150, 14, 1.3), (236, 30, 1), (300, 70, 1.3), (392, 88, 1), (60, 96, 1)
    ]
    private static let bells = [
        Path(drawing: "M-12 4Q-12-13 0-13T12 4Q6 0 0 4T-12 4z"),
        Path(drawing: "M-15 3Q-11-10 0-10T15 3L9 1 5 5 0 1-5 5-9 1z"),
        Path(drawing: "M-9 6Q-13-15 0-15T9 6Q4 9 0 6T-9 6z")
    ]
    private static let shine = Path(drawing: "M-7-4q1-5 5-6")
    private static let colors: [UInt32] = [0xff8f86, 0x7fe3c4, 0xc9a6ff]

    static func fit(_ size: CGSize) -> (scale: CGFloat, left: CGFloat, top: CGFloat) {
        let scale = min(size.width / Bay.size.width, size.height / Bay.size.height)
        return (scale, (size.width - Bay.size.width * scale) / 2, size.height - Bay.size.height * scale)
    }

    private func ink(_ value: UInt32) -> GraphicsContext.Shading { .color(CardArtwork.color(value)) }

    private func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
    }

    var body: some View {
        Canvas { context, size in
            let fit = Self.fit(size)
            guard fit.scale > 0 else { return }
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [CardArtwork.color(0x0d2350), CardArtwork.color(0x1f5a7d)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.78)))
            context.translateBy(x: fit.left, y: fit.top)
            context.scaleBy(x: fit.scale, y: fit.scale)
            // Any room beside the field belongs to the same night.
            let edge = fit.left / fit.scale + 1
            shore(context, edge: edge)
            for (index, x) in Bay.lamps.enumerated() { buoy(context, x: x, lit: bay.lit[index]) }
            for shot in bay.shots { flare(context, at: shot) }
            for glim in bay.glims { draw(glim, in: context) }
            for pop in bay.pops {
                context.stroke(disc(pop.at.x, pop.at.y, 6 + pop.age * 50),
                               with: .color(CardArtwork.color(0xffe9a8).opacity(max(0, 1 - pop.age * 2.5))), lineWidth: 3)
            }
            boat(context)
            context.fill(water(from: -edge, to: Bay.size.width + edge, y: 197), with: ink(0x0a2d4a))
        }
    }

    private func water(from left: CGFloat, to right: CGFloat, y: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: left, y: 206))
        for x in stride(from: left, through: right + 4, by: 4) { path.addLine(to: CGPoint(x: x, y: y - 1.5 * sin(x / 8.3))) }
        path.addLine(to: CGPoint(x: right + 4, y: 206))
        path.closeSubpath()
        return path
    }

    private func shore(_ context: GraphicsContext, edge: CGFloat) {
        for (x, y, radius) in Self.stars { context.fill(disc(x, y, radius), with: .color(CardArtwork.color(0xcfe6ff).opacity(0.7))) }
        var moon = context
        moon.clip(to: disc(376, 20, 16), options: .inverse)
        moon.fill(disc(368, 26, 16), with: ink(0xffeec2))
        for turn in [-1.0, 0, 1] {
            var land = context
            land.translateBy(x: turn * Bay.size.width, y: 0)
            land.fill(Self.hills, with: ink(0x123a5a))
        }
        context.fill(water(from: -edge, to: Bay.size.width + edge, y: 162), with: ink(0x0f3f63))
    }

    private func buoy(_ context: GraphicsContext, x: CGFloat, lit: Bool) {
        var context = context
        context.translateBy(x: x, y: 150)
        if lit { context.fill(disc(0, 0, 17), with: .color(CardArtwork.color(0xffd36b).opacity(0.32))) }
        context.fill(Path(drawing: "M-9 14h18l-4 9H-5z"), with: ink(0xe8553f))
        context.stroke(Path(drawing: "M0 14V6"), with: ink(0x0a2238), lineWidth: 3)
        guard lit else { return }
        lamp(context)
    }

    private func lamp(_ context: GraphicsContext) {
        let glass = Path(CGRect(x: -5, y: -6, width: 10, height: 12))
        context.fill(glass, with: ink(0xffe08a))
        context.stroke(glass, with: ink(0x0a2238), lineWidth: 2)
        context.fill(Path(drawing: "M-7-6L0-12 7-6z"), with: ink(0x0a2238))
    }

    private func flare(_ context: GraphicsContext, at point: CGPoint) {
        let trail = Path { path in
            path.move(to: point)
            path.addLine(to: CGPoint(x: point.x, y: point.y + 13))
        }
        context.stroke(trail, with: .color(CardArtwork.color(0xff9d4d).opacity(0.6)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        context.fill(disc(point.x, point.y, 4), with: ink(0xfff3c4))
    }

    private func draw(_ glim: Bay.Glim, in context: GraphicsContext) {
        var context = context
        context.translateBy(x: glim.at.x, y: glim.at.y)
        let color = ink(Self.colors[glim.kind])
        let sway = sin(bay.time * 5 + Double(glim.slot)) * 3
        var legs = Path()
        for (x, length, bend) in [(-6.0, 10.0, sway), (0, 13, -sway), (6, 10, sway)] {
            legs.move(to: CGPoint(x: x, y: 4))
            legs.addQuadCurve(to: CGPoint(x: x, y: 4 + length), control: CGPoint(x: x + bend, y: 4 + length / 2))
        }
        context.stroke(legs, with: color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        if glim.carrying {
            var hung = context
            hung.translateBy(x: 0, y: 26)
            lamp(hung)
        }
        context.fill(Self.bells[glim.kind], with: color)
        context.stroke(Self.shine, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        context.fill(disc(0, -2, 3.5), with: ink(0x0b2145))
        context.fill(disc(1, -3, 1.2), with: .color(.white))
    }

    private func boat(_ context: GraphicsContext) {
        var context = context
        context.translateBy(x: bay.boat, y: 184)
        context.fill(Path(CGRect(x: 8, y: -20, width: 7, height: 18)), with: ink(0x26343f))
        context.fill(Path(CGRect(x: -14, y: -13, width: 18, height: 11)), with: ink(0xf2b84b))
        context.fill(Path(CGRect(x: -10, y: -10, width: 5, height: 5)), with: ink(0x143b5a))
        context.fill(Path(CGRect(x: -3, y: -10, width: 4, height: 5)), with: ink(0x143b5a))
        context.fill(Path(drawing: "M-25-2H25l-7 14h-37z"), with: ink(0xf4f0e2))
        context.fill(Path(drawing: "M-22 4h43l-2 4h-39z"), with: ink(0xe8553f))
    }
}
