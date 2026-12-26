import SwiftUI

/// A 6 by 6 sudoku. Its boxes are three across and two down.
struct MiniSudoku: Equatable, Codable {
    static let side = 6
    static let cells = side * side

    let givens: [Int]
    private(set) var values: [Int]
    private(set) var at: Int

    init(givens: [Int]) {
        self.givens = givens
        values = givens
        at = givens.firstIndex(of: 0) ?? 0
    }

    // MARK: Making one

    static func related(_ a: Int, _ b: Int) -> Bool {
        a != b && (a % side == b % side || a / side == b / side || (a / 12 == b / 12 && a % side / 3 == b % side / 3))
    }
    private static let peers: [[Int]] = (0..<cells).map { cell in (0..<cells).filter { related(cell, $0) } }

    /// Counts a grid's solutions, up to `limit`. With `keep`, the grid is left filled in with the last one found.
    static func solutions(_ grid: inout [Int], limit: Int = 2, order: [Int] = Array(1...6), keep: Bool = false) -> Int {
        var best = -1
        var choices: [Int] = []
        for cell in grid.indices where grid[cell] == 0 {
            let open = order.filter { digit in peers[cell].allSatisfy { grid[$0] != digit } }
            if best < 0 || open.count < choices.count { (best, choices) = (cell, open) }
        }
        guard best >= 0 else { return 1 }
        var found = 0
        for digit in choices {
            grid[best] = digit
            found += solutions(&grid, limit: limit - found, order: order, keep: keep)
            if found >= limit {
                if !keep { grid[best] = 0 }
                return found
            }
            grid[best] = 0
        }
        return found
    }

    /// Clears squares from a full grid for as long as only one answer is left.
    static func make<Source: RandomNumberGenerator>(givens: Int = 17, using source: inout Source) -> MiniSudoku {
        // A shuffled first row gives a different grid each time, and every first row has an answer.
        var grid: [Int] = Array(1...6).shuffled(using: &source) + Array(repeating: 0, count: cells - side)
        _ = solutions(&grid, limit: 1, order: Array(1...6).shuffled(using: &source), keep: true)
        var left = cells
        for cell in Array(0..<cells).shuffled(using: &source) where left > givens {
            let digit = grid[cell]
            grid[cell] = 0
            var trial = grid
            if solutions(&trial) == 1 { left -= 1 } else { grid[cell] = digit }
        }
        return MiniSudoku(givens: grid)
    }

    // MARK: Playing

    /// Whether saved progress still makes sense.
    var isSound: Bool {
        guard givens.count == Self.cells, values.count == Self.cells, (0..<Self.cells).contains(at),
              (givens + values).allSatisfy({ (0...6).contains($0) }), zip(givens, values).allSatisfy({ $0 == 0 || $0 == $1 }) else { return false }
        var trial = givens
        return Self.solutions(&trial) == 1
    }

    var left: Int { values.filter { $0 == 0 }.count }
    var solved: Bool { left == 0 && !values.indices.contains(where: clashes) }
    func clashes(_ cell: Int) -> Bool { values[cell] != 0 && Self.peers[cell].contains { values[$0] == values[cell] } }
    func placed(_ digit: Int) -> Bool { values.filter { $0 == digit }.count >= Self.side }

    mutating func pick(_ cell: Int) { if values.indices.contains(cell) { at = cell } }

    /// Placing the same number again takes it away.
    mutating func put(_ digit: Int) {
        guard givens[at] == 0, !solved else { return }
        values[at] = values[at] == digit ? 0 : digit
    }

    mutating func move(_ dx: Int, _ dy: Int) {
        let x = at % Self.side + dx, y = at / Self.side + dy
        if (0..<Self.side).contains(x), (0..<Self.side).contains(y) { at = y * Self.side + x }
    }
}

@MainActor
final class SudokuSession: ObservableObject {
    static let shared = SudokuSession()
    static let preference = "MiniSudoku"
    @Published private(set) var game: MiniSudoku
    /// The puzzle that New replaced, until another number goes in.
    @Published private(set) var replaced: MiniSudoku?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved: MiniSudoku? = PuzzleStore.read(Self.preference, from: defaults)
        var source = SystemRandomNumberGenerator()
        game = saved.flatMap { $0.isSound ? $0 : nil } ?? MiniSudoku.make(using: &source)
    }

    func restart() {
        let old: MiniSudoku? = game.solved || game.values == game.givens ? nil : game
        var source = SystemRandomNumberGenerator()
        let next = MiniSudoku.make(using: &source)
        change { $0 = next }
        replaced = old
    }

    func undoRestart() {
        guard let old = replaced else { return }
        change { $0 = old }
    }

    func pick(_ cell: Int) { game.pick(cell) }
    func put(_ digit: Int) { change { $0.put(digit) } }

    func press(_ key: PuzzleKey) {
        switch key {
        case .digit(let digit) where (1...6).contains(digit): if game.values[game.at] != digit { put(digit) }
        case .erase: put(0)
        case .move(let dx, let dy): game.move(dx, dy)
        default: break
        }
    }

    private func change(_ edit: (inout MiniSudoku) -> Void) {
        let before = game
        edit(&game)
        // A number on a printed square changes nothing, so Undo stays.
        guard game != before else { return }
        replaced = nil
        PuzzleStore.write(game, Self.preference, to: defaults)
        if game.solved, !before.solved { GameSound.play(.puzzleSolved) }
    }
}

struct MiniSudokuCard: View {
    let keepOpen: () -> Void
    @ObservedObject private var session = SudokuSession.shared
    @StateObject private var keys = PuzzleKeys()
    @Environment(\.cardExtraHeight) private var extra
    private static let dark: UInt32 = 0x24211a
    private static let blue: UInt32 = 0x1746b8
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }
    private var game: MiniSudoku { session.game }

    var body: some View {
        HStack(alignment: .top, spacing: scale(scale.big ? 12 : 8)) {
            board
            controls
        }
        .foregroundStyle(CardArtwork.puzzleInk(.sudoku))
        .buttonStyle(.card)
        .padding(.horizontal, scale(9)).padding(.bottom, scale(8))
    }

    private var board: some View {
        let side: CGFloat = scale(scale.big ? 248 : 102)
        let edge: CGFloat = scale(scale.big ? 2.5 : 1.5)
        let line: CGFloat = scale(scale.big ? 1 : 0.5)
        let width: CGFloat = (side - 3 * edge - 4 * line) / 6
        let height: CGFloat = (side - 4 * edge - 3 * line) / 6
        return VStack(spacing: edge) {
            ForEach(0..<3, id: \.self) { band in
                VStack(spacing: line) {
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: edge) {
                            ForEach(0..<2, id: \.self) { box in
                                HStack(spacing: line) {
                                    ForEach(0..<3, id: \.self) { column in
                                        square((band * 2 + row) * 6 + box * 3 + column, width: width, height: height)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(edge)
        .background(CardArtwork.color(Self.dark))
        .clipShape(RoundedRectangle(cornerRadius: scale(scale.big ? 8 : 5)))
        .background { PuzzleKeyCatcher(keys: keys) { session.press($0) } }
    }

    private func square(_ index: Int, width: CGFloat, height: CGFloat) -> some View {
        let digit: Int = game.values[index]
        let given: Bool = game.givens[index] != 0
        let clash: Bool = game.clashes(index)
        let chosen: Bool = !game.solved && index == game.at
        let ink: UInt32 = chosen ? 0xffffff : clash ? 0xb8180c : given ? Self.dark : Self.blue
        return Button {
            session.pick(index)
            keepOpen()
            keys.take()
        } label: {
            Text(digit == 0 ? "" : "\(digit)").font(scale.font(scale.big ? 27 : 12, given ? .bold : .semibold))
                .foregroundStyle(CardArtwork.color(ink))
                .frame(width: width, height: height)
                .background(CardArtwork.color(paper(index, chosen: chosen, clash: clash)))
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Row \(index / 6 + 1), column \(index % 6 + 1), " + (digit == 0 ? "empty" : "\(digit)") + (clash ? ", clash" : ""))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func paper(_ index: Int, chosen: Bool, clash: Bool) -> UInt32 {
        if game.solved { return 0xd3f2d2 }
        if chosen { return Self.blue }
        if clash { return 0xffd3cc }
        return MiniSudoku.related(index, game.at) ? 0xfff0bf : 0xffffff
    }

    private var status: String {
        if game.solved { return "Solved!" }
        return game.values.indices.contains(where: game.clashes) ? "Two numbers clash" : "\(game.left) to go"
    }

    private var controls: some View {
        let gap: CGFloat = scale.big ? 6 : 4
        let height: CGFloat = scale.big ? 32 : 22
        return VStack(spacing: scale(gap)) {
            ForEach([1, 4], id: \.self) { start in
                HStack(spacing: scale(gap)) { ForEach(start..<start + 3, id: \.self) { numberKey($0) } }
            }
            if scale.big { Text(status).font(scale.font(15, .medium)).lineLimit(1).frame(maxHeight: .infinity) }
            HStack(spacing: scale(gap)) {
                PuzzleButton(title: game.solved ? "Solved!" : "Erase", ink: 0xffffff, paper: Self.dark, scale: scale, height: height) { session.put(0) }
                if session.replaced == nil {
                    PuzzleButton(title: "New", ink: 0xffffff, paper: Self.dark, scale: scale, height: height) { session.restart() }
                        .help("Start another sudoku")
                } else {
                    PuzzleButton(title: "Undo", ink: 0xffffff, paper: Self.dark, scale: scale, height: height) { session.undoRestart() }
                        .help("Go back to the last sudoku")
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func numberKey(_ digit: Int) -> some View {
        let placed: Bool = game.placed(digit)
        return Button { session.put(digit) } label: {
            Text("\(digit)").font(scale.font(scale.big ? 28 : 15, .bold))
                .foregroundStyle(CardArtwork.color(placed ? 0x5c4300 : Self.blue))
                .frame(maxWidth: .infinity, maxHeight: scale.big ? scale(60) : .infinity)
                .background(CardArtwork.color(placed ? 0xe9ae1c : 0xfff8e0), in: RoundedRectangle(cornerRadius: scale(scale.big ? 9 : 6)))
                .contentShape(Rectangle())
        }
        .accessibilityLabel("\(digit)" + (placed ? ", all placed" : ""))
    }
}
