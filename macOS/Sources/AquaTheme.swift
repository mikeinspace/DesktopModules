import SwiftUI

// Aqua's own card title bars, buttons, progress and calendar page.

struct AquaHeaderBand: View {
    var body: some View {
        LinearGradient(stops: [.init(color: .white, location: 0), .init(color: CardArtwork.color(0xdfe3e8), location: 0.5),
                               .init(color: CardArtwork.color(0xd0d5dc), location: 0.52), .init(color: CardArtwork.color(0xf1f3f5), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .overlay(alignment: .bottom) { CardArtwork.color(0xa3abb6).frame(height: 1) }
    }
}

/// Aqua's own card border, or the lit edge other cards share.
struct CardEdge: View {
    @Environment(\.strongContrast) private var strong
    let craft: ThemeCraft?
    let radius: CGFloat
    let top: Double
    let bottom: Double

    var body: some View {
        if craft == .aqua {
            AquaCardEdge(radius: radius)
        } else {
            let light = LinearGradient(colors: [.white.opacity(top), .white.opacity(bottom)], startPoint: .top, endPoint: .bottom)
            let shape = RoundedRectangle(cornerRadius: radius)
            if strong {
                // A light line inside a dark one shows on any card and any panel.
                shape.strokeBorder(.black, lineWidth: 3).overlay { shape.inset(by: 0.75).strokeBorder(.white, lineWidth: 1.5) }
                    .allowsHitTesting(false)
            } else {
                shape.strokeBorder(light).allowsHitTesting(false)
            }
        }
    }
}

struct AquaCardEdge: View {
    let radius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: radius).strokeBorder(CardArtwork.color(0x7f8a99).opacity(0.75), lineWidth: 1)
            .allowsHitTesting(false)
    }
}

/// The face behind the selected page and the playback buttons.
struct AquaButtonFace: View {
    var active = false

    var body: some View {
        Capsule().fill(LinearGradient(stops: active ? [
            .init(color: CardArtwork.color(0xe3f1ff), location: 0), .init(color: CardArtwork.color(0x86bff8), location: 0.48),
            .init(color: CardArtwork.color(0x4b98ee), location: 0.52), .init(color: CardArtwork.color(0xb5e2ff), location: 1)
        ] : [
            .init(color: .white, location: 0), .init(color: CardArtwork.color(0xe6e8eb), location: 0.48),
            .init(color: CardArtwork.color(0xcfd3d8), location: 0.52), .init(color: .white, location: 1)
        ], startPoint: .top, endPoint: .bottom))
        .overlay { Capsule().strokeBorder(CardArtwork.color(active ? 0x1c4f94 : 0x000000).opacity(active ? 0.8 : 0.32), lineWidth: 1) }
        .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
    }
}

/// Striped progress. The caller handles scrubbing.
struct AquaProgress: View {
    let fraction: Double

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            let filled = CGRect(x: 0, y: 0, width: (size.width * min(1, max(0, fraction)) * 2).rounded() / 2, height: size.height)
            context.clip(to: Path(roundedRect: bounds, cornerRadius: size.height / 2))
            context.fill(Path(bounds), with: .linearGradient(Gradient(colors: [CardArtwork.color(0xaeb3ba), .white]),
                                                             startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var bar = context
            bar.clip(to: Path(roundedRect: filled, cornerRadius: size.height / 2))
            bar.fill(Path(filled), with: .color(CardArtwork.color(0x3a8bee)))
            for x in stride(from: -size.height, to: filled.maxX, by: 14) {
                var stripe = Path()
                stripe.addLines([CGPoint(x: x, y: size.height), CGPoint(x: x + 5, y: 0), CGPoint(x: x + 12, y: 0),
                                 CGPoint(x: x + 7, y: size.height)])
                bar.fill(stripe, with: .color(CardArtwork.color(0x7cb8fa)))
            }
            bar.fill(Path(CGRect(x: 0, y: 0, width: filled.width, height: size.height * 0.45)), with: .color(.white.opacity(0.45)))
        }
    }
}

/// Today's date as a calendar page.
struct AquaDay: View {
    let date: Date

    var body: some View {
        VStack(spacing: 1) {
            Text(date, format: .dateTime.weekday(.abbreviated)).textCase(.uppercase)
                .font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 17)
                .background(LinearGradient(colors: [CardArtwork.color(0xf0705f), CardArtwork.color(0xc02a1e)], startPoint: .top, endPoint: .bottom))
            Text(date, format: .dateTime.day()).font(.system(size: 28, weight: .semibold))
            Text(date, format: .dateTime.month(.abbreviated)).textCase(.uppercase)
                .font(.system(size: 11, weight: .semibold)).padding(.bottom, 4)
        }
        .foregroundStyle(ThemeCraft.aqua.ink)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
    }
}
