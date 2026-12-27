import SwiftUI

/// Cards are 0 to 51, thirteen to a suit: spades, hearts, clubs, diamonds.
struct PeaksGame: Equatable, Codable {
    /// Column and row of each card. A card half a column over in the next row covers it.
    static let spots: [(x: Double, y: Int)] = [
        [1.5, 4.5, 7.5], [1, 2, 4, 5, 7, 8], [0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    ].enumerated().flatMap { row, columns in columns.map { (x: $0, y: row) } }
    private static let covers: [[Int]] = spots.map { spot in
        spots.indices.filter { spots[$0].y == spot.y + 1 && abs(spots[$0].x - spot.x) == 0.5 }
    }

    /// Nothing where a card was cleared.
    private(set) var table: [Int?]
    private(set) var stock: [Int]
    private(set) var waste: Int

    init(table: [Int?], stock: [Int], waste: Int) {
        self.table = table
        self.stock = stock
        self.waste = waste
    }

    init<Source: RandomNumberGenerator>(using source: inout Source) {
        let deck = Array(0..<52).shuffled(using: &source)
        self.init(table: Array(deck[0..<28]), stock: Array(deck[29...]), waste: deck[28])
    }

    /// Whether a saved game still makes sense. A cleared card can't still be covered.
    var isSound: Bool {
        let all = table.compactMap { $0 } + stock + [waste]
        return table.count == Self.spots.count && stock.count <= 23 && all.allSatisfy((0..<52).contains) && Set(all).count == all.count
            && table.indices.allSatisfy { spot in table[spot] != nil || Self.covers[spot].allSatisfy { table[$0] == nil } }
    }

    var left: Int { table.reduce(0) { $0 + ($1 == nil ? 0 : 1) } }
    var isStuck: Bool { left > 0 && stock.isEmpty && !table.indices.contains(where: fits) }

    func isOpen(_ spot: Int) -> Bool { table[spot] != nil && Self.covers[spot].allSatisfy { table[$0] == nil } }

    /// One higher or one lower, and a king meets an ace.
    func fits(_ spot: Int) -> Bool {
        guard let card = table[spot], isOpen(spot) else { return false }
        return [1, 12].contains(abs(card % 13 - waste % 13))
    }

    mutating func play(_ spot: Int) -> Bool {
        guard fits(spot), let card = table[spot] else { return false }
        waste = card
        table[spot] = nil
        return true
    }

    mutating func turn() -> Bool {
        guard left > 0, !stock.isEmpty else { return false }
        waste = stock.removeFirst()
        return true
    }
}

@MainActor
final class PeaksSession: ObservableObject {
    static let shared = PeaksSession()
    static let preference = "ThreePeaks"
    @Published private(set) var game: PeaksGame
    @Published private(set) var past: [PeaksGame] = []
    private var run = 0
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved: PeaksGame? = PuzzleStore.read(Self.preference, from: defaults)
        var source = SystemRandomNumberGenerator()
        game = saved.flatMap { $0.isSound ? $0 : nil } ?? PeaksGame(using: &source)
    }

    private func change(to next: PeaksGame) {
        past.append(game)
        game = next
        save()
    }

    private func save() { PuzzleStore.write(game, Self.preference, to: defaults) }

    func play(_ spot: Int) {
        var next = game
        guard next.play(spot) else { return }
        change(to: next)
        if next.left == 0 {
            GameSound.play(.puzzleSolved)
        } else {
            // Each card cleared in a row sounds a little higher.
            let scale: [Double] = [0, 2, 4, 7, 9]
            let raised: Double = scale[run % 5] / 12 + Double(min(run, 14) / 5)
            GameSound.play(GameSound.Tune(notes: [440 * pow(2, raised)], length: 0.25))
        }
        run += 1
    }

    func turn() {
        var next = game
        guard next.turn() else { return }
        change(to: next)
        run = 0
    }

    /// Takes back a move. After New, it brings the last game back.
    func undo() {
        guard let last = past.popLast() else { return }
        game = last
        run = 0
        save()
    }

    func deal() {
        let kept = game
        var source = SystemRandomNumberGenerator()
        game = PeaksGame(using: &source)
        past = [kept]
        run = 0
        save()
    }
}

struct ThreePeaksCard: View {
    @ObservedObject private var session = PeaksSession.shared
    private static let size = CGSize(width: 20, height: 25)

    var body: some View {
        GeometryReader { proxy in
            // A double-size card is a little taller, which spreads the rows.
            let drop: CGFloat = 16 + min(4, max(0, (proxy.size.height - 102) / 3.5))
            ZStack(alignment: .topLeading) {
                ForEach(PeaksGame.spots.indices, id: \.self) { spot in
                    if let card = session.game.table[spot] {
                        place(card, spot, step: (proxy.size.width - Self.size.width) / 9, drop: drop)
                    }
                }
                bottom.frame(height: Self.size.height).offset(y: proxy.size.height - Self.size.height)
            }
        }
        .buttonStyle(.card)
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    private func place(_ card: Int, _ spot: Int, step: CGFloat, drop: CGFloat) -> some View {
        let at = PeaksGame.spots[spot]
        let open: Bool = session.game.isOpen(spot)
        return Group {
            if open {
                Button { session.play(spot) } label: { PeaksFace(card: card) }.accessibilityLabel(PeaksFace.title(card))
            } else {
                PeaksBack().accessibilityElement().accessibilityLabel("Card face down")
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .offset(x: CGFloat(at.x) * step, y: CGFloat(at.y) * drop - 2)
    }

    private var bottom: some View {
        HStack(spacing: 4) {
            Group {
                if session.game.stock.isEmpty {
                    Color.clear.accessibilityHidden(true)
                } else {
                    Button { session.turn() } label: { PeaksBack().contentShape(Rectangle()) }
                        .help("Turn a new card").accessibilityLabel("Turn a new card, \(session.game.stock.count) left")
                }
            }
            .frame(width: Self.size.width)
            PeaksFace(card: session.game.waste).frame(width: Self.size.width)
                .accessibilityElement().accessibilityLabel("Match the " + PeaksFace.title(session.game.waste))
            Text(status).font(.system(size: 11, weight: .bold)).lineLimit(1).fixedSize().padding(.leading, 4)
            Spacer(minLength: 0)
            GameSoundButton()
            key(0x2b7d56, ink: 0xffffff, width: 27) { Image(systemName: "arrow.uturn.backward") } action: { session.undo() }
                .disabled(session.past.isEmpty).opacity(session.past.isEmpty ? 0.5 : 1)
                .help("Undo").accessibilityLabel("Undo")
            key(0xffffff, ink: 0x14613f, width: 34) { Text("New") } action: { session.deal() }.help("Deal a new game")
        }
        .foregroundStyle(.white)
    }

    private var status: String {
        let game = session.game
        return game.left == 0 ? "You won!" : game.isStuck ? "No moves" : "\(game.stock.count) in pile"
    }

    private func key<Label: View>(_ paper: UInt32, ink: UInt32, width: CGFloat, @ViewBuilder label: () -> Label, action: @escaping () -> Void) -> some View {
        let title = label()
        return Button(action: action) {
            title.font(.system(size: 11, weight: .bold)).foregroundStyle(CardArtwork.color(ink)).frame(width: width, height: 23)
                .background(CardArtwork.color(paper), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }
    }
}

private struct PeaksFace: View {
    let card: Int
    private static let ranks = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
    private static let names = ["Ace", "2", "3", "4", "5", "6", "7", "8", "9", "10", "Jack", "Queen", "King"]
    private static let suits = ["spade", "heart", "club", "diamond"]

    static func title(_ card: Int) -> String { names[card % 13] + " of " + suits[card / 13] + "s" }

    var body: some View {
        VStack(spacing: 0) {
            Text(Self.ranks[card % 13]).font(.system(size: 12.5, weight: .bold)).tracking(-0.7).frame(height: 13)
            Image(systemName: "suit.\(Self.suits[card / 13]).fill").font(.system(size: 8)).frame(height: 9)
        }
        .foregroundStyle(CardArtwork.color(card / 13 % 2 == 1 ? 0xc4161c : 0x14181c))
        .frame(width: 20, height: 25)
        .background(CardArtwork.color(0xfffdf6), in: RoundedRectangle(cornerRadius: 3.5))
        .overlay { RoundedRectangle(cornerRadius: 3.5).strokeBorder(CardArtwork.color(0xb9b49f), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.35), radius: 0.8, y: 1)
        .contentShape(Rectangle())
    }
}

private struct PeaksBack: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(CardArtwork.color(0xe8574a)))
            var stripes = Path()
            for start in stride(from: -size.height, to: size.width, by: 5.6) {
                stripes.move(to: CGPoint(x: start, y: size.height))
                stripes.addLine(to: CGPoint(x: start + size.height, y: 0))
            }
            context.stroke(stripes, with: .color(CardArtwork.color(0xc93a34)), lineWidth: 2)
        }
        .clipShape(RoundedRectangle(cornerRadius: 3.5))
        .overlay { RoundedRectangle(cornerRadius: 3.5).strokeBorder(CardArtwork.color(0xfffdf6), lineWidth: 1) }
        .shadow(color: .black.opacity(0.35), radius: 0.8, y: 1)
    }
}
