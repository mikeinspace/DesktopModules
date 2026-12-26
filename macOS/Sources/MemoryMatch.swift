import SwiftUI

struct MemoryBoard: Equatable, Codable {
    static let pairs = 9
    enum Turn { case first, pair, miss }

    let deck: [String]
    private(set) var found: Set<String> = []
    private(set) var turns = 0
    /// One or two tiles that haven't been matched.
    private(set) var up: [Int] = []
    private enum CodingKeys: String, CodingKey { case deck, found, turns }

    init(deck: [String]) { self.deck = deck }

    init<Source: RandomNumberGenerator>(names: [String], using source: inout Source) {
        let chosen = names.shuffled(using: &source).prefix(Self.pairs)
        deck = (chosen + chosen).shuffled(using: &source)
    }

    /// Whether a saved game still makes sense.
    func fits(_ names: [String]) -> Bool {
        let counts = Dictionary(deck.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.count == Self.pairs && counts.allSatisfy { $0.value == 2 && names.contains($0.key) }
            && found.allSatisfy { counts[$0] != nil } && turns >= 0
    }

    var done: Bool { found.count == Self.pairs }
    func shows(_ tile: Int) -> Bool { up.contains(tile) || found.contains(deck[tile]) }

    /// Nothing when the tile can't be turned.
    @discardableResult mutating func flip(_ tile: Int) -> Turn? {
        guard deck.indices.contains(tile), up.count < 2, !shows(tile) else { return nil }
        up.append(tile)
        guard up.count == 2 else { return .first }
        turns += 1
        guard deck[up[0]] == deck[tile] else { return .miss }
        found.insert(deck[tile])
        up = []
        return .pair
    }

    mutating func turnBack() { up = [] }
}

@MainActor
final class MemorySession: ObservableObject {
    static let shared = MemorySession()
    static let preference = "MemoryMatch"
    @Published private(set) var board: MemoryBoard
    private let defaults: UserDefaults
    private let names: [String]
    private var waiting: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, names: [String] = PuzzleSet.shared.tiles.map(\.name)) {
        self.defaults = defaults
        self.names = names
        let saved: MemoryBoard? = PuzzleStore.read(Self.preference, from: defaults)
        var source = SystemRandomNumberGenerator()
        board = saved.flatMap { $0.fits(names) ? $0 : nil } ?? MemoryBoard(names: names, using: &source)
    }

    func flip(_ tile: Int) {
        // Turning another tile puts a missed pair back at once.
        if board.up.count == 2 { turnBack() }
        guard let turn = board.flip(tile) else { return }
        if turn == .miss {
            waiting = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.9))
                if !Task.isCancelled { self?.turnBack() }
            }
        }
        if turn == .pair { GameSound.play(board.done ? .puzzleSolved : GameSound.Tune(notes: [659, 880], gap: 0.08, length: 0.25)) }
        if turn != .first { save() }
    }

    func restart() {
        waiting?.cancel()
        var source = SystemRandomNumberGenerator()
        board = MemoryBoard(names: names, using: &source)
        save()
    }

    private func turnBack() {
        waiting?.cancel()
        board.turnBack()
    }

    private func save() { PuzzleStore.write(board, Self.preference, to: defaults) }
}

struct MemoryMatchCard: View {
    @ObservedObject private var session = MemorySession.shared
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.cardExtraHeight) private var extra
    private static let art: [String: [PuzzleShape]] = Dictionary(
        PuzzleSet.shared.tiles.map { ($0.name, $0.shapes.compactMap(PuzzleShape.init)) }, uniquingKeysWith: { first, _ in first })
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }
    private var board: MemoryBoard { session.board }

    var body: some View {
        HStack(alignment: .top, spacing: scale(scale.big ? 13 : 8)) {
            tiles
            score
        }
        .foregroundStyle(CardArtwork.puzzleInk(.memoryMatch))
        .buttonStyle(.card)
        .padding(.horizontal, scale(9)).padding(.bottom, scale(8))
    }

    private var tiles: some View {
        let gap: CGFloat = scale(scale.big ? 6 : 3)
        let size = CGSize(width: scale(scale.big ? 53.5 : 23.5), height: scale(scale.big ? 78.6 : 32))
        return VStack(spacing: gap) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: gap) { ForEach(0..<6, id: \.self) { tile(row * 6 + $0, size: size) } }
            }
        }
        .animation(motion && !reducedMotion ? .easeInOut(duration: 0.3) : nil, value: board)
    }

    @ViewBuilder private func tile(_ index: Int, size: CGSize) -> some View {
        if board.deck.indices.contains(index) {
            let name: String = board.deck[index]
            let shown: Bool = board.shows(index)
            let matched: Bool = board.found.contains(name)
            Button { session.flip(index) } label: {
                MemoryTile(turn: shown ? 1 : 0, matched: matched, art: Self.art[name] ?? [], scale: scale)
                    .frame(width: size.width, height: size.height).contentShape(Rectangle())
            }
            .accessibilityLabel("Tile \(index + 1), " + (shown ? name.lowercased() + (matched ? ", matched" : "") : "face down"))
        }
    }

    private var score: some View {
        VStack(alignment: .leading, spacing: 0) {
            reading("Pairs", "\(board.found.count)/\(MemoryBoard.pairs)")
            reading("Turns", "\(board.turns)").padding(.top, scale(scale.big ? 8 : 3))
            Spacer(minLength: 0)
            PuzzleButton(title: "New", ink: 0xffffff, paper: 0x5b1230, scale: scale, height: scale.big ? 36 : 22) { session.restart() }
                .help("Shuffle and start again")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func reading(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(scale.font(scale.big ? 15 : 11, .medium))
            Text(value).font(scale.font(scale.big ? 30 : 16, .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Turns over around its middle. `turn` goes from 0, face down, to 1.
private struct MemoryTile: View, Animatable {
    var turn: Double
    let matched: Bool
    let art: [PuzzleShape]
    let scale: PuzzleScale

    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: scale(scale.big ? 8 : 4.5))
        ZStack {
            if turn < 0.5 {
                shape.fill(CardArtwork.color(0x7d1b42))
                    .overlay { shape.strokeBorder(CardArtwork.color(0x9c3560), lineWidth: scale(1)) }
                MemoryDiamond().frame(width: scale(scale.big ? 36 : 15), height: scale(scale.big ? 36 : 15))
            } else {
                shape.fill(matched ? CardArtwork.color(0xffd9cd) : .white)
                    .overlay { if matched { shape.strokeBorder(CardArtwork.color(0xe98f78), lineWidth: scale(1)) } }
                PuzzleDrawing(shapes: art, side: 40).frame(width: scale(scale.big ? 46 : 20), height: scale(scale.big ? 46 : 20))
            }
        }
        .compositingGroup()
        .shadow(color: CardArtwork.color(0x4a0f27).opacity(matched ? 0 : 0.4), radius: scale(1), y: scale(1))
        .rotation3DEffect(.degrees(turn < 0.5 ? turn * 180 : (turn - 1) * 180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
    }
}

private struct MemoryDiamond: View {
    private static let outer = Path(drawing: "M15 2l13 13-13 13L2 15z")
    private static let inner = Path(drawing: "M15 9.5l5.5 5.5-5.5 5.5L9.5 15z")

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 30, y: size.height / 30)
            let color: GraphicsContext.Shading = .color(CardArtwork.color(0xffb7a3))
            context.stroke(Self.outer, with: color, lineWidth: 2.5)
            context.fill(Self.inner, with: color)
        }
        .accessibilityHidden(true)
    }
}
