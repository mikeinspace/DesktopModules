import SwiftUI
import AppKit
import GameplayKit

struct RarePepe: Identifiable {
    let name: String
    let number: Int
    let artist: String?
    var id: String { name }
    var url: URL { URL(string: "https://pepe.wtf/asset/" + name)! }

    // Still artwork and catalogue numbers from https://pepe.wtf/sets/Series-1
    static let collection = [
        RarePepe(name: "RAREPEPE", number: 1, artist: "Mike"),
        RarePepe(name: "GOXPEPE", number: 2, artist: "Mike"),
        RarePepe(name: "PEPENATION", number: 4, artist: "Theo Goodman"),
        RarePepe(name: "DANKPEPE", number: 5, artist: "Shawn Leary"),
        RarePepe(name: "PEPEPARTY", number: 7, artist: "Looney"),
        RarePepe(name: "KEISERPEPE", number: 8, artist: "Theo Goodman"),
        RarePepe(name: "BUPEPE", number: 9, artist: "Shawn Leary"),
        RarePepe(name: "STILLPEPE", number: 10, artist: "Looney"),
        RarePepe(name: "PEPECASH", number: 11, artist: "Mike"),
        RarePepe(name: "LOVEPEPETATO", number: 12, artist: "John Villar"),
        RarePepe(name: "HAIRPEPE", number: 18, artist: "Hairpepe"),
        RarePepe(name: "LUCKYPEPE", number: 19, artist: "DanDarkPill"),
        RarePepe(name: "CHERPEPEFOIL", number: 20, artist: "John Villar"),
        RarePepe(name: "PEPEBROS", number: 21, artist: nil),
        RarePepe(name: "DAOPEPEHACK", number: 22, artist: "Hcarpach"),
        RarePepe(name: "PEPEONECOIN", number: 24, artist: "DanDarkPill"),
        RarePepe(name: "DASHPEPE", number: 28, artist: "ICQPEPE"),
        RarePepe(name: "TLCPEPE", number: 29, artist: "Shawn Leary"),
        RarePepe(name: "BANEPEPE", number: 30, artist: nil),
        RarePepe(name: "HARDPEPEFORK", number: 31, artist: "Hcarpach"),
        RarePepe(name: "ONLYONEPEPE", number: 32, artist: "DanDarkPill"),
        RarePepe(name: "PEPEKACHU", number: 33, artist: "DanDarkPill"),
        RarePepe(name: "LORDKEK", number: 34, artist: "Kek"),
        RarePepe(name: "XOBLORTPEPE", number: 35, artist: nil),
        RarePepe(name: "MAGICPEPEYE", number: 36, artist: nil),
        RarePepe(name: "PEPELLUM", number: 38, artist: nil),
        RarePepe(name: "PEPEBEEFTAXI", number: 39, artist: "Robness"),
        RarePepe(name: "TROUTPEPE", number: 44, artist: nil),
        RarePepe(name: "PEPEMINING", number: 46, artist: "Hcarpach"),
        RarePepe(name: "PEPEPOPE", number: 48, artist: "Boost"),
        RarePepe(name: "FORTYTWOPEPE", number: 50, artist: "NeedMoney90"),
    ]

    static func daily(_ date: Date, zone: TimeZone = .current) -> RarePepe {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        // Count local dates, including the short and long days around DST.
        let epoch = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13))!
        let days = calendar.dateComponents([.day], from: epoch, to: calendar.startOfDay(for: date)).day ?? 0
        let count = collection.count
        let position = (days % count + count) % count
        let cycle = (days - position) / count

        // A date-seeded shuffle survives restarts without storing a play history.
        func deck(_ cycle: Int) -> [Int] {
            let random = GKMersenneTwisterRandomSource(seed: UInt64(truncatingIfNeeded: cycle))
            var order = Array(collection.indices)
            for i in order.indices.reversed() where i > 0 {
                order.swapAt(i, random.nextInt(upperBound: i + 1))
            }
            return order
        }

        var order = deck(cycle)
        // Only swap the first two so the previous cycle's last card is always predictable.
        if position < 2, count > 2, order.first == deck(cycle - 1).last {
            order.swapAt(0, 1)
        }
        return collection[order[position]]
    }

    @MainActor private static let images = NSCache<NSString, NSImage>()
    @MainActor var image: NSImage? {
        if let cached = Self.images.object(forKey: name as NSString) { return cached }
        guard let resource = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "RarePepe")
                ?? Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "RarePepe"),
              let image = NSImage(contentsOf: resource) else { return nil }
        Self.images.setObject(image, forKey: name as NSString)
        return image
    }
}

struct RarePepeCard: View {
    let date: Date
    var selection: RarePepe { RarePepe.daily(date) }
    @AppStorage("RarePepeFavourites") private var saved = ""
    private var favourites: Set<String> { Set(saved.split(separator: ",").map(String.init)) }
    private static let gold = Color(red: 0.97, green: 0.79, blue: 0.42)
    static let ivory = Color(red: 1, green: 0.95, blue: 0.81)

    static var surface: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.10, green: 0.235, blue: 0.177),
                                    Color(red: 0.026, green: 0.095, blue: 0.078)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                let large = size.width > 300
                let diameter: CGFloat = large ? 82 : 98.6
                let center = CGPoint(x: size.width - (large ? 54 : 56), y: large ? 77 : 75)
                let bounds = CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2,
                                    width: diameter, height: diameter)
                let ring = Path(ellipseIn: bounds)
                let scale = diameter * (large ? 0.72 : 0.76) / 615
                let transform = CGAffineTransform(translationX: center.x - scale * 289,
                                                  y: center.y - scale * 307).scaledBy(x: scale, y: scale)

                // Keep the recess dark at the upper left and catch light along the lower edge.
                func press(_ path: Path, width: CGFloat, depth: CGFloat, light: Double) {
                    let pen = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                    context.stroke(path.offsetBy(dx: depth * 0.38, dy: depth),
                                   with: .color(ivory.opacity(light)), style: pen)
                    context.stroke(path, with: .color(.black.opacity(0.58)), style: pen)
                }
                context.fill(ring, with: .linearGradient(
                    Gradient(colors: [.black.opacity(0.14), .clear, ivory.opacity(0.035)]),
                    startPoint: bounds.origin, endPoint: CGPoint(x: bounds.maxX, y: bounds.maxY)))
                press(ring, width: 1.15, depth: 1.05, light: 0.16)
                press(Path(ellipseIn: bounds.insetBy(dx: 3, dy: 3)), width: 0.55, depth: 0.65, light: 0.09)
                context.fill(stamp.outline.applying(transform), with: .color(.black.opacity(0.17)))
                press(stamp.lines.applying(transform), width: 0.95, depth: 0.94, light: 0.15)
            }.allowsHitTesting(false)
        }
    }

    private static let stamp: (lines: Path, outline: Path) = {
        var p = Path()
        func move(_ x: CGFloat, _ y: CGFloat) { p.move(to: CGPoint(x:x,y:y)) }
        func line(_ x: CGFloat, _ y: CGFloat) { p.addLine(to: CGPoint(x:x,y:y)) }
        func c(_ a: CGFloat,_ b: CGFloat,_ d: CGFloat,_ e: CGFloat,_ x: CGFloat,_ y: CGFloat) {
            p.addCurve(to: CGPoint(x:x,y:y),control1:CGPoint(x:a,y:b),control2:CGPoint(x:d,y:e))
        }
        move(493,543)
        c(492,492,432,476,520,367)
        c(513,258,567,304,660,260)
        c(767,218,796,304,891,293)
        c(955,287,971,309,972,372)
        c(1000,446,1062,425,1053,515)
        c(1045,544,1002,584,983,621)
        c(948,695,900,714,879,766)
        c(846,819,786,838,696,861)
        c(592,868,552,831,519,744)
        line(526,536)
        p.closeSubpath()
        let outline = p.offsetBy(dx:-468,dy:-246)
        move(526,534)
        c(529,480,520,454,537,423)
        c(606,426,589,335,660,345)
        c(698,350,724,330,747,320)
        c(800,354,828,363,875,373)
        c(905,446,827,441,860,536)
        c(912,632,836,611,855,695)
        c(902,745,887,611,919,589)
        c(945,572,990,571,983,621)
        move(925,650); c(929,630,928,610,959,609)
        move(547,370); c(562,332,597,312,633,310)
        move(834,345); c(866,359,901,342,917,328)
        move(627,392); c(714,412,733,355,838,421)
        move(543,490); c(580,446,607,457,628,470)
        move(700,451); c(753,446,789,452,811,486)
        move(492,548); c(519,526,592,529,633,555)
        c(621,633,591,636,527,631); c(493,629,489,589,492,548)
        move(633,555); line(660,558)
        move(660,544); c(761,516,813,557,798,610)
        c(792,643,711,635,685,622); c(663,613,657,573,660,544)
        move(797,570); line(888,548)
        move(533,537); c(538,579,596,569,616,554)
        move(685,540); c(696,581,753,574,771,550)
        for x in [CGFloat(565),719] {
            for d in [CGFloat(9),3] {
                p.addEllipse(in:CGRect(x:x-d,y:549-d,width:2*d,height:2*d))
            }
        }
        move(602,620); c(571,685,620,643,624,668)
        move(685,622); c(725,687,669,678,651,655)
        move(597,666); line(550,730)
        move(705,659); c(730,707,751,734,741,754)
        move(554,754); c(593,736,585,654,737,764)
        move(580,733); c(603,704,659,720,714,746)
        c(680,784,650,733,580,744)
        move(784,715); c(793,784,750,781,748,833)
        move(578,790); c(634,766,669,786,724,807)
        return (p.offsetBy(dx:-468,dy:-246), outline)
    }()

    private func favouriteButton(_ card: RarePepe) -> some View {
        let liked = favourites.contains(card.name)
        return Button {
            var names = favourites
            if liked { names.remove(card.name) } else { names.insert(card.name) }
            saved = names.sorted().joined(separator: ",")
        } label: {
            Image(systemName: liked ? "heart.fill" : "heart")
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(Self.gold)
                .frame(width: 24, height: 24).background(.white.opacity(0.075), in: Circle())
                .overlay(Circle().strokeBorder(Self.gold.opacity(0.28), lineWidth: 0.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(liked ? "Remove from favourites" : "Add to favourites")
        .help("Toggle favourite. Right-click to browse favourites.")
        .contextMenu {
            if favourites.isEmpty { Text("No favourites yet") }
            ForEach(RarePepe.collection.filter { favourites.contains($0.name) }) { entry in
                Button(entry.name) { NSWorkspace.shared.open(entry.url) }
            }
        }
    }

    var body: some View {
        let card = selection
        GeometryReader { proxy in
            let small = proxy.size.width < 215
            let wide = proxy.size.width > 300
            HStack(spacing: small ? 9 : 14) {
                if let art = card.image {
                    Image(nsImage: art).resizable().interpolation(.high).scaledToFit()
                        .frame(width: 70, height: 98)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Self.gold.opacity(0.72), lineWidth: 0.6))
                        .shadow(color: .black.opacity(0.45), radius: 3, y: 2)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(date.formatted(.dateTime.month(.abbreviated).day()).uppercased())
                        .font(.system(size: 9, weight: .bold)).tracking(1.1).foregroundStyle(Self.gold)
                    Text(card.name).font(.system(size: 18, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.56).padding(.top, 4)
                    Text("Series 1  ·  Card \(card.number)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.84)
                        .foregroundStyle(Color(red: 0.77, green: 0.85, blue: 0.78)).padding(.top, 2)
                    Spacer(minLength: 0)
                    HStack(spacing: small ? 5 : 8) {
                        Link(destination: card.url) {
                            HStack(spacing: small ? 3 : 4) {
                                Text("View card").font(.system(size: small ? 10 : 11, weight: .semibold, design: .rounded))
                                    .lineLimit(1).minimumScaleFactor(0.85)
                                Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .bold))
                            }.padding(.horizontal, 5).frame(maxWidth: .infinity).frame(height: 24)
                            .foregroundStyle(Color(red: 0.07, green: 0.14, blue: 0.09))
                            .background(Self.gold, in: Capsule())
                        }.buttonStyle(.plain).help("View " + card.name + " on pepe.wtf")
                        favouriteButton(card)
                    }.frame(maxWidth: 132)
                }.frame(maxWidth: wide ? 175 : .infinity, alignment: .leading).frame(height: 92)
                if wide, let artist = card.artist {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ARTIST").font(.system(size: 9, weight: .bold)).tracking(1).foregroundStyle(Self.gold)
                        Text(artist).font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                }
            }
            .foregroundStyle(Self.ivory)
            .padding(.trailing, wide ? 90 : 0)
            .padding(.horizontal, small ? 9 : 12).padding(.top, 2).padding(.bottom, 10)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}
