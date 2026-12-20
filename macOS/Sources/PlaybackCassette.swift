import SwiftUI

/// The tape shell scales independently of the transport buttons below it.
struct PlaybackCassette: View {
    static let preference = "PlaybackCassetteAppearance"
    static let amber = Color(red: 0.94, green: 0.65, blue: 0.22)
    let title: String
    let artist: String
    let spinning: Bool
    var meter = false
    var spectrum = false

    private static let shell = Bundle.main.url(forResource: "PlaybackCassette", withExtension: "png")
        .flatMap(NSImage.init(contentsOf:))

    var body: some View {
        GeometryReader { proxy in
            let aspect = Self.shell.map { $0.size.width / $0.size.height } ?? (540.0 / 328)
            let w = min(proxy.size.width, proxy.size.height * aspect)
            let h = w / aspect
            let showsArtist = proxy.size.width >= 190 && !artist.isEmpty
            ZStack(alignment: .topLeading) {
                if let shell = Self.shell {
                    TimelineView(.animation(minimumInterval: 1/18, paused: !spinning)) { tick in
                        Canvas { context, size in
                            let picture = context.resolve(Image(nsImage: shell))
                            // Draw and rotate in photograph coordinates so the metal collars stay still.
                            context.scaleBy(x: size.width / 540, y: size.height / 328)
                            let bounds = CGRect(x: 0, y: 0, width: 540, height: 328)
                            context.draw(picture, in: bounds)
                            if spinning {
                                let phase = tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) * 120
                                for x: CGFloat in [138,402] {
                                    var reel = context
                                    reel.clip(to: Path(ellipseIn: CGRect(x:x-29,y:162-29,width:58,height:58)))
                                    reel.translateBy(x:x,y:162)
                                    reel.rotate(by:.degrees(phase))
                                    reel.translateBy(x:-x,y:-162)
                                    reel.draw(picture,in:bounds)
                                }
                            }
                        }
                    }
                }
                if meter {
                    Group {
                        if spectrum {
                            SoundStrip(style: .spectrum, sample: false, playing: true)
                        } else {
                            IslandWaveform(playing: spinning)
                        }
                    }
                    .frame(width:w*0.25,height:h*0.15)
                    .position(x:w*0.50,y:h*0.50)
                    .allowsHitTesting(false).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.system(size: showsArtist ? min(11, h * 0.128) : min(13, h * 0.18), weight: .bold))
                    if showsArtist { Text(artist).font(.system(size: min(9, h * 0.10), weight: .medium)) }
                }
                .lineLimit(1).foregroundStyle(Color(white: 0.10))
                .frame(width: w * 0.84,height:h * 0.26,alignment:.leading)
                .position(x:w*0.50,y:h*0.225)
            }
            .frame(width:w,height:h)
            .frame(maxWidth:.infinity, maxHeight:.infinity)
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel([title,artist].filter { !$0.isEmpty }.joined(separator:", "))
        .help([title,artist].filter { !$0.isEmpty }.joined(separator:" — "))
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
