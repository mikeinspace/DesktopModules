import AppKit
import SwiftUI

/// The effect sits beneath interactive content and must never intercept a drag.
final class MacGlassView: NSVisualEffectView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        material = .sidebar
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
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
        view.outline = outline
    }
}

struct MacBatteryGauges: View {
    let batteries: [IslandBattery]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(batteries.prefix(4)) { device in
                let color: Color = device.percent <= 20 && !device.charging ? .red : .green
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
                    }.font(.system(size: 14, weight: .bold))
                    Text(device.cardName).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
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

private struct MacAccentKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    var macAccent: Color? {
        get { self[MacAccentKey.self] }
        set { self[MacAccentKey.self] = newValue }
    }
}
