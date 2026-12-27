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

        /// Its picture in `Resources/Scenes`. The shadow is beside it, with `Shade` after the name.
        var picture: String {
            switch self {
            case .humbug: "SweetHumbug"
            case .lemon: "SweetLemon"
            case .lime: "SweetLime"
            case .twist: "SweetTwist"
            case .jelly: "SweetJelly"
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

    /// A matched sweet that is breaking up.
    struct Burst: Identifiable {
        let id: Int
        let sweet: SweetBoard.Sweet
        let index: Int
    }

    @Published private(set) var board: SweetBoard
    @Published private(set) var selected: Int?
    @Published private(set) var clearing: Set<Int> = []
    @Published private(set) var bursts: [Burst] = []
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
        bursts = []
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
            if animated { bursts = found.sorted().map { Burst(id: board.tiles[$0].id, sweet: board.tiles[$0].sweet, index: $0) } }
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
        bursts = []
        if !board.hasMove { change(0.2) { board.deal(using: &source) } }
        // The Island and each desktop module play separate rounds with one saved best.
        best = max(score, best, defaults.integer(forKey: key))
        defaults.set(best, forKey: key)
        busy = false
        objectWillChange.send()
    }
}

/// A sweet, rendered from straight above. Each has its own outline, so color is never the only clue.
private struct SweetView: View {
    let sweet: SweetBoard.Sweet
    let size: CGFloat
    /// No two lie quite the same way.
    let turn: Double
    private static let pictures = SweetBoard.Sweet.allCases.map { ScenePicture.image($0.picture) }
    private static let shades = SweetBoard.Sweet.allCases.map { ScenePicture.image($0.picture + "Shade") }

    var body: some View {
        // The pictures leave room for the shadow.
        let side: CGFloat = size * 1.24
        ZStack {
            Self.shades[sweet.rawValue]?.resizable().interpolation(.high)
            Self.pictures[sweet.rawValue]?.resizable().interpolation(.high).rotationEffect(.degrees(turn))
        }
        .frame(width: side, height: side)
        .frame(width: size, height: size)
    }
}

/// The pieces of a matched sweet.
private struct SweetShatter: View {
    let burst: SweetSession.Burst
    let size: CGFloat
    @State private var flown = false

    private var colors: [Color] {
        let (light, deep): (UInt32, UInt32) = switch burst.sweet {
        case .humbug: (0xff6a78, 0xb30a22)
        case .lemon: (0xffe45c, 0xd99a00)
        case .lime: (0x7df07a, 0x178a2c)
        case .twist: (0x6cbcff, 0x0f55c0)
        case .jelly: (0xcf9bff, 0x6320c0)
        }
        return [.white, CardArtwork.color(light), CardArtwork.color(deep)]
    }

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { piece in shard(piece) }
        }
        .onAppear { withAnimation(.easeOut(duration: 0.42)) { flown = true } }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func shard(_ piece: Int) -> some View {
        // Steady numbers from the tile and piece stand in for chance.
        let mix = Double((burst.id &* 31 &+ piece &* 17) % 23) / 23
        let way: Double = (Double(piece) + mix) * .pi / 4
        let far: CGFloat = size * (0.35 + 0.55 * CGFloat(mix))
        let side: CGFloat = size * (0.12 + 0.12 * CGFloat(1 - mix))
        return SweetShard().fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: side, height: side)
            .rotationEffect(.degrees(flown ? 260 * mix - 130 : 0))
            .offset(x: flown ? cos(way) * far : 0, y: flown ? sin(way) * far + size * 0.3 : 0)
            .opacity(flown ? 0 : 1)
    }
}

private struct SweetShard: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines([CGPoint(x: 0, y: 0.35), CGPoint(x: 0.6, y: 0), CGPoint(x: 1, y: 0.6), CGPoint(x: 0.35, y: 0.9)]
                .map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) })
            path.closeSubpath()
        }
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
    private static let marble = ScenePicture.image("Marble")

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
                HStack(spacing: 6) {
                    playfield
                    VStack(alignment: .leading, spacing: 3) {
                        metric("Score", session.score)
                        metric("Moves", session.moves)
                        Spacer(minLength: 0)
                        newRound(height: 23)
                    }
                    .frame(width: 43)
                }
            }
        }
        .padding(.leading, 7).padding(.trailing, 6).padding(.top, -3).padding(.bottom, 7)
        .onChange(of: wide, initial: true) { session.resize(wide) }
        .onChange(of: motion && !reducedMotion, initial: true) { session.animated = motion && !reducedMotion }
    }

    private func newRound(height: CGFloat) -> some View {
        Button { session.restart() } label: {
            Text("New").font(.system(size: 11, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: height)
                .foregroundStyle(CardArtwork.color(0x5b0e30))
                .background { gloss }
        }
        .buttonStyle(.card).help("Start a new round").accessibilityLabel("New round")
    }

    private var gloss: some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        let sugar = [CardArtwork.color(0xffc4d8), CardArtwork.color(0xf78fb4), CardArtwork.color(0xffb7cf)]
        return shape.fill(LinearGradient(colors: sugar, startPoint: .top, endPoint: .bottom))
            .overlay {
                shape.fill(LinearGradient(colors: [.white.opacity(0.85), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45)))
            }
            .shadow(color: CardArtwork.color(0x14000a).opacity(0.55), radius: 1.5, y: 1.5)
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
            Text(name).font(.system(size: 11, weight: .semibold)).fadedText(0.9, pink)
            Text(value.formatted()).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.65).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var playfield: some View {
        GeometryReader { proxy in
            let columns = CGFloat(session.board.columns)
            let rows = CGFloat(SweetBoard.rows)
            // The slab shows around the sweets.
            let width: CGFloat = proxy.size.width - 6, height: CGFloat = proxy.size.height - 6
            let cell: CGFloat = max(1, min(width / columns, height / rows))
            // The width limits the sweets, so a taller card sets their rows further apart.
            let tall: CGFloat = max(cell, min(cell + extra / rows, height / rows))
            board(cell: CGSize(width: cell, height: tall))
                .frame(width: cell * columns, height: tall * rows)
                .overlay { if session.over { summary } }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .background { Self.marble?.resizable().scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .background { slab }
        .help("Swap two neighbors to line up three or more. Drag a sweet, or click one and then the other.")
    }

    /// The marble's edge, under its polished face.
    private var slab: some View {
        RoundedRectangle(cornerRadius: 5).fill(CardArtwork.color(0xa89c9d)).offset(y: 1.5)
            .shadow(color: CardArtwork.color(0x14000a).opacity(0.6), radius: 4, y: 3)
    }

    private func board(cell: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(session.board.tiles.enumerated()), id: \.element.id) { index, tile in
                sweet(tile, at: index, cell: cell)
                    .position(center(of: index, cell: cell))
            }
            ForEach(session.bursts) { burst in
                SweetShatter(burst: burst, size: cell.width).position(center(of: burst.index, cell: cell))
            }
        }
        .contentShape(Rectangle())
        .gesture(swapGesture(cell: cell))
    }

    private func center(of index: Int, cell: CGSize) -> CGPoint {
        let columns = session.board.columns
        return CGPoint(x: (CGFloat(index % columns) + 0.5) * cell.width, y: (CGFloat(index / columns) + 0.5) * cell.height)
    }

    private func sweet(_ tile: SweetBoard.Tile, at index: Int, cell: CGSize) -> some View {
        let chosen: Bool = session.selected == index || pressed == index
        let scale: CGFloat = session.clearing.contains(index) ? 0.01 : chosen ? 1.12 : 1
        let place = "row \(index / session.board.columns + 1), column \(index % session.board.columns + 1)"
        return SweetView(sweet: tile.sweet, size: cell.width, turn: Double(tile.id * 37 % 15 - 7))
            .scaleEffect(scale)
            .frame(width: cell.width, height: cell.height)
            .background { if chosen { halo(cell.width) } }
            .zIndex(chosen ? 1 : 0)
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement()
            .accessibilityLabel("\(tile.sweet.name), \(place)")
            .accessibilityAddTraits(session.selected == index ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { session.tap(index) }
    }

    private func halo(_ size: CGFloat) -> some View {
        let red = CardArtwork.color(0xd61c60)
        return Circle().fill(RadialGradient(colors: [red.opacity(0.75), red.opacity(0.75), red.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.64))
            .frame(width: size * 1.28, height: size * 1.28)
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
