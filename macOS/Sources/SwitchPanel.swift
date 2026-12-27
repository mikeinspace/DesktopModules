import SwiftUI

/// Three toggles, three keys that light up, a rocker and a dial. None of them does anything.
struct PanelState: Codable, Equatable {
    static let marks = 11
    static let switches = 7
    var on = [true, false, false, false, true, false, false]
    var dial = 3

    var valid: Bool { on.count == Self.switches && (0..<Self.marks).contains(dial) }
}

/// One panel for the whole app. It keeps its settings.
@MainActor
final class SwitchPanel: FidgetToy {
    static let shared = SwitchPanel()
    /// Degrees between two marks of the dial.
    private static let step = 27.0
    @Published private(set) var state: PanelState
    @Published private(set) var pressed = false
    private var finger = 0.0
    private var turned = 0.0
    private var angle = 0.0
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: "SwitchPanel").flatMap { try? JSONDecoder().decode(PanelState.self, from: $0) }
        state = saved.flatMap { $0.valid ? $0 : nil } ?? PanelState()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) { defaults.set(data, forKey: "SwitchPanel") }
    }

    func flip(_ index: Int) {
        state.on[index].toggle()
        let on = state.on[index]
        switch index {
        case 0..<3: (on ? FidgetSound.toggleOn : .toggleOff).play()
        case 3..<6: (on ? FidgetSound.keyOn : .keyOff).play()
        default: (on ? FidgetSound.rockerOn : .rockerOff).play()
        }
        save()
    }

    func push(_ down: Bool) {
        guard pressed != down else { return }
        pressed = down
        (down ? FidgetSound.buttonDown : .buttonUp).play()
    }

    /// For the keyboard and VoiceOver.
    func tapRed() {
        push(true)
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            push(false)
        }
    }

    func dial(to mark: Int) {
        let mark = max(0, min(PanelState.marks - 1, mark))
        guard mark != state.dial else { return }
        state.dial = mark
        FidgetSound.detent.play()
    }

    func step(_ by: Int) {
        dial(to: state.dial + by)
        save()
    }

    /// Angles are around the middle of the dial.
    func takeDial(_ start: Double) {
        finger = start
        turned = 0
        angle = Double(state.dial) * Self.step
    }

    func turnDial(_ next: Double) {
        let by = next - finger
        let near = by - 360 * (by / 360).rounded()
        finger = next
        turned += abs(near)
        angle = max(0, min(Double(PanelState.marks - 1) * Self.step, angle + near))
        dial(to: Int((angle / Self.step).rounded()))
    }

    /// A click moves it on by one mark.
    func leaveDial() {
        if turned < 4 { dial(to: (state.dial + 1) % PanelState.marks) }
        save()
    }
}

struct SwitchPanelCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var panel = SwitchPanel.shared
    private static let off = ScenePicture.image("SwitchesOff")
    private static let on = ScenePicture.image("SwitchesOn")
    private static let dials = ScenePicture.pieces("SwitchesDial", across: 4, down: 3).map(\.image)
    /// The picture with everything on is cut along these: three toggles, three keys, the rocker and the red button.
    private static let parts = [CGRect(x: 24, y: 68, width: 52, height: 122), CGRect(x: 76, y: 68, width: 52, height: 122),
                                CGRect(x: 128, y: 68, width: 56, height: 122), CGRect(x: 24, y: 190, width: 52, height: 60),
                                CGRect(x: 76, y: 190, width: 52, height: 60), CGRect(x: 128, y: 190, width: 54, height: 60),
                                CGRect(x: 182, y: 110, width: 62, height: 112), CGRect(x: 339, y: 108, width: 104, height: 118)]
    private static let dial = CGRect(x: 248, y: 116, width: 90, height: 90)
    private static let red = CGRect(x: 345, y: 122, width: 88, height: 88)

    var body: some View {
        FidgetScene(panel, backdrop: Self.off, draw: draw, controls: { fit in
            ForEach(0..<PanelState.switches, id: \.self) { index in
                toggle(index).covering(Self.parts[index].insetBy(dx: 1, dy: 3), fit)
            }
            dial.covering(Self.dial, fit)
            red.covering(Self.red, fit)
        })
        .accessibilityElement(children: .contain)
    }

    private func toggle(_ index: Int) -> some View {
        let name: String = index < 3 ? "Toggle \(index + 1)" : index < 6 ? "Light key \(index - 2)" : "Rocker switch"
        return Button { panel.flip(index) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.card)
            .accessibilityLabel(name).accessibilityValue(panel.state.on[index] ? "On" : "Off")
    }

    private var dial: some View {
        GeometryReader { proxy in
            let middle = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            Color.clear.contentShape(Circle())
                .pressing(active: interaction, down: { panel.takeDial(Self.angle($0, middle)) },
                          moved: { panel.turnDial(Self.angle($0, middle)) }, up: { panel.leaveDial() })
        }
        .keyAdjustable { panel.step($0) }
        .help("Drag to turn the dial, or click it to go on by one mark")
        .accessibilityElement().accessibilityLabel("Dial").accessibilityValue("\(panel.state.dial)")
        .accessibilityAdjustableAction { panel.step($0 == .increment ? 1 : -1) }
    }

    private static func angle(_ point: CGPoint, _ middle: CGPoint) -> Double {
        atan2(Double(point.y - middle.y), Double(point.x - middle.x)) * 180 / .pi
    }

    private var red: some View {
        Color.clear.contentShape(Circle())
            .pressing(active: interaction, down: { _ in panel.push(true) }, up: { panel.push(false) })
            .keyStop { panel.tapRed() }
            .accessibilityElement().accessibilityLabel("Red button").accessibilityAddTraits(.isButton)
            .accessibilityAction { panel.tapRed() }
    }

    private func draw(_ context: GraphicsContext) {
        if let on = Self.on {
            var lit = Path()
            for (index, part) in Self.parts.enumerated() where index < PanelState.switches ? panel.state.on[index] : panel.pressed { lit.addRect(part) }
            if !lit.isEmpty {
                var some = context
                some.clip(to: lit)
                some.draw(on, in: CGRect(origin: .zero, size: FidgetToy.size))
            }
        }
        guard Self.dials.indices.contains(panel.state.dial) else { return }
        var knob = context
        knob.clip(to: Path(ellipseIn: CGRect(x: 251, y: 119, width: 84, height: 84)))
        knob.draw(Self.dials[panel.state.dial], in: CGRect(x: 235, y: 102, width: 116, height: 116))
    }
}
