import SwiftUI

struct MempoolStrip: View {
  let rate: String
  let newBlock: Int?
  @Environment(\.accessibilityReduceMotion) private var reduced
  @AppStorage("IslandMotion") private var motion = true

  var body: some View {
    GeometryReader { proxy in
      let small = proxy.size.width < 162
      let side: CGFloat = small ? 15 : 20
      HStack(spacing: 0) {
        if let newBlock {
          cube(side, 0xaa9aff)
          Text("New block").padding(.leading, small ? 5 : 9)
          Spacer(minLength: 4)
          Text("#" + String(newBlock)).foregroundStyle(CardArtwork.color(0xb9adff))
        } else {
          HStack(spacing: 3) {
            cube(side, 0x47c896)
            cube(side, 0x45f29f)
            Rectangle().fill(.white.opacity(0.35)).frame(width: 1, height: 20).padding(
              .horizontal, 2)
            cube(side, 0xa394ff)
          }.fixedSize()
          Spacer(minLength: 4)
          (Text("Next ").foregroundColor(.white.opacity(0.75)).font(
            .system(size: 11, weight: .medium))
            + Text(rate).foregroundColor(CardArtwork.color(0x61efb2)).font(
              .system(size: 16, weight: .bold))
            + Text(" sat/vB").font(.system(size: 11, weight: .medium)))
            .lineLimit(1).minimumScaleFactor(0.62)
        }
      }
      .font(.system(size: 13, weight: .semibold, design: .rounded))
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .animation(reduced || !motion ? nil : .easeOut(duration: 0.2), value: newBlock)
    }
  }
  private func cube(_ side: CGFloat, _ hex: UInt32) -> some View {
    let color = CardArtwork.color(hex)
    return
      Canvas { ctx, s in
        ctx.scaleBy(x: s.width / 20, y: s.height / 20)
        func poly(_ points: [CGPoint], _ tint: Color) {
          var p = Path()
          p.addLines(points)
          p.closeSubpath()
          ctx.fill(p, with: .color(tint))
        }
        poly([.init(x: 0, y: 4), .init(x: 4, y: 0), .init(x: 20, y: 0), .init(x: 16, y: 4)], color)
        poly(
          [.init(x: 16, y: 4), .init(x: 20, y: 0), .init(x: 20, y: 16), .init(x: 16, y: 20)],
          color.opacity(0.47))
        ctx.fill(
          Path(CGRect(x: 0, y: 4, width: 16, height: 16)),
          with: .linearGradient(
            Gradient(colors: [color.opacity(0.86), color.opacity(0.58)]), startPoint: .zero,
            endPoint: CGPoint(x: 0, y: 20)))
      }.frame(width: side, height: side)
  }
}
