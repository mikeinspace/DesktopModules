import SwiftUI

struct StarMapCard: View {
    let now: Date
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var city = SkyCity.shared
    /// Hours after six in the evening, or nothing to follow the clock.
    @State private var picked: Double?
    @State private var chosen: String?
    private static let ink = CardArtwork.color(0xf4e7c4)
    private static let brass = CardArtwork.color(0xc9a24e)
    private static let gold = CardArtwork.color(0xffd65a)

    var body: some View {
        let place: SkyPlace = city.place(at: now)
        let hours: Double = picked ?? Sky.startingHour(now, place)
        let date: Date = Sky.evening(now, place).addingTimeInterval(hours * 3_600)
        let chart = StarChart(date, place)
        let current: SkyData.Pattern? = chart.up.first { $0.name == chosen } ?? chart.up.first
        let spot: String = current.map { Sky.whereabouts(chart.middle($0)) } ?? ""
        GeometryReader { proxy in
            let side: CGFloat = min(proxy.size.height + 4, 114)
            HStack(alignment: .top, spacing: 7) {
                map(chart, current: current)
                    .frame(width: side, height: side)
                    .pressing(active: interaction, down: { point in
                        let unit: CGFloat = side / 212 * 79
                        let at = CGPoint(x: (point.x - side / 2) / unit, y: (point.y - side / 2) / unit)
                        if hypot(at.x, at.y) <= 1 { chosen = chart.nearest(to: at)?.name }
                    })
                    .help("Click near a constellation")
                    .accessibilityElement()
                    .accessibilityLabel("The sky over \(place.name) at \(place.time(date)). " + (current.map { "\($0.name): \(spot.lowercased())" } ?? ""))
                    .padding(.leading, -2).padding(.top, -2).padding(.bottom, -2)
                panel(chart, current: current, spot: spot, place: place, time: place.time(date), hours: hours)
            }
        }
        .foregroundStyle(Self.ink)
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    private func panel(_ chart: StarChart, current: SkyData.Pattern?, spot: String, place: SkyPlace, time: String, hours: Double) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(current?.name ?? "Quiet sky").font(.system(size: 14, weight: .bold)).foregroundStyle(Self.gold)
                .lineLimit(1).minimumScaleFactor(0.6).frame(height: 16)
            Text(spot).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75)
            SkyCityMenu(name: place.name)
            Spacer(minLength: 0)
            Button { picked = nil } label: {
                Text(time).font(.system(size: 12.5, weight: .bold)).monospacedDigit().lineLimit(1).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Back to tonight").accessibilityLabel(time + ", back to tonight")
            Slider(value: Binding(get: { hours }, set: { picked = $0 }), in: 0...12) { interaction($0) }
                .controlSize(.mini).tint(Self.brass)
                .keyAdjustable { picked = min(12, max(0, hours + Double($0) * 0.25)) }
                .frame(height: 15).padding(.bottom, 4)
                .help("Slide from 6 in the evening to 6 in the morning")
                .accessibilityLabel("Hours after 6 pm").accessibilityValue(time)
            Button {
                guard let current, let index = chart.up.firstIndex(of: current) else { return }
                chosen = chart.up[(index + 1) % chart.up.count].name
            } label: {
                Text("Next").font(.system(size: 11, weight: .bold)).frame(maxWidth: .infinity, minHeight: 21, maxHeight: 21)
                    .foregroundStyle(CardArtwork.color(0x0a1230))
                    .background(Self.brass, in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Find the next constellation").disabled(chart.up.count < 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func map(_ chart: StarChart, current: SkyData.Pattern?) -> some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: size.width / 212, y: size.height / 212)
            func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
            context.fill(disc(0, 0, 105), with: .color(Self.brass))
            context.fill(disc(0, 0, 103), with: .color(CardArtwork.color(0x1c2850)))
            context.fill(disc(0, 0, 80), with: .color(CardArtwork.color(0x050a1e)))
            context.stroke(disc(0, 0, 80), with: .color(Self.brass), lineWidth: 2)
            for (letter, x, y): (String, CGFloat, CGFloat) in [("N", 0, -92), ("S", 0, 92), ("E", -92, 0), ("W", 92, 0)] {
                context.draw(Text(letter).font(.system(size: 19, weight: .bold)).foregroundStyle(Self.ink), at: CGPoint(x: x, y: y))
            }
            func lines(_ pattern: SkyData.Pattern) -> Path {
                var path = Path()
                for line in pattern.lines {
                    path.move(to: CGPoint(x: chart.points[line[0]].x * 79, y: chart.points[line[0]].y * 79))
                    path.addLine(to: CGPoint(x: chart.points[line[1]].x * 79, y: chart.points[line[1]].y * 79))
                }
                return path
            }
            for pattern in chart.up { context.stroke(lines(pattern), with: .color(CardArtwork.color(0x7f93cf)), lineWidth: 1.5) }
            if let current { context.stroke(lines(current), with: .color(Self.gold), style: StrokeStyle(lineWidth: 3, lineCap: .round)) }
            let corners: Set<Int> = current?.corners ?? []
            for (index, star) in SkyData.shared.stars.enumerated() where chart.spots[index].height > 0 {
                let point: CGPoint = chart.points[index]
                let radius: CGFloat = max(0.7, 2.9 - star[2] * 0.6)
                context.fill(disc(point.x * 79, point.y * 79, radius), with: .color(CardArtwork.color(corners.contains(index) ? 0xfff4c8 : 0xdfe7ff)))
            }
        }
    }
}
