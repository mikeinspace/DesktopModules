import SwiftUI

/// A match-three board. Every settled board has no match on it and at least one move left.
struct SweetBoard: Equatable {
    static let rows = 5

    enum Sweet: Int, CaseIterable {
        case humbug, lemon, lime, twist, jelly

        var name: String {
            switch self {
            case .humbug: "Red humbug"
            case .lemon: "Lemon drop"
            case .lime: "Lime hexagon"
            case .twist: "Blue twist"
            case .jelly: "Violet jelly"
            }
        }
    }

    struct Tile: Identifiable, Equatable {
        let id: Int
        var sweet: Sweet
    }

    let columns: Int
    private(set) var tiles: [Tile] = []
    private var made = 0

    init<Source: RandomNumberGenerator>(columns: Int, using source: inout Source) {
        self.columns = columns
        deal(using: &source)
    }

    /// Lays out known sweets, for tests.
    init(columns: Int, sweets: [Sweet]) {
        self.columns = columns
        for sweet in sweets { tiles.append(newTile(sweet)) }
    }

    private mutating func newTile(_ sweet: Sweet) -> Tile {
        made += 1
        return Tile(id: made, sweet: sweet)
    }

    mutating func deal<Source: RandomNumberGenerator>(using source: inout Source) {
        repeat {
            tiles.removeAll(keepingCapacity: true)
            for _ in 0..<(columns * Self.rows) { tiles.append(newTile(Self.random(&source))) }
        } while !matches().isEmpty || !hasMove
    }

    private static func random<Source: RandomNumberGenerator>(_ source: inout Source) -> Sweet {
        Sweet.allCases.randomElement(using: &source) ?? .humbug
    }

    /// Positions that belong to a line of three or more.
    func matches() -> Set<Int> {
        var found = Set<Int>()
        for index in tiles.indices {
            let column = index % columns
            let row = index / columns
            let sweet = tiles[index].sweet
            if column + 2 < columns, tiles[index + 1].sweet == sweet, tiles[index + 2].sweet == sweet {
                found.formUnion([index, index + 1, index + 2])
            }
            if row + 2 < Self.rows, tiles[index + columns].sweet == sweet, tiles[index + 2 * columns].sweet == sweet {
                found.formUnion([index, index + columns, index + 2 * columns])
            }
        }
        return found
    }

    func adjacent(_ a: Int, _ b: Int) -> Bool {
        guard tiles.indices.contains(a), tiles.indices.contains(b) else { return false }
        if abs(a - b) == columns { return true }
        return abs(a - b) == 1 && a / columns == b / columns
    }

    mutating func swap(_ a: Int, _ b: Int) { tiles.swapAt(a, b) }

    func matchesAfterSwapping(_ a: Int, _ b: Int) -> Bool {
        guard adjacent(a, b), tiles[a].sweet != tiles[b].sweet else { return false }
        var next = self
        next.swap(a, b)
        return !next.matches().isEmpty
    }

    var hasMove: Bool {
        tiles.indices.contains { matchesAfterSwapping($0, $0 + 1) || matchesAfterSwapping($0, $0 + columns) }
    }

    /// Removes sweets, drops the ones above and tops up each column.
    mutating func remove<Source: RandomNumberGenerator>(_ gone: Set<Int>, using source: inout Source) {
        var next = tiles
        for column in 0..<columns {
            var kept: [Tile] = []
            for row in 0..<Self.rows {
                let index = row * columns + column
                if !gone.contains(index) { kept.append(tiles[index]) }
            }
            let missing = Self.rows - kept.count
            for row in 0..<Self.rows {
                next[row * columns + column] = row < missing ? newTile(Self.random(&source)) : kept[row - missing]
            }
        }
        tiles = next
    }
}

@MainActor
final class SweetSession: ObservableObject {
    static let round = 20
    @Published private(set) var board: SweetBoard
    @Published private(set) var selected: Int?
    @Published private(set) var clearing: Set<Int> = []
    @Published private(set) var score = 0
    @Published private(set) var moves = SweetSession.round
    @Published private(set) var best: Int
    private(set) var busy = false
    var animated = true
    private var work: Task<Void, Never>?
    private let defaults: UserDefaults
    private let key = "BoiledSweetsBest"

    var over: Bool { moves == 0 && !busy }

    init(columns: Int = 8, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        best = defaults.integer(forKey: key)
        var source = SystemRandomNumberGenerator()
        board = SweetBoard(columns: columns, using: &source)
    }

    func restart(columns: Int? = nil) {
        work?.cancel()
        busy = false
        selected = nil
        clearing = []
        score = 0
        moves = Self.round
        best = max(best, defaults.integer(forKey: key))
        var source = SystemRandomNumberGenerator()
        board = SweetBoard(columns: columns ?? board.columns, using: &source)
    }

    func resize(_ wide: Bool) {
        let columns = wide ? 20 : 8
        if columns != board.columns { restart(columns: columns) }
    }

    func tap(_ index: Int) {
        guard !busy, moves > 0 else { return }
        guard let first = selected else { selected = index; return }
        if first == index {
            selected = nil
        } else if board.adjacent(first, index) {
            swap(first, index)
        } else {
            selected = index
        }
    }

    func swap(_ a: Int, _ b: Int) {
        guard !busy, moves > 0, board.adjacent(a, b) else { return }
        selected = nil
        busy = true
        let good = board.matchesAfterSwapping(a, b)
        if good { moves -= 1 }
        change(0.16) { self.board.swap(a, b) }
        work = Task { [weak self] in
            await self?.settle(undoing: good ? nil : (a, b))
        }
    }

    private func change(_ duration: Double, _ update: () -> Void) {
        withAnimation(animated ? .easeInOut(duration: duration) : nil, update)
    }

    private func settle(undoing swap: (Int, Int)?) async {
        try? await Task.sleep(for: .milliseconds(190))
        guard !Task.isCancelled else { return }
        if let swap {
            change(0.16) { board.swap(swap.0, swap.1) }
            busy = false
            return
        }
        var chain = 1
        var source = SystemRandomNumberGenerator()
        while true {
            let found = board.matches()
            if found.isEmpty { break }
            score += found.count * 10 * chain
            chain += 1
            change(0.16) { clearing = found }
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            change(0.20) {
                clearing = []
                board.remove(found, using: &source)
            }
            try? await Task.sleep(for: .milliseconds(240))
            guard !Task.isCancelled else { return }
        }
        if !board.hasMove { change(0.2) { board.deal(using: &source) } }
        // The Island and each desktop module play separate rounds with one saved best.
        best = max(score, best, defaults.integer(forKey: key))
        defaults.set(best, forKey: key)
        busy = false
        objectWillChange.send()
    }
}

/// Drawn on a 38-unit square. Each sweet has its own outline, so color is never the only clue.
private struct SweetOutline: Shape {
    let sweet: SweetBoard.Sweet

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch sweet {
        case .humbug:
            path.addEllipse(in: CGRect(x: 4, y: 4, width: 30, height: 30))
        case .lemon:
            path.addLines([CGPoint(x: 19, y: 3), CGPoint(x: 34, y: 19), CGPoint(x: 19, y: 35), CGPoint(x: 4, y: 19)])
            path.closeSubpath()
        case .lime:
            path.addLines([CGPoint(x: 11, y: 5), CGPoint(x: 27, y: 5), CGPoint(x: 35, y: 19), CGPoint(x: 27, y: 33),
                           CGPoint(x: 11, y: 33), CGPoint(x: 3, y: 19)])
            path.closeSubpath()
        case .twist:
            path.move(to: CGPoint(x: 10, y: 13))
            path.addLine(to: CGPoint(x: 2, y: 8))
            path.addLine(to: CGPoint(x: 2, y: 30))
            path.addLine(to: CGPoint(x: 10, y: 25))
            path.addQuadCurve(to: CGPoint(x: 28, y: 25), control: CGPoint(x: 19, y: 34))
            path.addLine(to: CGPoint(x: 36, y: 30))
            path.addLine(to: CGPoint(x: 36, y: 8))
            path.addLine(to: CGPoint(x: 28, y: 13))
            path.addQuadCurve(to: CGPoint(x: 10, y: 13), control: CGPoint(x: 19, y: 4))
            path.closeSubpath()
        case .jelly:
            path.addRoundedRect(in: CGRect(x: 5, y: 5, width: 28, height: 28), cornerSize: CGSize(width: 6, height: 6))
        }
        return path.applying(CGAffineTransform(scaleX: rect.width / 38, y: rect.height / 38))
    }
}

private struct SweetMark: Shape {
    let sweet: SweetBoard.Sweet

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch sweet {
        case .humbug:
            path.move(to: CGPoint(x: 10, y: 25))
            path.addQuadCurve(to: CGPoint(x: 24, y: 10), control: CGPoint(x: 21, y: 21))
            path.move(to: CGPoint(x: 17, y: 31))
            path.addQuadCurve(to: CGPoint(x: 30, y: 18), control: CGPoint(x: 27, y: 27))
        case .lemon:
            path.addLines([CGPoint(x: 14, y: 25), CGPoint(x: 19, y: 30), CGPoint(x: 29, y: 19)])
        case .lime:
            path.addLines([CGPoint(x: 13, y: 27), CGPoint(x: 25, y: 27), CGPoint(x: 30, y: 19)])
        case .twist:
            path.move(to: CGPoint(x: 15, y: 26))
            path.addQuadCurve(to: CGPoint(x: 23, y: 12), control: CGPoint(x: 20, y: 19))
        case .jelly:
            path.addLines([CGPoint(x: 13, y: 27), CGPoint(x: 27, y: 27), CGPoint(x: 27, y: 15)])
        }
        return path.applying(CGAffineTransform(scaleX: rect.width / 38, y: rect.height / 38))
    }
}

private struct SweetView: View {
    let sweet: SweetBoard.Sweet
    let size: CGFloat

    private var colors: (UInt32, UInt32, UInt32) {
        switch sweet {
        case .humbug: (0xff5c6e, 0xc91b37, 0x8f1024)
        case .lemon: (0xffdf5e, 0xf5ae0c, 0xa56a00)
        case .lime: (0x86e68a, 0x3fae4c, 0x1f7a32)
        case .twist: (0x74c3ff, 0x2388e6, 0x0f4f98)
        case .jelly: (0xc095ff, 0x8848ea, 0x5423a8)
        }
    }

    var body: some View {
        let (light, deep, edge) = colors
        let outline = SweetOutline(sweet: sweet)
        let unit: CGFloat = size / 38
        ZStack {
            outline.fill(LinearGradient(colors: [CardArtwork.color(light), CardArtwork.color(deep)],
                                        startPoint: .top, endPoint: .bottom))
            outline.stroke(CardArtwork.color(edge), style: StrokeStyle(lineWidth: 2 * unit, lineJoin: .round))
            SweetMark(sweet: sweet)
                .stroke(.white.opacity(0.62), style: StrokeStyle(lineWidth: 3.2 * unit, lineCap: .round, lineJoin: .round))
            Capsule().fill(.white.opacity(0.85))
                .frame(width: 8 * unit, height: 3 * unit)
                .rotationEffect(.degrees(-28))
                .offset(x: -5 * unit, y: -8 * unit)
        }
        .frame(width: size, height: size)
    }
}

struct BoiledSweetsCard: View {
    @ObservedObject var session: SweetSession
    let wide: Bool
    var interaction: (Bool) -> Void = { _ in }
    @State private var pressed: Int?
    @State private var dragged = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.cardExtraHeight) private var extra
    private let pink = CardArtwork.color(0xffd9e4)

    var body: some View {
        GeometryReader { proxy in
            // A narrow panel keeps the sweets large by moving the score below them.
            if proxy.size.width < 190 {
                VStack(spacing: 4) {
                    playfield
                    HStack(spacing: 6) {
                        tally("Score", session.score)
                        tally("Moves", session.moves)
                        Spacer(minLength: 0)
                        newRound(height: 15).frame(width: 36)
                    }
                    .frame(height: 15)
                }
            } else {
                HStack(spacing: 7) {
                    playfield
                    VStack(alignment: .leading, spacing: 3) {
                        metric("SCORE", session.score)
                        metric("MOVES", session.moves)
                        Spacer(minLength: 0)
                        newRound(height: 20)
                    }
                    .frame(width: 46)
                }
            }
        }
        .padding(.horizontal, 9).padding(.bottom, 8)
        .onChange(of: wide, initial: true) { session.resize(wide) }
        .onChange(of: motion && !reducedMotion, initial: true) { session.animated = motion && !reducedMotion }
    }

    private func newRound(height: CGFloat) -> some View {
        Button { session.restart() } label: {
            Text("New").font(.system(size: 11, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: height)
                .foregroundStyle(CardArtwork.color(0x55102f))
                .background(pink, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.card).help("Start a new round").accessibilityLabel("New round")
    }

    private func tally(_ name: String, _ value: Int) -> some View {
        HStack(spacing: 3) {
            Text(name).font(.system(size: 11, weight: .medium)).fadedText(0.85, pink)
            Text(value.formatted()).font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    private func metric(_ name: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.system(size: 11, weight: .bold, design: .monospaced)).fadedText(0.8, pink)
            Text(value.formatted()).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.65).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var playfield: some View {
        GeometryReader { proxy in
            let columns = CGFloat(session.board.columns)
            let rows = CGFloat(SweetBoard.rows)
            let cell: CGFloat = max(1, min(proxy.size.width / columns, proxy.size.height / rows))
            // The width limits the sweets, so a taller card sets their rows further apart.
            let tall: CGFloat = max(cell, min(cell + extra / rows, proxy.size.height / rows))
            board(cell: CGSize(width: cell, height: tall))
                .frame(width: cell * columns, height: tall * rows)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay { if session.over { summary } }
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(CardArtwork.color(0x330a1d), in: RoundedRectangle(cornerRadius: 7))
        .help("Swap two neighbors to line up three or more. Drag a sweet, or click one and then the other.")
    }

    private func board(cell: CGSize) -> some View {
        let columns = session.board.columns
        return ZStack(alignment: .topLeading) {
            ForEach(Array(session.board.tiles.enumerated()), id: \.element.id) { index, tile in
                sweet(tile, at: index, cell: cell)
                    .position(x: (CGFloat(index % columns) + 0.5) * cell.width, y: (CGFloat(index / columns) + 0.5) * cell.height)
            }
        }
        .contentShape(Rectangle())
        .gesture(swapGesture(cell: cell))
    }

    private func sweet(_ tile: SweetBoard.Tile, at index: Int, cell: CGSize) -> some View {
        let chosen: Bool = session.selected == index || pressed == index
        let scale: CGFloat = session.clearing.contains(index) ? 0.01 : chosen ? 1.08 : 1
        let place = "row \(index / session.board.columns + 1), column \(index % session.board.columns + 1)"
        return SweetView(sweet: tile.sweet, size: cell.width * 0.9)
            .scaleEffect(scale)
            .frame(width: cell.width, height: cell.height)
            .background { if chosen { RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.34)) } }
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement()
            .accessibilityLabel("\(tile.sweet.name), \(place)")
            .accessibilityAddTraits(session.selected == index ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { session.tap(index) }
    }

    private func swapGesture(cell: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { event in
                if pressed == nil && !dragged {
                    pressed = position(event.startLocation, cell: cell)
                    interaction(true)
                }
                guard let from = pressed, !dragged else { return }
                let move = event.translation
                guard max(abs(move.width), abs(move.height)) > cell.width * 0.55 else { return }
                dragged = true
                pressed = nil
                let columns = session.board.columns
                let column = from % columns
                if abs(move.width) > abs(move.height) {
                    let next = column + (move.width > 0 ? 1 : -1)
                    if (0..<columns).contains(next) { session.swap(from, from - column + next) }
                } else {
                    session.swap(from, from + (move.height > 0 ? columns : -columns))
                }
            }
            .onEnded { _ in
                if let pressed, !dragged { session.tap(pressed) }
                pressed = nil
                dragged = false
                interaction(false)
            }
    }

    private func position(_ point: CGPoint, cell: CGSize) -> Int? {
        let column = Int(point.x / cell.width)
        let row = Int(point.y / cell.height)
        guard (0..<session.board.columns).contains(column), (0..<SweetBoard.rows).contains(row) else { return nil }
        return row * session.board.columns + column
    }

    private var summary: some View {
        VStack(spacing: 2) {
            Text("Round over").fontWeight(.bold).foregroundStyle(pink)
            Text("Best " + session.best.formatted()).font(.system(size: 11)).foregroundStyle(.white)
        }
        .font(.system(size: 11, design: .rounded)).padding(6)
        .background(.black.opacity(0.76), in: RoundedRectangle(cornerRadius: 6))
    }
}
