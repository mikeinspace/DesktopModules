import SwiftUI

struct IslandPagination: View {
    let count: Int
    let selected: Int
    let accent: Color
    let reduceMotion: Bool
    let jump: (Int) -> Void

    var body: some View {
        let spacing = min(8, max(3, (300 - 9) / CGFloat(max(1, count)) - 6))
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                let active = index == selected
                Button { jump(index) } label: {
                    Capsule()
                        .fill(active ? accent : .primary.opacity(0.32))
                        .frame(width: active ? 15 : 6, height: 6)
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
    }
}
