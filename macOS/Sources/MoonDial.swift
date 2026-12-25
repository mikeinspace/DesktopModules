import SwiftUI

struct MoonDialCard: View {
    let now: Date
    var interaction: (Bool) -> Void = { _ in }
    /// Days from today, up to half a month either way.
    @State private var offset = 0.0
    private let ink = CardArtwork.color(0xe9e4d2)
    private let brass = CardArtwork.color(0xd9b265)

    var body: some View {
        let date = now.addingTimeInterval(offset.rounded() * 86_400)
        let moon = MoonReading(date)
        GeometryReader { proxy in
            HStack(spacing: 9) {
                // A narrow panel gives up some of the moon so the longest names fit.
                let narrow: Bool = proxy.size.width < 185
                let side: CGFloat = min(proxy.size.height, proxy.size.width * (narrow ? 0.39 : 0.48))
                MoonFace(moon: moon).frame(width: side, height: side)
                    .accessibilityElement().accessibilityLabel(moon.summary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    Text(moon.name).font(.system(size: narrow ? 12 : 13, weight: .bold)).foregroundStyle(.white)
                    Text("\(Int((moon.fraction * 100).rounded()))% lit")
                    Text(Self.fullMoon(from: date))
                    Spacer(minLength: 0)
                    Slider(value: $offset, in: -15...15) { interaction($0) }
                        .controlSize(.mini).tint(brass).dragArea()
                        .keyAdjustable { offset = min(15, max(-15, offset + Double($0))) }
                        .help("Slide to look up to 15 days ahead or back")
                        .accessibilityLabel("Days from today").accessibilityValue("\(Int(offset.rounded()))")
                    Button { offset = 0 } label: {
                        Text("Today").font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, minHeight: 19)
                            .foregroundStyle(CardArtwork.color(0x1d1505))
                            .background(brass, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.card)
                }
                .font(.system(size: 11, weight: .medium)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth: 200)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    /// Mean months drift from the real moon by up to about half a day, so the date is approximate.
    static func fullMoon(from date: Date) -> String {
        let moon = MoonReading(date)
        let full = MoonReading.nextFull(after: date)
        // The full phase lasts a few days, so say which side of its peak this is.
        let lead = moon.name != "Full moon" ? "Full about " : moon.cycle <= 0.5 ? "Peaks about " : "Next about "
        if Calendar.current.isDate(full, inSameDayAs: date) { return lead + "today" }
        return lead + full.formatted(.dateTime.month(.abbreviated).day())
    }
}

private struct MoonFace: View {
    let moon: MoonReading

    var body: some View {
        Canvas { context, size in
            let unit: CGFloat = min(size.width, size.height) / 200
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: unit, y: unit)
            func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
            context.fill(disc(0, 0, 99), with: .color(CardArtwork.color(0xb98f45)))
            context.stroke(disc(0, 0, 98), with: .color(CardArtwork.color(0xf0d08a)), lineWidth: 2)
            context.fill(disc(0, 0, 86), with: .color(CardArtwork.color(0x0a0e1f)))
            for mark in 0..<8 {
                var rim = context
                rim.rotate(by: .degrees(Double(mark) * 45))
                rim.fill(Path(CGRect(x: -1.5, y: -96, width: 3, height: 7)), with: .color(CardArtwork.color(0x3d2b0b)))
            }
            let seas: [(CGFloat, CGFloat, CGFloat)] = [(-26, -28, 20), (18, -34, 14), (30, 6, 17), (-34, 22, 11), (4, 44, 9)]
            context.fill(disc(0, 0, 76), with: .color(CardArtwork.color(0x2b3150)))
            for sea in seas { context.fill(disc(sea.0, sea.1, sea.2), with: .color(CardArtwork.color(0x232843))) }
            // At new moon the lit path is a hairline along one edge.
            guard moon.fraction > 0.005 else { return }
            var lit = context
            lit.clip(to: moon.light(center: .zero, radius: 76))
            lit.fill(disc(0, 0, 77), with: .color(CardArtwork.color(0xf3eedb)))
            for sea in seas { lit.fill(disc(sea.0, sea.1, sea.2), with: .color(CardArtwork.color(0xcfc8b0))) }
            for peak: (CGFloat, CGFloat, CGFloat) in [(-8, 12, 5), (38, 42, 6), (-52, -4, 4)] {
                lit.fill(disc(peak.0, peak.1, peak.2), with: .color(CardArtwork.color(0xfffdf4)))
            }
        }
    }
}
