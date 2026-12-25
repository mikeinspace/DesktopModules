#if os(macOS)
import AppKit
#endif
import SwiftUI

/// Text size and contrast for panels and cards. Nothing here changes the size of the Island.
@MainActor
final class Readability: ObservableObject {
    static let shared = Readability()
    nonisolated static let largerKey = "LargerText"
    /// The smallest size any text is drawn at. Pixel themes keep the nearest size on their own grid.
    nonisolated static let smallest: CGFloat = 11

    @Published private(set) var larger: Bool
    /// Follows Increase Contrast in System Settings → Accessibility → Display.
    @Published private(set) var strong: Bool
    var onContrastChange: (() -> Void)?

    private init() {
        larger = UserDefaults.standard.bool(forKey: Self.largerKey)
        strong = Self.increasesContrast
        #if os(macOS)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(displayOptionsChanged),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        #else
        NotificationCenter.default.addObserver(
            self, selector: #selector(displayOptionsChanged),
            name: UIAccessibility.darkerSystemColorsStatusDidChangeNotification, object: nil)
        #endif
    }

    private static var increasesContrast: Bool {
        #if os(macOS)
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        #else
        UIAccessibility.isDarkerSystemColorsEnabled
        #endif
    }

    /// Reads the saved text size again after Settings changes it.
    func reload() {
        let saved = UserDefaults.standard.bool(forKey: Self.largerKey)
        if larger != saved { larger = saved }
    }

    @objc private func displayOptionsChanged() {
        let next = Self.increasesContrast
        guard strong != next else { return }
        strong = next
        onContrastChange?()
    }

    /// Shows either state in a test without touching the saved preference or the system's setting.
    func preview(larger: Bool, strong: Bool) {
        self.larger = larger
        self.strong = strong
    }

    /// Panel text at the chosen size, on a half-point grid.
    func text(_ points: CGFloat) -> CGFloat { Self.text(points, larger: larger) }

    nonisolated static func text(_ points: CGFloat, larger: Bool) -> CGFloat {
        let size: CGFloat = max(smallest, points)
        return larger ? (size * 1.2 * 2).rounded() / 2 : size
    }

    /// Cards in modules grow as one piece, so their artwork and text keep their proportions.
    var cardScale: CGFloat { larger ? 1.15 : 1 }
    var extraRowHeight: CGFloat { larger ? 4 : 0 }
    var lineHeight: CGFloat { larger ? 20 : 16 }
    var kindWidth: CGFloat { larger ? 98 : 80 }
    var dateWidth: CGFloat { larger ? 170 : 142 }
    var sizeWidth: CGFloat { larger ? 92 : 82 }
    var columnHeaderHeight: CGFloat { larger ? 26 : 22 }

    /// Supporting AppKit text: gray, or the full text color with Increase Contrast.
    var quietText: NSColor { strong ? .labelColor : .secondaryLabelColor }
    func opacity(_ value: CGFloat) -> CGFloat { strong ? 1 : value }
}

// MARK: - Contrast in cards

private struct StrongContrastKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set from `Readability` at the root of each card list, the Island and the stack window.
    var strongContrast: Bool {
        get { self[StrongContrastKey.self] }
        set { self[StrongContrastKey.self] = newValue }
    }
}

private struct QuietText: ViewModifier {
    @Environment(\.strongContrast) private var strong
    let highlight: Color?

    func body(content: Content) -> some View { content.foregroundStyle(style) }

    private var style: AnyShapeStyle {
        if let highlight { return AnyShapeStyle(highlight) }
        return strong ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
    }
}

private struct FadedText: ViewModifier {
    @Environment(\.strongContrast) private var strong
    let color: Color
    let opacity: Double

    func body(content: Content) -> some View { content.foregroundStyle(color.opacity(strong ? 1 : opacity)) }
}

extension View {
    /// Supporting text, which gives up its gray with Increase Contrast. A highlight replaces the gray.
    func quietText(_ highlight: Color? = nil) -> some View { modifier(QuietText(highlight: highlight)) }

    /// Text drawn lighter than its card's ink, at full strength with Increase Contrast.
    func fadedText(_ opacity: Double, _ color: Color = .primary) -> some View {
        modifier(FadedText(color: color, opacity: opacity))
    }
}

/// A row of columns. Inside `ViewThatFits`, it fits only while every column has room for its widest line.
struct ColumnRow: Layout {
    enum Sizing {
        /// All columns as wide as the widest one needs.
        case equal
        /// Equal where neighbors keep clear of each other, even if a label is a little wider than its column.
        /// Otherwise each column takes what it needs and an equal share of what is left.
        case natural
    }

    var sizing = Sizing.equal
    var spacing: CGFloat = 0

    /// Column widths for a row this wide, without the spacing. `needs` holds the width each column asks for.
    static func widths(_ needs: [CGFloat], in total: CGFloat, sizing: Sizing) -> [CGFloat] {
        guard let first = needs.first, let last = needs.last else { return [] }
        let count = CGFloat(needs.count)
        let share: CGFloat = max(0, total / count)
        let sum: CGFloat = needs.reduce(0, +)
        // Labels are centered, so a wide one can use the room that a narrow neighbor leaves.
        let clear: Bool = zip(needs, needs.dropFirst()).allSatisfy { ($0 + $1) / 2 <= share }
        let inside: Bool = max(first, last) <= share + 3
        if sizing == .equal || (clear && inside) || sum > total { return needs.map { _ in share } }
        let extra: CGFloat = (total - sum) / count
        return needs.map { $0 + extra }
    }

    private func requests(_ subviews: Subviews) -> [CGFloat] { subviews.map { $0.sizeThatFits(.unspecified).width } }
    private func totalSpacing(_ subviews: Subviews) -> CGFloat { spacing * CGFloat(max(0, subviews.count - 1)) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let needs = requests(subviews), gaps = totalSpacing(subviews)
        let ideal: CGFloat = sizing == .equal ? (needs.max() ?? 0) * CGFloat(needs.count) : needs.reduce(0, +)
        let width: CGFloat = proposal.width ?? (ideal + gaps)
        let columns = Self.widths(needs, in: width - gaps, sizing: sizing)
        let heights = zip(subviews, columns).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: proposal.height)).height }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = Self.widths(requests(subviews), in: bounds.width - totalSpacing(subviews), sizing: sizing)
        var x = bounds.minX
        for (subview, width) in zip(subviews, columns) {
            subview.place(at: CGPoint(x: x + width / 2, y: bounds.midY), anchor: .center,
                          proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}
