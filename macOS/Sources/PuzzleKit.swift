import AppKit
import SwiftUI

/// The stored puzzles and drawings in `Resources/Puzzles.json`. The web app has a copy, and its tests compare the two.
struct PuzzleSet: Decodable {
    struct Picture: Decodable {
        let name: String
        /// Each is a color, a line width (0 fills the path) and a path.
        let shapes: [String]
    }

    /// Crosswords, row by row, with # for a black square.
    let grids: [String]
    let clues: [String: String]
    /// Each has two rows, with | between them.
    let sayings: [String]
    /// Drawn on a 40-point square.
    let tiles: [Picture]
    /// Drawn on a 240-point square.
    let scenes: [Picture]

    static let shared: PuzzleSet = {
        guard let url = Bundle.main.url(forResource: "Puzzles", withExtension: "json"), let data = try? Data(contentsOf: url),
              let puzzles = try? JSONDecoder().decode(PuzzleSet.self, from: data) else {
            return PuzzleSet(grids: [], clues: [:], sayings: [], tiles: [], scenes: [])
        }
        return puzzles
    }()
}

struct PuzzleShape {
    let color: UInt32
    let line: CGFloat
    let path: Path

    init?(_ text: String) {
        let parts = text.split(separator: "|")
        guard parts.count == 3, let color = UInt32(parts[0], radix: 16), let line = Double(parts[1]) else { return nil }
        self.color = color
        self.line = CGFloat(line)
        path = Path(drawing: String(parts[2]))
    }
}

/// A drawing that fills its frame.
struct PuzzleDrawing: View {
    let shapes: [PuzzleShape]
    let side: CGFloat

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / side, y: size.height / side)
            for shape in shapes {
                let color: GraphicsContext.Shading = .color(CardArtwork.color(shape.color))
                if shape.line > 0 {
                    context.stroke(shape.path, with: color, style: StrokeStyle(lineWidth: shape.line, lineCap: .round, lineJoin: .round))
                } else {
                    context.fill(shape.path, with: color)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Progress kept between launches, as JSON in the preferences.
enum PuzzleStore {
    static func read<Value: Decodable>(_ key: String, from defaults: UserDefaults) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    static func write<Value: Encodable>(_ value: Value, _ key: String, to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}

extension GameSound.Tune {
    static let puzzleSolved = GameSound.Tune(notes: [523, 659, 784, 1047])
}

/// A double-size card has room for more, so the puzzle cards lay it out in ordinary points instead of magnifying everything.
struct PuzzleScale {
    let big: Bool
    /// One ordinary point, in the card's own points.
    let point: CGFloat

    init(extra: CGFloat) {
        big = extra > 0
        point = 1 - extra / IslandDashboardModule.headerHeight
    }

    func callAsFunction(_ value: CGFloat) -> CGFloat { value * point }
    func font(_ size: CGFloat, _ weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        .system(size: size * point, weight: weight, design: design)
    }
}

extension CardArtwork {
    /// Text on a light puzzle card, or on the dark surface chosen in its place.
    static func puzzleInk(_ card: IslandDashboardModule) -> Color {
        CardLayout.override(card)?.usesPanelStyle != false ? ink(card) ?? .white : .white
    }
}

/// The puzzle cards' flat buttons.
struct PuzzleButton: View {
    let title: String
    let ink: UInt32
    let paper: UInt32
    let scale: PuzzleScale
    var height: CGFloat = 22
    var width: CGFloat?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(scale.font(scale.big ? 13 : 11, .bold)).lineLimit(1).minimumScaleFactor(0.85)
                .foregroundStyle(CardArtwork.color(ink))
                .frame(maxWidth: width == nil ? CGFloat.infinity : nil)
                .frame(width: width.map { scale($0) }, height: scale(height))
                .background(CardArtwork.color(paper), in: RoundedRectangle(cornerRadius: scale(scale.big ? 7 : 6)))
                .contentShape(Rectangle())
        }
    }
}

// MARK: - Typing

enum PuzzleKey: Equatable {
    case letter(Character), digit(Int), erase
    case move(Int, Int)

    init?(code: UInt16, characters: String?) {
        switch code {
        case 51, 117: self = .erase
        case 123: self = .move(-1, 0)
        case 124: self = .move(1, 0)
        case 125: self = .move(0, 1)
        case 126: self = .move(0, -1)
        default:
            guard let typed = characters?.uppercased().first else { return nil }
            if ("A"..."Z").contains(typed) { self = .letter(typed) }
            else if let digit = typed.wholeNumberValue { self = .digit(digit) }
            else { return nil }
        }
    }
}

/// Gives the keyboard to a puzzle once one of its squares is clicked.
@MainActor
final class PuzzleKeys: ObservableObject {
    fileprivate weak var view: PuzzleKeyView?

    func take() {
        guard let view, let window = view.window else { return }
        window.makeKey()
        window.makeFirstResponder(view)
    }

    func release() {
        guard let view, view.window?.firstResponder === view else { return }
        view.window?.makeFirstResponder(nil)
    }
}

struct PuzzleKeyCatcher: NSViewRepresentable {
    let keys: PuzzleKeys
    /// Sees every key first, and reports whether it used it. The typewriter needs capitals, spaces and signs.
    var typed: ((NSEvent) -> Bool)?
    let press: (PuzzleKey) -> Void

    func makeNSView(context: Context) -> PuzzleKeyView {
        let view = PuzzleKeyView(frame: .zero)
        view.isEditable = false
        view.isSelectable = false
        view.drawsBackground = false
        view.isFieldEditor = true
        view.setAccessibilityElement(false)
        keys.view = view
        return view
    }

    func updateNSView(_ view: PuzzleKeyView, context: Context) {
        view.press = press
        view.typed = typed
        keys.view = view
    }
}

/// An unseen text view, because the Island and the modules leave every key to a text view that has the focus.
/// Otherwise the arrow keys would turn the Island's pages.
final class PuzzleKeyView: NSTextView {
    var press: ((PuzzleKey) -> Void)?
    var typed: ((NSEvent) -> Bool)?

    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {}
    override func resetCursorRects() {}

    override func keyDown(with event: NSEvent) {
        if let typed, event.heldModifiers.isDisjoint(with: [.control, .command]), typed(event) { return }
        if event.heldModifiers.isDisjoint(with: [.control, .command, .option]),
           let key = PuzzleKey(code: event.keyCode, characters: event.charactersIgnoringModifiers) {
            press?(key)
            return
        }
        switch event.keyCode {
        case KeyCode.tab:
            if event.heldModifiers.contains(.shift) { window?.selectPreviousKeyView(nil) } else { window?.selectNextKeyView(nil) }
        case KeyCode.returnKey, KeyCode.enter: window?.makeFirstResponder(nil)
        default: nextResponder?.keyDown(with: event)
        }
    }
}
