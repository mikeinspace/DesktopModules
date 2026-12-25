import SwiftUI

struct IslandPagination: View {
    let count: Int
    let selected: Int
    /// The page that opens if a dragged card stays where it is.
    var target: Int?
    let accent: Color
    let reduceMotion: Bool
    let jump: (Int) -> Void

    private static let dot: CGFloat = 6
    private static let selectedDot: CGFloat = 15

    private static func spacing(_ count: Int) -> CGFloat {
        min(8, max(3, (300 - (selectedDot - dot)) / CGFloat(max(1, count)) - dot))
    }

    /// The page whose dot is at a distance from the middle of the row.
    static func page(at offset: CGFloat, count: Int, selected: Int) -> Int? {
        let step: CGFloat = dot + spacing(count)
        let extra: CGFloat = selectedDot - dot
        let x: CGFloat = offset + (CGFloat(count) * step + extra) / 2
        guard count > 0, x >= 0, x < CGFloat(count) * step + extra else { return nil }
        let start: CGFloat = CGFloat(selected) * step
        if x < start { return Int(x / step) }
        return x < start + step + extra ? selected : min(count - 1, Int((x - extra) / step))
    }

    var body: some View {
        let spacing = Self.spacing(count)
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                let active = index == selected
                let targeted = index == target && !active
                Button { jump(index) } label: {
                    Capsule()
                        .fill(active || targeted ? accent : .primary.opacity(0.32))
                        .frame(width: active ? Self.selectedDot : Self.dot, height: Self.dot)
                        .scaleEffect(targeted ? 1.5 : 1)
                        .padding(.horizontal, spacing / 2)
                        .frame(height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Card page \(index + 1) of \(count)")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: selected)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.12), value: target)
    }
}

/// A card being dragged on Home, which can turn the page on its way.
struct IslandCardCarry {
    let card: IslandDashboardModule
    /// Where the drag began, to put the card back if it is dropped elsewhere.
    let order: [IslandDashboardModule]
    let page: Int
    let center: CGPoint

    struct Target: Equatable {
        let page: Int
        let isDot: Bool
        /// How long the card waits there before the page turns.
        var delay: TimeInterval { isDot ? 0.35 : 0.7 }
    }

    /// The page a card held at this point of the screen turns to: the one whose dot it is over, or the next one along at a side.
    static func target(at point: CGPoint, in frame: CGRect, grid: CGFloat, page: Int, count: Int) -> Target? {
        let footer: CGFloat = frame.minY + IslandPlacement.edgeInset + IslandDashboardModule.footerHeight
        guard point.y >= frame.minY, point.y <= frame.maxY else { return nil }
        if point.y < footer {
            guard let dot = IslandPagination.page(at: point.x - frame.midX, count: count, selected: page), dot != page else { return nil }
            return Target(page: dot, isDot: true)
        }
        // A grip in the first column is close to the left side, so that side starts at the cards' edge.
        // The pointer can also go a little past either side.
        let past: CGFloat = 24
        let left: CGFloat = frame.midX - grid / 2 + 4
        let right: CGFloat = frame.midX + grid / 2 - 24
        if point.x >= frame.minX - past, point.x < left, page > 0 { return Target(page: page - 1, isDot: false) }
        if point.x > right, point.x <= frame.maxX + past, page < count - 1 { return Target(page: page + 1, isDot: false) }
        return nil
    }
}
