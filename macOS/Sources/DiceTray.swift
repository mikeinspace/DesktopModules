import SwiftUI

@MainActor
final class DiceSession: ObservableObject {
    struct Die: Equatable {
        var value: Int
        var tilt: Double
        var held = false
    }

    static let most = 5
    @Published private(set) var dice: [Die]
    var animated = true
    private var work: Task<Void, Never>?

    init(count: Int = 4) {
        dice = (0..<min(Self.most, max(1, count))).map { _ in Self.thrown() }
    }

    var total: Int { dice.reduce(0) { $0 + $1.value } }

    private static func thrown() -> Die { Die(value: .random(in: 1...6), tilt: .random(in: -22...22)) }

    /// Held dice stay where they are.
    private func tumble() {
        dice = dice.map { $0.held ? $0 : Self.thrown() }
    }

    func roll() {
        work?.cancel()
        tumble()
        guard animated else { return }
        work = Task { [weak self] in
            for _ in 0..<8 {
                try? await Task.sleep(for: .milliseconds(65))
                guard let self, !Task.isCancelled else { return }
                tumble()
            }
        }
    }

    func hold(_ index: Int) {
        guard dice.indices.contains(index) else { return }
        // Holding a die while it tumbles settles the whole throw.
        work?.cancel()
        dice[index].held.toggle()
    }

    func add() { if dice.count < Self.most { dice.append(Self.thrown()) } }
    func remove() { if dice.count > 1 { dice.removeLast() } }
}

struct DiceTrayCard: View {
    @ObservedObject var session: DiceSession
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private let cream = CardArtwork.color(0xffe9cf)

    /// Where the dice land, as fractions of the felt.
    private static let places: [[(CGFloat, CGFloat)]] = [
        [(0.5, 0.5)],
        [(0.32, 0.5), (0.68, 0.5)],
        [(0.21, 0.42), (0.5, 0.58), (0.79, 0.42)],
        [(0.29, 0.29), (0.68, 0.27), (0.33, 0.73), (0.72, 0.71)],
        [(0.18, 0.28), (0.80, 0.28), (0.49, 0.5), (0.20, 0.73), (0.79, 0.72)]
    ]

    var body: some View {
        HStack(spacing: 7) {
            tray
            VStack(alignment: .leading, spacing: 5) {
                VStack(alignment: .leading, spacing: -2) {
                    Text("Total").font(.system(size: 11, weight: .medium))
                    Text("\(session.total)").font(.system(size: 25, weight: .bold)).foregroundStyle(.white)
                        .monospacedDigit().lineLimit(1)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    countButton("minus", "One die fewer", enabled: session.dice.count > 1) { session.remove() }
                    countButton("plus", "One more die", enabled: session.dice.count < DiceSession.most) { session.add() }
                }
                Button { session.roll() } label: {
                    Text("Roll").font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, minHeight: 21)
                        .foregroundStyle(CardArtwork.color(0x4b2a18))
                        .background(cream, in: RoundedRectangle(cornerRadius: 6))
                }
                .help("Roll every die that isn’t held")
            }
            .frame(width: 46)
        }
        .foregroundStyle(cream)
        .buttonStyle(.card)
        .padding(.horizontal, 9).padding(.bottom, 8)
        .onChange(of: motion && !reducedMotion, initial: true) { session.animated = motion && !reducedMotion }
    }

    private func countButton(_ icon: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 9, weight: .bold)).frame(maxWidth: .infinity, minHeight: 20)
                .background(CardArtwork.color(0x6f3f22), in: RoundedRectangle(cornerRadius: 6))
        }
        .disabled(!enabled).opacity(enabled ? 1 : 0.5)
        .help(label).accessibilityLabel(label)
    }

    private var tray: some View {
        GeometryReader { proxy in
            let side: CGFloat = min(31, proxy.size.height * 0.36, proxy.size.width * 0.25)
            let places = Self.places[session.dice.count - 1]
            ZStack {
                ForEach(Array(session.dice.enumerated()), id: \.offset) { index, die in
                    Button { session.hold(index) } label: {
                        DieFace(die: die).frame(width: side, height: side).contentShape(Rectangle())
                    }
                    .rotationEffect(.degrees(die.tilt))
                    .position(x: places[index].0 * proxy.size.width, y: places[index].1 * proxy.size.height)
                    .help(die.held ? "Held. Click to let it roll." : "Click to hold this die")
                    .accessibilityLabel("Die \(index + 1), \(die.value)" + (die.held ? ", held" : ""))
                }
            }
        }
        .padding(5)
        .background {
            let shape = RoundedRectangle(cornerRadius: 12)
            shape.fill(CardArtwork.color(0x8c1c38))
                .overlay { shape.strokeBorder(.black.opacity(0.35), lineWidth: 7).blur(radius: 2).clipShape(shape) }
                .overlay { shape.strokeBorder(CardArtwork.color(0x6f3f22), lineWidth: 5) }
                .overlay { shape.strokeBorder(CardArtwork.color(0x2e180c), lineWidth: 1) }
        }
    }
}

private struct DieFace: View {
    let die: DiceSession.Die

    /// Pips on a three-by-three grid, numbered left to right and top to bottom.
    private static let pips: [[Int]] = [[4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 62, y: size.height / 62)
            context.fill(Path(roundedRect: CGRect(x: 1, y: 1, width: 60, height: 60), cornerRadius: 13),
                         with: .color(CardArtwork.color(die.held ? 0xc07f12 : 0xcdbd9f)))
            context.fill(Path(roundedRect: CGRect(x: 1, y: 1, width: 60, height: 56), cornerRadius: 13),
                         with: .color(CardArtwork.color(die.held ? 0xffc24d : 0xfff8ea)))
            for pip in Self.pips[die.value - 1] {
                let center = CGPoint(x: 17 + CGFloat(pip % 3) * 14, y: 16 + CGFloat(pip / 3) * 13)
                context.fill(Path(ellipseIn: CGRect(x: center.x - 5.5, y: center.y - 5.5, width: 11, height: 11)),
                             with: .color(CardArtwork.color(0x2a1014)))
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 2, y: 2.5)
    }
}
