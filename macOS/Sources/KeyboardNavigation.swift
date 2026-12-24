import AppKit
import SwiftUI

/// Whether a panel is being used from the keyboard. Pressing Tab turns this on and a click turns it off,
/// so focus outlines never appear for someone using the pointer.
@MainActor
final class KeyboardNavigation: ObservableObject {
    @Published var active = false
}

enum KeyCode {
    static let returnKey: UInt16 = 36
    static let enter: UInt16 = 76
    static let tab: UInt16 = 48
    static let space: UInt16 = 49
    static let escape: UInt16 = 53
    static let left: UInt16 = 123
    static let right: UInt16 = 124

    static func isReturn(_ code: UInt16) -> Bool { code == returnKey || code == enter }
}

/// The order ⌥⌘M visits modules in: from the top of the desktop down, and left to right within a row.
enum ModuleFocus {
    static func precedes(_ first: CGRect, _ second: CGRect) -> Bool {
        let row: CGFloat = 40
        let a = (first.maxY / row).rounded(), b = (second.maxY / row).rounded()
        return a == b ? first.minX < second.minX : a > b
    }
}

extension NSEvent {
    /// The modifiers a person holds down, without Caps Lock or the marks on arrow and keypad keys.
    var heldModifiers: NSEvent.ModifierFlags { modifierFlags.intersection([.control, .shift, .command, .option]) }
}

/// Hands the keyboard back to another app. Hiding the key panel makes AppKit offer the keyboard to the
/// app's other panels, so for a moment none of them takes it.
@MainActor
enum KeyboardReturn {
    private(set) static var isUnderway = false
    private static var turn = 0

    static func begin() {
        isUnderway = true
        turn += 1
        let current = turn
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if turn == current { isUnderway = false } }
    }

    static func cancel() {
        turn += 1
        isUnderway = false
    }
}

extension NSView {
    /// Clicking a control leaves the keyboard where it was, as it always has in these panels.
    var takesKeyboardFocus: Bool {
        switch NSApp.currentEvent?.type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown: false
        default: true
        }
    }

    /// Tab stops here whatever the Keyboard Navigation setting in System Settings.
    var isKeyboardStop: Bool { window != nil && !isHiddenOrHasHiddenAncestor && bounds.width > 0 && bounds.height > 0 }

    func drawFocusMask(radius: CGFloat = 5) {
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
    }
}

/// A button that Tab always reaches and Return presses. Space already presses any focused button.
class KeyStopButton: NSButton {
    override var acceptsFirstResponder: Bool { isEnabled && takesKeyboardFocus }
    override var canBecomeKeyView: Bool { isEnabled && isKeyboardStop }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { drawFocusMask() }

    override func keyDown(with event: NSEvent) {
        if KeyCode.isReturn(event.keyCode), event.heldModifiers.isEmpty, !event.isARepeat {
            performClick(nil)
            return
        }
        super.keyDown(with: event)
    }
}

// MARK: - Cards

private struct KeyboardNavigationKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set by desktop panels only. The Island keeps its own keys.
    var keyboardNavigation: Bool {
        get { self[KeyboardNavigationKey.self] }
        set { self[KeyboardNavigationKey.self] = newValue }
    }
}

/// Outlined in the accent color, with a thin edge that keeps it visible on any artwork.
private struct FocusOutline: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 5)
            .stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 4)
            .overlay { RoundedRectangle(cornerRadius: 5).stroke(Color(nsColor: .controlAccentColor), lineWidth: 2.5) }
            .padding(-1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Scrolls the lists around a control just far enough to show it when it gets the focus.
private struct FocusReveal: NSViewRepresentable {
    func makeNSView(context: Context) -> FocusRevealView { FocusRevealView() }
    func updateNSView(_ view: FocusRevealView, context: Context) {}
}

final class FocusRevealView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // The view has its place after this layout.
        if window != nil { DispatchQueue.main.async { [weak self] in self?.reveal() } }
    }

    func reveal() {
        guard window != nil else { return }
        var scroll = enclosingScrollView
        while let current = scroll {
            if let document = current.documentView {
                let control: CGRect = convert(bounds, to: document)
                // Bring in the whole card and the edge of the next one. A card out of view isn't loaded, so Tab can't go on to it.
                let card: CGRect? = CardSlotView.all(in: document).map { $0.convert($0.bounds, to: document) }
                    .first { $0.contains(CGPoint(x: control.midX, y: control.midY)) }
                if let card {
                    let above: CGFloat = document.isFlipped ? 5 : 30
                    let wanted = CGRect(x: card.minX, y: card.minY - above, width: card.width, height: card.height + 35)
                    if wanted.height > current.contentView.bounds.height {
                        // Too short to show both, so pass over the next card's edge. Once loaded, a card stays loaded.
                        document.scrollToVisible(CGRect(x: card.minX, y: document.isFlipped ? wanted.maxY - 1 : wanted.minY, width: 1, height: 1))
                        document.layoutSubtreeIfNeeded()
                    }
                    document.scrollToVisible(wanted)
                }
                document.scrollToVisible(control.insetBy(dx: 0, dy: -8))
            }
            scroll = current.superview?.enclosingScrollView
        }
        // Tab goes on to cards that this brought in only once they are part of the window's order.
        DispatchQueue.main.async { [weak self] in self?.window?.recalculateKeyViewLoop() }
    }
}

/// Makes a control in a card a Tab stop while its panel is used from the keyboard.
private struct KeyStop: ViewModifier {
    @Environment(\.keyboardNavigation) private var keyboard
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool
    var press: (() -> Void)?
    var adjust: ((Int) -> Void)?

    func body(content: Content) -> some View {
        content
            .focusable(keyboard && enabled, interactions: .edit)
            .focused($focused)
            .focusEffectDisabled()
            .overlay { if keyboard && focused { FocusOutline().background { FocusReveal() } } }
            .onKeyPress(phases: [.down, .repeat]) { handle($0) }
    }

    private func handle(_ event: KeyPress) -> KeyPress.Result {
        let held = event.modifiers.intersection([.control, .shift, .command, .option])
        guard keyboard, held.isEmpty else { return .ignored }
        switch event.key {
        case .return, .space:
            guard let press else { return .ignored }
            if event.phase == .down { press() }
            return .handled
        case .leftArrow, .downArrow:
            guard let adjust else { return .ignored }
            adjust(-1)
            return .handled
        case .rightArrow, .upArrow:
            guard let adjust else { return .ignored }
            adjust(1)
            return .handled
        default:
            return .ignored
        }
    }
}

extension View {
    /// Return or Space acts on this view when it has the focus.
    func keyStop(press: @escaping () -> Void) -> some View { modifier(KeyStop(press: press, adjust: nil)) }

    /// The arrow keys turn, slide or step this control when it has the focus.
    func keyAdjustable(_ adjust: @escaping (Int) -> Void) -> some View { modifier(KeyStop(press: nil, adjust: adjust)) }
}

/// Plain card buttons that Tab can reach in a desktop panel.
struct CardButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) { configuration.label }
            .buttonStyle(.plain)
            .modifier(KeyStop(press: configuration.trigger, adjust: nil))
    }
}

extension PrimitiveButtonStyle where Self == CardButtonStyle {
    static var card: CardButtonStyle { CardButtonStyle() }
}
