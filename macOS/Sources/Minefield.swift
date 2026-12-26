import AppKit
import SwiftUI

/// Mines are laid on the first dig, so it always opens a clear patch.
struct MineBoard: Equatable {
    enum Outcome { case playing, cleared, hit }
    static let rows = 5

    let columns: Int
    private(set) var mines: Set<Int> = []
    private(set) var open: Set<Int> = []
    private(set) var flags: Set<Int> = []
    private(set) var outcome = Outcome.playing
    /// The mine that ended the game.
    private(set) var struck: Int?

    init(columns: Int) { self.columns = columns }

    /// Lays out known mines, for tests.
    init(columns: Int, mines: Set<Int>) {
        self.columns = columns
        self.mines = mines
    }

    var cells: Int { columns * Self.rows }
    var mineCount: Int { mines.isEmpty ? cells * 3 / 20 : mines.count }
    var unmarked: Int { mineCount - flags.count }

    func neighbors(_ index: Int) -> [Int] {
        let column = index % columns
        let row = index / columns
        var found: [Int] = []
        for y in max(0, row - 1)...min(Self.rows - 1, row + 1) {
            for x in max(0, column - 1)...min(columns - 1, column + 1) where x != column || y != row {
                found.append(y * columns + x)
            }
        }
        return found
    }

    func count(_ index: Int) -> Int { neighbors(index).filter(mines.contains).count }

    mutating func toggleFlag(_ index: Int) {
        guard outcome == .playing, !open.contains(index) else { return }
        if flags.remove(index) == nil { flags.insert(index) }
    }

    mutating func dig<Source: RandomNumberGenerator>(_ index: Int, using source: inout Source) {
        guard outcome == .playing, !open.contains(index), !flags.contains(index) else { return }
        if mines.isEmpty {
            let clear = Set(neighbors(index) + [index])
            mines = Set((0..<cells).filter { !clear.contains($0) }.shuffled(using: &source).prefix(mineCount))
        }
        if mines.contains(index) {
            outcome = .hit
            struck = index
            return
        }
        var waiting = [index]
        while let next = waiting.popLast() {
            guard open.insert(next).inserted else { continue }
            flags.remove(next)
            if count(next) == 0 { waiting += neighbors(next).filter { !open.contains($0) } }
        }
        if open.count == cells - mines.count {
            outcome = .cleared
            flags = mines
        }
    }
}

@MainActor
final class MineSession: ObservableObject {
    @Published private(set) var board: MineBoard
    @Published var flagging = false

    init(columns: Int = 8) { board = MineBoard(columns: columns) }

    func restart(columns: Int? = nil) {
        board = MineBoard(columns: columns ?? board.columns)
        flagging = false
    }

    func resize(_ wide: Bool) {
        let columns = wide ? 18 : 8
        if columns != board.columns { restart(columns: columns) }
    }

    func click(_ index: Int) {
        guard !flagging else { return mark(index) }
        var source = SystemRandomNumberGenerator()
        board.dig(index, using: &source)
    }

    func mark(_ index: Int) { board.toggleFlag(index) }
}

struct MinefieldCard: View {
    @ObservedObject var session: MineSession
    let wide: Bool
    @Environment(\.cardExtraHeight) private var extra
    private let foam = CardArtwork.color(0xdff3ff)
    private var board: MineBoard { session.board }

    var body: some View {
        GeometryReader { proxy in
            // A narrow panel keeps the squares large by moving the controls below them.
            if proxy.size.width < 190 {
                VStack(spacing: 4) {
                    field
                    HStack(spacing: 5) {
                        Text(title).font(.system(size: 11, weight: .medium))
                        Text(reading).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                        Spacer(minLength: 0)
                        flagButton(height: 15).frame(width: 34)
                        newButton(height: 15).frame(width: 34)
                    }
                    .frame(height: 15)
                }
            } else {
                HStack(spacing: 7) {
                    field
                    VStack(alignment: .leading, spacing: 5) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(title).font(.system(size: 11, weight: .medium))
                            Text(reading).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                                .minimumScaleFactor(0.7)
                        }
                        .accessibilityElement(children: .combine)
                        Spacer(minLength: 0)
                        flagButton(height: 21)
                        newButton(height: 21)
                    }
                    .frame(width: 43)
                }
            }
        }
        .lineLimit(1).monospacedDigit()
        .foregroundStyle(foam)
        .buttonStyle(.card)
        .padding(.horizontal, 9).padding(.bottom, 8)
        .onChange(of: wide, initial: true) { session.resize(wide) }
    }

    private var title: String { board.outcome == .playing ? "Mines" : "Result" }
    private var reading: String {
        switch board.outcome {
        case .playing: "\(board.unmarked)"
        case .cleared: "Clear!"
        case .hit: "Boom"
        }
    }

    private func flagButton(height: CGFloat) -> some View {
        Button { session.flagging.toggle() } label: {
            Text("Flag").font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, minHeight: height)
                .foregroundStyle(session.flagging ? CardArtwork.color(0x2b1600) : .white)
                .background(CardArtwork.color(session.flagging ? 0xffb13d : 0x28597a), in: RoundedRectangle(cornerRadius: 6))
        }
        .help("Click squares to flag them instead of digging. A right-click always flags.")
        .accessibilityAddTraits(session.flagging ? .isSelected : [])
    }

    private func newButton(height: CGFloat) -> some View {
        Button { session.restart() } label: {
            Text("New").font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, minHeight: height)
                .foregroundStyle(CardArtwork.color(0x123b57))
                .background(foam, in: RoundedRectangle(cornerRadius: 6))
        }
        .help("Start a new field").accessibilityLabel("New field")
    }

    private var field: some View {
        GeometryReader { proxy in
            let columns = board.columns
            let cell: CGFloat = max(1, min((proxy.size.width - 4) / CGFloat(columns), (proxy.size.height - 4) / CGFloat(MineBoard.rows)))
            // The width limits the squares, so a taller card stretches them to fill the field.
            let tall: CGFloat = extra > 0 ? max(cell, (proxy.size.height - 4) / CGFloat(MineBoard.rows)) : cell
            VStack(spacing: 0) {
                ForEach(0..<MineBoard.rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<columns, id: \.self) { column in square(row * columns + column, cell: cell, tall: tall) }
                    }
                }
            }
            .overlay {
                SecondaryClick { point in
                    let column = Int(point.x / cell)
                    let row = Int(point.y / tall)
                    guard (0..<columns).contains(column), (0..<MineBoard.rows).contains(row) else { return }
                    session.mark(row * columns + column)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(CardArtwork.color(0x071d2d), in: RoundedRectangle(cornerRadius: 7))
    }

    private func square(_ index: Int, cell: CGFloat, tall: CGFloat) -> some View {
        let open: Bool = board.open.contains(index)
        let mine: Bool = board.outcome == .hit && board.mines.contains(index)
        let flag: Bool = board.flags.contains(index) && !mine
        let count: Int = open ? board.count(index) : 0
        let place = "row \(index / board.columns + 1), column \(index % board.columns + 1)"
        return Button { session.click(index) } label: {
            ZStack {
                MineTile(open: open || mine, struck: board.struck == index)
                if mine {
                    MineArt().frame(width: cell * 0.78, height: cell * 0.78)
                } else if flag {
                    Image(systemName: "flag.fill").font(.system(size: cell * 0.5)).foregroundStyle(CardArtwork.color(0xffb13d))
                        .shadow(color: .black.opacity(0.4), radius: 0.5, y: 0.5)
                } else if count > 0 {
                    Text("\(count)").font(.system(size: cell * 0.62, weight: .bold)).foregroundStyle(Self.ink(count))
                }
            }
            .padding(0.5).frame(width: cell, height: tall).contentShape(Rectangle())
        }
        .accessibilityLabel((board.struck == index ? "Mine, the one you hit" : mine ? "Mine" : flag ? "Flagged" : !open ? "Covered" : count == 0 ? "Clear" : "\(count) nearby") + ", " + place)
        .accessibilityAction(named: "Flag") { session.mark(index) }
    }

    private static func ink(_ count: Int) -> Color {
        let shades: [UInt32] = [0x0a5fb5, 0x0f6b3c, 0xb3261e, 0x5b2a9d, 0x7a3b00]
        return CardArtwork.color(shades[min(count, shades.count) - 1])
    }
}

private struct MineTile: View {
    let open: Bool
    let struck: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        if struck {
            shape.fill(CardArtwork.color(0xff6a3d))
        } else if open {
            shape.fill(CardArtwork.color(0xcfe6f2))
        } else {
            shape.fill(LinearGradient(colors: [CardArtwork.color(0x5fa3c9), CardArtwork.color(0x2f6f97)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .black.opacity(0.3)],
                                                      startPoint: .top, endPoint: .bottom), lineWidth: 1)
                }
        }
    }
}

private struct MineArt: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 30, y: size.height / 30)
            let ink = CardArtwork.color(0x0a1118)
            var spikes = Path()
            for (a, b) in [((15, 2), (15, 28)), ((2, 15), (28, 15)), ((6, 6), (24, 24)), ((24, 6), (6, 24))] {
                spikes.move(to: CGPoint(x: a.0, y: a.1))
                spikes.addLine(to: CGPoint(x: b.0, y: b.1))
            }
            context.stroke(spikes, with: .color(ink), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: 6, y: 6, width: 18, height: 18)), with: .color(ink))
            context.fill(Path(ellipseIn: CGRect(x: 9.5, y: 9.5, width: 5, height: 5)), with: .color(.white))
        }
        .accessibilityHidden(true)
    }
}

/// Takes right-clicks and Control-clicks and lets every other event through to the buttons below.
private struct SecondaryClick: NSViewRepresentable {
    let action: (CGPoint) -> Void

    func makeNSView(context: Context) -> ClickView { ClickView() }
    func updateNSView(_ view: ClickView, context: Context) { view.action = action }

    final class ClickView: NSView {
        var action: (CGPoint) -> Void = { _ in }
        override var isFlipped: Bool { true }

        static func secondary(_ event: NSEvent?) -> Bool {
            guard let event else { return false }
            return event.type == .rightMouseDown || event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? {
            Self.secondary(NSApp.currentEvent) ? super.hitTest(point) : nil
        }
        override func rightMouseDown(with event: NSEvent) { action(convert(event.locationInWindow, from: nil)) }
        override func mouseDown(with event: NSEvent) {
            if Self.secondary(event) { rightMouseDown(with: event) } else { super.mouseDown(with: event) }
        }
        // Keeps the card's own menu from opening over the field.
        override func menu(for event: NSEvent) -> NSMenu? { nil }
    }
}
