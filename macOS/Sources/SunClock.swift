import SwiftUI

struct SunClockCard: View {
    let now: Date
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var city = SkyCity.shared
    /// Minutes into the day, or nothing to follow the clock.
    @State private var picked: Double?
    private static let size = CGSize(width: 224, height: 140)
    private static let gold = CardArtwork.color(0xffd65a)

    var body: some View {
        let place: SkyPlace = city.place(at: now)
        let start: Date = place.noon(now).addingTimeInterval(-43_200)
        let minute: Double = picked ?? min(1_439, max(0, now.timeIntervalSince(start) / 60))
        let date: Date = start.addingTimeInterval(minute * 60)
        let height: Double = Sky.sunHeight(date, place)
        ZStack(alignment: .topLeading) {
            picture(start: start, minute: minute, height: height, place: place)
                .accessibilityElement()
                .accessibilityLabel("In \(place.name) the sun is \(height > Sky.horizon ? "up" : "down") at \(place.time(date))")
            SkyCityMenu(name: place.name).frame(maxWidth: 84, alignment: .leading).padding(.leading, 11).padding(.top, 29)
            VStack(spacing: 3) {
                Spacer(minLength: 0)
                SunTimes(day: start, place: place).equatable()
                slider(minute: minute, time: place.time(date))
            }
            .padding(.horizontal, 9).padding(.bottom, 7)
        }
        .foregroundStyle(.white)
        .background { sky(height) }
        .behindHeader()
    }

    private func sky(_ height: Double) -> some View {
        let shade = Sky.shade(height)
        func color(_ parts: [Double]) -> Color { Color(.sRGB, red: parts[0] / 255, green: parts[1] / 255, blue: parts[2] / 255) }
        return LinearGradient(stops: [.init(color: color(shade.top), location: 0.2), .init(color: color(shade.bottom), location: 1)],
                              startPoint: .top, endPoint: .bottom)
    }

    /// The day curves toward the top of the card, so even an overhead sun fits. The night is drawn flatter.
    static func level(_ height: Double) -> Double { 65 - (height > 0 ? 30 * (1 - exp(-height / 30)) : height * 0.21) }

    private func picture(start: Date, minute: Double, height: Double, place: SkyPlace) -> some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.size.width, y: size.height / Self.size.height)
            var line = Path()
            for step in 0...96 {
                let time = start.addingTimeInterval(Double(step) * 900)
                let point = CGPoint(x: Double(step) / 96 * Self.size.width, y: Self.level(Sky.sunHeight(time, place)))
                if step == 0 { line.move(to: point) } else { line.addLine(to: point) }
            }
            var ground = line
            ground.addLine(to: CGPoint(x: Self.size.width, y: Self.size.height))
            ground.addLine(to: CGPoint(x: 0, y: Self.size.height))
            ground.closeSubpath()
            context.fill(ground, with: .color(.white.opacity(0.14)))
            context.stroke(line, with: .color(.white.opacity(0.7)), lineWidth: 1.5)
            var level = Path()
            level.move(to: CGPoint(x: 0, y: 65))
            level.addLine(to: CGPoint(x: Self.size.width, y: 65))
            context.stroke(level, with: .color(.white), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1.5, 3.5]))

            let middle = CGPoint(x: minute / 1_440 * Self.size.width, y: Self.level(height))
            func disc(_ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: 2 * radius, height: 2 * radius))
            }
            if height > Sky.horizon {
                context.fill(disc(13), with: .color(Self.gold.opacity(0.35)))
                context.fill(disc(8.7), with: .color(Self.gold))
            } else {
                context.stroke(disc(8), with: .color(Self.gold), lineWidth: 1.5)
            }
        }
    }

    private func slider(minute: Double, time: String) -> some View {
        HStack(spacing: 7) {
            Slider(value: Binding(get: { minute }, set: { picked = $0 }), in: 0...1_439) { interaction($0) }
                .controlSize(.mini).tint(.white)
                .keyAdjustable { picked = min(1_439, max(0, minute + Double($0) * 10)) }
                .help("Slide through the day").accessibilityLabel("Time of day").accessibilityValue(time)
            Button { picked = nil } label: {
                Text(time).font(.system(size: 12.5, weight: .bold)).monospacedDigit().lineLimit(1).fixedSize()
                    .frame(minWidth: 56, alignment: .trailing).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Back to now").accessibilityLabel(time + ", back to now")
        }
        .frame(height: 17)
    }
}

/// Worked out again only on a new day or for another city.
private struct SunTimes: View, Equatable {
    let day: Date
    let place: SkyPlace

    var body: some View {
        // Noon is on the right calendar day whatever the clocks do.
        let noon: Date = day.addingTimeInterval(43_200)
        HStack(alignment: .top, spacing: 4) {
            fact("Sunrise", Sky.passes(Sky.horizon, rising: true, on: noon, place))
            Spacer(minLength: 0)
            fact("Golden hour", Sky.passes(6, rising: false, on: noon, place))
            Spacer(minLength: 0)
            fact("Sunset", Sky.passes(Sky.horizon, rising: false, on: noon, place))
        }
    }

    private func fact(_ name: String, _ time: Date?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.system(size: 11, weight: .medium))
            Text(time.map(place.time) ?? "None").font(.system(size: 12.5, weight: .bold)).monospacedDigit()
        }
        .lineLimit(1).fixedSize().accessibilityElement(children: .combine)
    }
}
