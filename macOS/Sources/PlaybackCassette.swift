import SwiftUI

struct PlaybackCassette: View {
    static let preference = "PlaybackCassetteAppearance"
    static let amber = Color(red: 0.94, green: 0.65, blue: 0.22)
    let title: String
    let artist: String
    let spinning: Bool
    var fillsCard = false
    var showMeter = false
    var spectrum = false
    var cardRadius = IslandDashboardModule.cardRadius

    // Photo details use the original artwork's pixel coordinates. Keep their aspect
    // ratios independent of the card width, including when it spans two columns.
    private static let artwork = Bundle.main.url(forResource: "PlaybackCassette", withExtension: "png")
        .flatMap(NSImage.init(contentsOf:))?.cgImage(forProposedRect: nil, context: nil, hints: nil)

    private static func detail(_ x: Int, _ y: Int, _ width: Int, _ height: Int) -> Image {
        guard let crop = artwork?.cropping(to: CGRect(x: x, y: y, width: width, height: height)) else {
            return Image(systemName: "rectangle")
        }
        return Image(decorative: crop, scale: 2)
    }

    private static let plastic = detail(80, 505, 90, 80)
    private static let paper = detail(180, 76, 220, 130)
    private static let screw = detail(17, 17, 49, 50)
    private static let hubs = [detail(188, 234, 176, 180), detail(717, 234, 176, 180)]
    private static let window = detail(365, 242, 350, 168)
    private static let foot = detail(160, 491, 760, 158)

    var body: some View {
        GeometryReader { proxy in
            let height = fillsCard ? proxy.size.height : min(proxy.size.height, proxy.size.width / 1.65)
            let width = fillsCard ? proxy.size.width : height * 1.65
            let unit = min(height / 328, width / 420)
            let radius = fillsCard ? cardRadius : height * 0.16
            let shell = RoundedRectangle(cornerRadius: radius, style: .continuous)
            let small = width <= 194
            let labelInset = (small ? 37 : 29) * unit
            let labelWidth = max(0, width - 2 * labelInset)
            let labelHeight = height * (small ? 0.28 : 0.26)
            let labelY = height * 0.095 + labelHeight / 2
            let reelY = height * 0.515
            let screwInset = max(31 * unit, radius * 0.68)
            ZStack {
                shell.fill(ImagePaint(image: Self.plastic, scale: 0.65))
                // Draw the bevel inside the same continuous curve that clips the card.
                shell.strokeBorder(.black.opacity(0.85), lineWidth: 2.8 * unit)
                shell.inset(by: 2.2 * unit).strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.58), .white.opacity(0.20),
                                            .white.opacity(0.12), .white.opacity(0.20)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 3 * unit)

                let label = UnevenRoundedRectangle(topLeadingRadius: (small ? 47 : 41) * unit,
                    bottomLeadingRadius: 8 * unit, bottomTrailingRadius: 8 * unit,
                    topTrailingRadius: (small ? 47 : 41) * unit)
                label.fill(ImagePaint(image: Self.paper, scale: 0.70))
                    .overlay { label.strokeBorder(.black.opacity(0.23), lineWidth: unit) }
                    .shadow(color: .black.opacity(0.9), radius: unit, y: -1.6 * unit)
                    .frame(width: labelWidth, height: labelHeight)
                    .position(x: width / 2, y: labelY)
                Text(title)
                    .font(.custom("Noteworthy-Bold", size: min(22, height * (small ? 0.142 : 0.16))))
                    .lineLimit(1).truncationMode(.tail).foregroundStyle(Color(white: 0.10))
                    .frame(width: max(0, labelWidth - (small ? 44 : 26) * unit))
                    .position(x: width / 2, y: labelY)

                Self.window.resizable()
                    .clipShape(RoundedRectangle(cornerRadius: 5 * unit))
                    .frame(width: 172 * unit, height: 83 * unit)
                    .position(x: width / 2, y: reelY)
                ForEach(Self.hubs.indices, id: \.self) { i in
                    let hub = Self.hubs[i].resizable()
                    ZStack {
                        hub.clipShape(Ellipse())
                        if spinning {
                            TimelineView(.animation(minimumInterval: 1/18)) { tick in
                                let phase = tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) * 120
                                hub.rotationEffect(.degrees(phase))
                                    .mask { Circle().frame(width: 57 * unit, height: 57 * unit) }
                            }
                        }
                    }
                    .frame(width: 87 * unit, height: 89 * unit)
                    .position(x: width / 2 + (i == 0 ? -132 : 132) * unit, y: reelY)
                }
                if fillsCard && showMeter {
                    Group {
                        if spectrum {
                            SoundStrip(style: .spectrum, sample: false, playing: true)
                        } else {
                            IslandWaveform(playing: spinning)
                        }
                    }
                    .frame(width: 120 * unit, height: 42 * unit)
                    .position(x: width / 2, y: reelY)
                    .accessibilityHidden(true).allowsHitTesting(false)
                }
                Rectangle().fill(Self.amber)
                    .frame(width: max(0, width - 64 * unit), height: 2.5 * unit)
                    .position(x: width / 2, y: height * 0.69)
                Self.foot.resizable()
                    .clipShape(CassetteFoot())
                    .frame(width: 380 * unit, height: 79 * unit)
                    .position(x: width / 2, y: height - 43 * unit)
                ForEach(0..<4) { index in
                    Self.screw.resizable().clipShape(Circle())
                        .frame(width: 23 * unit, height: 23 * unit)
                        .position(x: index.isMultiple(of: 2) ? screwInset : width - screwInset,
                                  y: index < 2 ? screwInset : height - screwInset)
                }
            }
            .frame(width: width, height: height)
            .clipShape(shell)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, artist].filter { !$0.isEmpty }.joined(separator: ", "))
        .help([title, artist].filter { !$0.isEmpty }.joined(separator: " — "))
    }
}

// Outline of the raised lower panel in the photograph.
private struct CassetteFoot: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: rect.width * 0.065, y: 0.07 * rect.height))
        path.addQuadCurve(to: CGPoint(x: rect.width * 0.09, y: 0),
                          control: CGPoint(x: rect.width * 0.07, y: 0))
        path.addLine(to: CGPoint(x: rect.width * 0.91, y: 0))
        path.addQuadCurve(to: CGPoint(x: rect.width * 0.935, y: 0.07 * rect.height),
                          control: CGPoint(x: rect.width * 0.93, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct CassetteGlyph: View {
    var body: some View {
        Canvas { context, size in
            let border = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
            context.stroke(Path(roundedRect: border, cornerRadius: 2), with: .foreground, lineWidth: 1.5)
            for x in [4.8, 12.2] {
                context.fill(Path(ellipseIn: CGRect(x:x-1.6,y:3.2,width:3.2,height:3.2)),with:.foreground)
            }
            context.fill(Path(roundedRect:CGRect(x:4,y:8,width:9,height:1.2),cornerRadius:0.5),with:.foreground)
        }.frame(width:17,height:12)
    }
}
