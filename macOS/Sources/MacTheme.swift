import AppKit
import SwiftUI

/// The effect sits beneath interactive content and must never intercept a drag.
final class MacGlassView: NSVisualEffectView {
    static let columnFill = NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return ModuleBackground.Color(hex: dark ? 0x393647 : 0xf7f7f8).appKitColor
    }

    static func cardFill(for appearance: NSAppearance) -> NSColor {
        let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return NSColor.white.withAlphaComponent(dark ? 0.11 : 0.56)
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        material = .titlebar
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        sheen.startPoint = CGPoint(x: 0, y: 0)
        sheen.endPoint = CGPoint(x: 1, y: 1)
        layer?.addSublayer(sheen)
        updateTint()
    }

    private let sheen = CAGradientLayer()

    override func layout() {
        super.layout()
        sheen.frame = bounds
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateTint()
    }

    private func updateTint() {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let stops: [UInt32] = dark ? [0x34304f, 0x19172f, 0x34254a] : [0xf7f7f8, 0xe8e9ea, 0xf1f2f3]
        sheen.colors = stops.map {
            ModuleBackground.Color(hex: $0).appKitColor.withAlphaComponent(dark ? 0.70 : 0.78).cgColor
        }
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    var outline: IslandOutline? {
        didSet {
            if oldValue?.notch != outline?.notch || oldValue?.corner != outline?.corner ||
                oldValue?.expansion != outline?.expansion { updateMask() }
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        let changed = frame.size != newSize
        super.setFrameSize(newSize)
        if changed { updateMask() }
    }

    private func updateMask() {
        guard let outline, !bounds.isEmpty else { return }
        // Behind-window blur is composited outside SwiftUI's clip shape.
        maskImage = NSImage(size: bounds.size, flipped: true) { rect in
            NSColor.black.setFill()
            NSBezierPath(cgPath: outline.path(in: rect).cgPath).fill()
            return true
        }
    }
}

struct MacIslandGlass: NSViewRepresentable {
    let outline: IslandOutline

    func makeNSView(context: Context) -> MacGlassView { MacGlassView(frame: .zero) }

    func updateNSView(_ view: MacGlassView, context: Context) {
        view.appearance = NSAppearance(named: context.environment.colorScheme == .dark ? .darkAqua : .aqua)
        view.outline = outline
    }
}

struct MacBatteryGauges: View {
    let batteries: [IslandBattery]
    @Environment(\.themeCraft) private var craft

    var body: some View {
        HStack(spacing: 3) {
            ForEach(batteries.prefix(4)) { device in
                let low = device.percent <= 20 && !device.charging
                let color: Color = craft == .pocket ? ThemeCraft.signal(craft, good: !low) : low ? .red : .green
                VStack(spacing: 5) {
                    ZStack {
                        Circle().stroke(.primary.opacity(0.13), lineWidth: 4)
                        Circle().trim(from: 0, to: CGFloat(device.percent) / 100)
                            .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: device.icon)
                            .font(.system(size: batteries.count > 3 ? 14 : 18, weight: .medium))
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 45, maxHeight: 45)
                    .padding(3)
                    HStack(spacing: 1) {
                        if device.charging { Image(systemName: "bolt.fill").foregroundStyle(color) }
                        Text("\(device.percent)%").monospacedDigit()
                    }.cardFont(size: 14, weight: .bold).frame(height: 17)
                    Text(device.cardName).cardFont(size: 10, weight: .medium).foregroundStyle(.secondary)
                }
                .lineLimit(1).minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity)
                .help(device.name + (device.charging ? " · Charging" : ""))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(device.name), \(device.percent) percent" + (device.charging ? ", charging" : ""))
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 7)
    }
}

/// The accent in force where a view is drawn, including a card's own surface.
private struct IslandAccentKey: EnvironmentKey {
    static var defaultValue: Color { IslandColors.accent }
}

private struct MacAccentKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    var islandAccent: Color {
        get { self[IslandAccentKey.self] }
        set { self[IslandAccentKey.self] = newValue }
    }
    var macAccent: Color? {
        get { self[MacAccentKey.self] }
        set { self[MacAccentKey.self] = newValue }
    }
}
