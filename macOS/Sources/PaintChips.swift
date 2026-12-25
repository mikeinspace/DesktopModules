#if os(macOS)
import AppKit
#endif
import SwiftUI

enum PaintFormat: String, CaseIterable {
    case hex = "HEX"
    case rgb = "RGB"
    case hsl = "HSL"

    var next: Self {
        switch self {
        case .hex: .rgb
        case .rgb: .hsl
        case .hsl: .hex
        }
    }

    func text(_ color: UInt32) -> String {
        let red = Int(color >> 16 & 255), green = Int(color >> 8 & 255), blue = Int(color & 255)
        switch self {
        case .hex: return String(format: "#%06X", color & 0xffffff)
        case .rgb: return "rgb(\(red), \(green), \(blue))"
        case .hsl:
            let high = max(red, green, blue), low = min(red, green, blue)
            let light = Double(high + low) / 510
            let range = Double(high - low)
            guard range > 0 else { return "hsl(0, 0%, \(Int((light * 100).rounded()))%)" }
            let saturation = range / 255 / (1 - abs(2 * light - 1))
            var hue: Double
            if high == red {
                hue = Double(green - blue) / range
            } else if high == green {
                hue = Double(blue - red) / range + 2
            } else {
                hue = Double(red - green) / range + 4
            }
            hue = (hue * 60 + 360).truncatingRemainder(dividingBy: 360)
            return "hsl(\(Int(hue.rounded()) % 360), \(Int((saturation * 100).rounded()))%, \(Int((light * 100).rounded()))%)"
        }
    }
}

/// Colors kept from the screen, shared by every Paint Chips card.
@MainActor
final class PaintRack: ObservableObject {
    static let shared = PaintRack()
    static let limit = 10
    static let starters: [UInt32] = [0xe4572e, 0xf3a712, 0x4c9f70, 0x2e86ab, 0x5b3f8c]
    @Published private(set) var chips: [UInt32]
    private let defaults: UserDefaults
    #if os(macOS)
    private var sampler: NSColorSampler?
    #endif

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = (defaults.array(forKey: "PaintChips") as? [Int])?.compactMap { UInt32(exactly: $0) }
        chips = saved.map { Array($0.prefix(Self.limit)) } ?? Self.starters
    }

    /// Newest first. Picking a color again brings its chip to the front.
    func keep(_ color: UInt32) {
        chips = Array(([color] + chips.filter { $0 != color }).prefix(Self.limit))
        save()
    }

    func remove(_ color: UInt32) {
        chips.removeAll { $0 == color }
        save()
    }

    private func save() { defaults.set(chips.map(Int.init), forKey: "PaintChips") }

    /// The macOS eyedropper reads only the color that is clicked, so it needs no screen recording access.
    func pick(_ done: @escaping (UInt32?) -> Void) {
        #if os(macOS)
        guard sampler == nil else { return done(nil) }
        let sampler = NSColorSampler()
        self.sampler = sampler
        sampler.show { [weak self] color in
            let value = color.flatMap(Self.value)
            Task { @MainActor in
                self?.sampler = nil
                if let value { self?.keep(value) }
                done(value)
            }
        }
        #else
        // The iPhone's picker has an eyedropper of its own, along with a grid, a spectrum and sliders.
        PhoneColorPicker.show(starting: chips.first) { [weak self] color in
            let value = color.flatMap(Self.value)
            if let value { self?.keep(value) }
            done(value)
        }
        #endif
    }

    nonisolated static func value(_ color: NSColor) -> UInt32? {
        guard let color = color.usingColorSpace(.sRGB) else { return nil }
        func byte(_ part: CGFloat) -> UInt32 { UInt32((min(1, max(0, part)) * 255).rounded()) }
        return byte(color.redComponent) << 16 | byte(color.greenComponent) << 8 | byte(color.blueComponent)
    }
}

struct PaintChipsCard: View {
    var wide = false
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var rack = PaintRack.shared
    @AppStorage("PaintFormat") private var format = PaintFormat.hex
    @State private var copied: UInt32?
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    private var slots: Int { wide ? PaintRack.limit : 5 }
    /// Chips sit on pale card unless the card has its own dark surface.
    private var ink: Color { CardLayout.override(.paintChips) == nil ? CardArtwork.color(0x26282c) : .white }

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 5) {
                ForEach(rack.chips.prefix(slots), id: \.self) { chip($0) }
                ForEach(0..<max(0, slots - rack.chips.count), id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(ink.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .accessibilityHidden(true)
                }
            }
            HStack(spacing: 5) {
                Text(message).accessibilityLabel(copied.map { "Copied " + format.text($0) } ?? message)
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(ink)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    format = format.next
                    // The clipboard still holds the last notation.
                    copied = nil
                } label: {
                    label(format.rawValue).frame(width: 34).background(ink.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                }
                .foregroundStyle(ink)
                .help("Copy colors as HEX, RGB or HSL").accessibilityLabel("Color format").accessibilityValue(format.rawValue)
                Button(action: pick) {
                    HStack(spacing: 3) {
                        Image(systemName: "eyedropper").font(.system(size: 9, weight: .bold))
                        label("Pick")
                    }
                    .frame(width: 52).background(CardArtwork.color(0x26282c), in: RoundedRectangle(cornerRadius: 6))
                }
                .foregroundStyle(.white)
                .help(Platform.touch ? "Pick a color" : "Pick a color anywhere on the screen")
            }
            .buttonStyle(.card)
        }
        .padding(.horizontal, 9).padding(.top, 2).padding(.bottom, 8)
    }

    private var message: String {
        if let copied {
            // The format button names the notation, so a narrow panel has room for the whole value.
            return "✓ " + format.text(copied).filter { !"rgbhsl()%".contains($0) }
        }
        return rack.chips.isEmpty ? "Pick a color" : "\(Platform.press) to copy"
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .bold)).frame(height: 21)
    }

    private func chip(_ color: UInt32) -> some View {
        let raised: Bool = copied == color
        return Button { copy(color) } label: {
            VStack(spacing: 0) {
                CardArtwork.color(color)
                Text(PaintFormat.hex.text(color).dropFirst())
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(CardArtwork.color(0x26282c))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 1)
                    .frame(maxWidth: .infinity).frame(height: 15)
                    .background(.white)
            }
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .shadow(color: .black.opacity(raised ? 0.4 : 0.25), radius: raised ? 3 : 1, y: raised ? 3 : 1)
            .rotationEffect(.degrees(raised ? -2 : 0))
            .offset(y: raised ? -2 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.card)
        .contextMenu {
            ForEach(PaintFormat.allCases, id: \.self) { choice in
                Button("Copy \(choice.text(color))") { format = choice; copy(color) }
            }
            Divider()
            Button("Remove Chip") { rack.remove(color) }
        }
        .help(format.text(color)).accessibilityLabel("Copy \(format.text(color))")
    }

    private func copy(_ color: UInt32) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(format.text(color), forType: .string)
        withAnimation(motion && !reducedMotion ? .easeOut(duration: 0.16) : nil) { copied = color }
    }

    private func pick() {
        interaction(true)
        rack.pick { color in
            interaction(false)
            if let color { copy(color) }
        }
    }
}
