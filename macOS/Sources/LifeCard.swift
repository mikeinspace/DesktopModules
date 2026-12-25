import SwiftUI

struct LifeBoard: Equatable {
    let columns: Int
    let rows = 12
    var live = Set<Int>()

    func index(_ x: Int, _ y: Int) -> Int {
        ((y + rows) % rows) * columns + (x + columns) % columns
    }

    mutating func advance() {
        var counts = [Int](repeating: 0, count: columns * rows)
        for cell in live {
            for dy in -1...1 {
                for dx in -1...1 where dx != 0 || dy != 0 {
                    counts[index(cell % columns + dx, cell / columns + dy)] += 1
                }
            }
        }
        live = Set(counts.indices.filter { counts[$0] == 3 || (counts[$0] == 2 && live.contains($0)) })
    }

    func resized(_ width: Int) -> Self {
        var output = Self(columns: width)
        for cell in live {
            let x = cell % columns + (width - columns) / 2
            if (0..<width).contains(x) { output.live.insert(output.index(x, cell / columns)) }
        }
        return output
    }

    enum Pattern: String, CaseIterable {
        case garden = "Starter mix", glider = "Glider", pentomino = "R-pentomino", random = "Random", empty = "Clear grid"
    }

    static func make(_ pattern: Pattern, columns: Int) -> Self {
        var board = Self(columns: columns)
        func stamp(_ x: Int, _ y: Int, _ lines: [String]) {
            for (dy, row) in lines.enumerated() {
                for (dx, value) in row.enumerated() where value == "*" {
                    board.live.insert(board.index(x + dx, y + dy))
                }
            }
        }
        let glider = [".*.", "..*", "***"]
        switch pattern {
        case .garden:
            stamp(columns / 5 - 1, 2, glider)
            stamp(columns / 2 - 3, 3, ["....*.", "**..**", "**.**.", "..*..."])
            stamp(columns * 4 / 5 - 2, 5, ["**..", "**..", "..**", "..**"])
        case .glider: stamp(columns / 2 - 1, 4, glider)
        case .pentomino: stamp(columns / 2 - 1, 4, [".**", "**.", ".*."])
        case .random: board.live = Set((0..<(columns * board.rows)).filter { _ in Int.random(in: 0..<4) == 0 })
        case .empty: break
        }
        return board
    }
}

@MainActor
final class LifeSession: ObservableObject {
    @Published private(set) var board = LifeBoard.make(.garden, columns: 34)
    @Published private(set) var generation = 0
    @Published var playing = false
    private var seed = LifeBoard.make(.garden, columns: 34)

    func load(_ pattern: LifeBoard.Pattern) {
        seed = .make(pattern, columns: board.columns)
        reset()
    }

    func reset() {
        playing = false
        generation = 0
        board = seed
    }

    func resize(_ wide: Bool) {
        let width = wide ? 74 : 34
        guard width != board.columns else { return }
        board = board.resized(width)
        seed = seed.resized(width)
    }

    func paint(_ cell: Int, alive: Bool) {
        playing = false
        if alive { board.live.insert(cell) } else { board.live.remove(cell) }
        seed = board
        generation = 0
    }

    func step() {
        let before = board
        board.advance()
        generation += 1
        if board == before || board.live.isEmpty { playing = false }
    }
}

struct LifeCard: View {
    @ObservedObject var session: LifeSession
    let wide: Bool
    @State private var previous: Int?
    @State private var adding = true
    private let lime = CardArtwork.color(0xc7ff83)

    var body: some View {
        VStack(spacing: 3) {
            GeometryReader { proxy in
                let board = session.board
                Canvas { context, size in
                    let w = size.width / CGFloat(board.columns)
                    let h = size.height / CGFloat(board.rows)
                    for cell in 0..<(board.columns * board.rows) {
                        let active = board.live.contains(cell)
                        let rect = CGRect(x: CGFloat(cell % board.columns) * w, y: CGFloat(cell / board.columns) * h,
                                          width: w, height: h).insetBy(dx: 0.6, dy: 0.6)
                        context.fill(Path(roundedRect: rect, cornerRadius: 1),
                                     with: .color(active ? lime : .white.opacity(0.10)))
                    }
                }
                .background(.black.opacity(0.35))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                    guard proxy.size.width > 0, proxy.size.height > 0 else { return }
                    let x = Int(event.location.x / proxy.size.width * CGFloat(board.columns))
                    let y = Int(event.location.y / proxy.size.height * CGFloat(board.rows))
                    guard (0..<board.columns).contains(x), (0..<board.rows).contains(y) else { return }
                    let cell = board.index(x, y)
                    if previous == nil { adding = !board.live.contains(cell) }
                    guard previous != cell else { return }
                    let start = previous ?? cell
                    let dx = x - start % board.columns
                    let dy = y - start / board.columns
                    let steps = max(1, abs(dx), abs(dy))
                    for i in 1...steps {
                        let px = start % board.columns + Int((Double(dx * i) / Double(steps)).rounded())
                        let py = start / board.columns + Int((Double(dy * i) / Double(steps)).rounded())
                        session.paint(board.index(px, py), alive: adding)
                    }
                    previous = cell
                }.onEnded { _ in previous = nil })
                .dragArea()
                .help("Click or drag to draw. Start on a live cell to erase.")
                .accessibilityLabel("Conway’s Game of Life, \(board.live.count) live cells")
            }
            HStack(spacing: 3) {
                control(session.playing ? "pause.fill" : "play.fill", session.playing ? "Pause" : "Play") {
                    session.playing.toggle()
                }.foregroundStyle(lime)
                control("forward.end.fill", "Next generation") { session.playing = false; session.step() }
                control("arrow.counterclockwise", "Reset to starting pattern", action: session.reset)
                control("trash", "Clear grid") { session.load(.empty) }
                Menu {
                    ForEach(LifeBoard.Pattern.allCases, id: \.self) { pattern in
                        Button(pattern.rawValue) { session.load(pattern) }
                    }
                } label: { Image(systemName: "square.grid.3x3.fill") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .help("Starter patterns").accessibilityLabel("Starter patterns")
                Spacer(minLength: 1)
                Text("Gen \(session.generation)").font(.system(size: 11, design: .monospaced))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }.buttonStyle(.card).font(.system(size: 12))
        }
        .padding(.horizontal, 10).padding(.bottom, 7)
        .onChange(of: wide, initial: true) { session.resize(wide) }
        .onDisappear { session.playing = false }
        .task(id: session.playing) {
            while session.playing && !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
                if session.playing && !Task.isCancelled { session.step() }
            }
        }
    }

    private func control(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 24, height: 23).contentShape(Rectangle())
        }.accessibilityLabel(title).help(title)
    }
}
