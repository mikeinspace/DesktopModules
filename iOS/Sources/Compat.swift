import AVFoundation
import SwiftUI
import UIKit

// The shared card files draw with a few AppKit names. These give them the same meaning on the iPhone,
// so the files in macOS/Sources need no second version.

typealias NSColor = UIColor
typealias NSImage = UIImage
typealias NSFont = UIFont
typealias NSBezierPath = UIBezierPath
typealias NSPoint = CGPoint

struct NSAppearance {
    enum Name { case aqua, darkAqua }
    let dark: Bool

    func bestMatch(from names: [Name]) -> Name? {
        let wanted: Name = dark ? .darkAqua : .aqua
        return names.contains(wanted) ? wanted : names.first
    }
}

extension UIColor {
    enum Space { case sRGB }

    convenience init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }

    convenience init(name: String?, dynamicProvider: @escaping (NSAppearance) -> UIColor) {
        self.init { traits in dynamicProvider(NSAppearance(dark: traits.userInterfaceStyle == .dark)) }
    }

    static var labelColor: UIColor { .label }
    static var secondaryLabelColor: UIColor { .secondaryLabel }
    static var windowBackgroundColor: UIColor { .systemBackground }
    static var separatorColor: UIColor { .separator }

    private var parts: (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (red, green, blue, alpha)
    }
    var redComponent: CGFloat { parts.red }
    var greenComponent: CGFloat { parts.green }
    var blueComponent: CGFloat { parts.blue }

    /// UIKit already reports components in extended sRGB.
    func usingColorSpace(_ space: Space) -> UIColor? { self }

    func blended(withFraction fraction: CGFloat, of other: UIColor) -> UIColor? {
        let from = parts, to = other.parts
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * fraction }
        return UIColor(red: mix(from.red, to.red), green: mix(from.green, to.green),
                       blue: mix(from.blue, to.blue), alpha: mix(from.alpha, to.alpha))
    }
}

extension Color {
    init(nsColor: UIColor) { self.init(uiColor: nsColor) }
}

extension Image {
    init(nsImage: UIImage) { self.init(uiImage: nsImage) }
}

extension UIImage {
    convenience init?(contentsOf url: URL) { self.init(contentsOfFile: url.path) }

    convenience init(cgImage: CGImage, size: CGSize) {
        self.init(cgImage: cgImage, scale: CGFloat(cgImage.width) / size.width, orientation: .up)
    }

    /// Draws once, at three pixels per point. AppKit's images count up from the bottom unless flipped.
    convenience init(size: CGSize, flipped: Bool, drawingHandler: @escaping (CGRect) -> Bool) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            if !flipped {
                renderer.cgContext.translateBy(x: 0, y: size.height)
                renderer.cgContext.scaleBy(x: 1, y: -1)
            }
            _ = drawingHandler(CGRect(origin: .zero, size: size))
        }
        self.init(cgImage: picture.cgImage!, scale: 3, orientation: .up)
    }
}

enum NSGraphicsContext {
    static func saveGraphicsState() { UIGraphicsGetCurrentContext()?.saveGState() }
    static func restoreGraphicsState() { UIGraphicsGetCurrentContext()?.restoreGState() }
}

/// The two kinds of gradient that the theme textures use, spread evenly across their colors.
struct NSGradient {
    private let gradient: CGGradient

    init?(colors: [UIColor]) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: colors.map(\.cgColor) as CFArray, locations: nil) else { return nil }
        self.gradient = gradient
    }

    init?(starting: UIColor, ending: UIColor) { self.init(colors: [starting, ending]) }

    func draw(in rect: CGRect, angle: CGFloat) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let turn = angle * .pi / 180
        let reach = (abs(rect.width * cos(turn)) + abs(rect.height * sin(turn))) / 2
        let offset = CGVector(dx: cos(turn) * reach, dy: sin(turn) * reach)
        context.saveGState()
        context.clip(to: rect)
        context.drawLinearGradient(gradient, start: CGPoint(x: rect.midX - offset.dx, y: rect.midY - offset.dy),
                                   end: CGPoint(x: rect.midX + offset.dx, y: rect.midY + offset.dy),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    func draw(in rect: CGRect, relativeCenterPosition center: CGPoint) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let middle = CGPoint(x: rect.midX, y: rect.midY)
        let start = CGPoint(x: middle.x + center.x * rect.width / 2, y: middle.y + center.y * rect.height / 2)
        context.saveGState()
        context.clip(to: rect)
        context.drawRadialGradient(gradient, startCenter: start, startRadius: 0, endCenter: middle,
                                   endRadius: hypot(rect.width, rect.height) / 2, options: [])
        context.restoreGState()
    }
}

@MainActor
struct NSPasteboard {
    enum Kind { case string }
    static let general = NSPasteboard()

    func clearContents() { UIPasteboard.general.items = [] }
    func setString(_ text: String, forType kind: Kind) { UIPasteboard.general.string = text }
}

final class NSSound {
    private let player: AVAudioPlayer

    init?(contentsOf url: URL, byReference: Bool) {
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        self.player = player
    }

    @discardableResult func play() -> Bool { player.play() }

    func stop() {
        player.stop()
        player.currentTime = 0
    }
}

/// The height of a stack's tab strip, which sets where the shared textures place their title bars.
enum DividerTabs {
    static let height: CGFloat = 40
}

/// The note a card just deleted, for its Undo. The Mac app also keeps a longer list on disk.
struct RemovedItem: Identifiable {
    struct IslandNote: Equatable {
        let text: String
        let bold: Bool
    }

    let id = UUID()
    let removed: Date
    var islandNote: IslandNote?
}

@MainActor
final class RecentlyRemoved: ObservableObject {
    static let shared = RecentlyRemoved()
    static let noticeTime: TimeInterval = 12
    @Published private(set) var items: [RemovedItem] = []

    func add(_ item: RemovedItem) { items = Array(([item] + items).prefix(10)) }

    func take(_ id: UUID) -> RemovedItem? {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        return items.remove(at: index)
    }
}

/// Card buttons keep their own artwork and dim while pressed.
struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension ButtonStyle where Self == CardButtonStyle {
    static var card: CardButtonStyle { CardButtonStyle() }
}

extension View {
    /// Tab stops and arrow keys belong to the Mac. VoiceOver uses each control's own adjustable action.
    func keyStop(press: @escaping () -> Void) -> some View { self }
    func keyAdjustable(_ adjust: @escaping (Int) -> Void) -> some View { self }

    func cardMenu(_ title: String) -> some View {
        Menu {
            pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Text(title).cardFont(size: 13, weight: .medium)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 22)
            .contentShape(Rectangle())
        }
    }
}

/// A slider at a card's scale. The system's has a knob as tall as a card's whole control row.
struct Slider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let edited: (Bool) -> Void
    @State private var dragging = false
    private let knob: CGFloat = 14

    init(value: Binding<Double>, in range: ClosedRange<Double>, onEditingChanged: @escaping (Bool) -> Void = { _ in }) {
        _value = value
        self.range = range
        edited = onEditingChanged
    }

    var body: some View {
        GeometryReader { proxy in
            let travel: CGFloat = max(1, proxy.size.width - knob)
            let part: CGFloat = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            let middle: CGFloat = proxy.size.height / 2
            ZStack(alignment: .topLeading) {
                Capsule().fill(.white.opacity(0.2)).frame(height: 3).offset(y: middle - 1.5)
                Capsule().fill(.tint).frame(width: knob / 2 + travel * part, height: 3).offset(y: middle - 1.5)
                Circle().fill(.white).shadow(color: .black.opacity(0.4), radius: 1, y: 0.5)
                    .frame(width: knob, height: knob).offset(x: travel * part, y: middle - knob / 2)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                if !dragging { dragging = true; edited(true) }
                move(to: Double((event.location.x - knob / 2) / travel))
            }.onEnded { _ in
                dragging = false
                edited(false)
            })
        }
        .frame(height: 21)
        .accessibilityElement()
        .accessibilityAdjustableAction { direction in
            edited(true)
            move(to: (value - range.lowerBound) / (range.upperBound - range.lowerBound) + (direction == .increment ? 0.05 : -0.05))
            edited(false)
        }
    }

    private func move(to part: Double) {
        value = range.lowerBound + min(1, max(0, part)) * (range.upperBound - range.lowerBound)
    }
}
