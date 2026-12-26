import SwiftUI

enum PaintTool: String, CaseIterable {
    case pencil = "Pencil", brush = "Brush", spray = "Spray can", fill = "Fill", eraser = "Eraser"

    /// Half the width of a stroke.
    var reach: Int {
        switch self {
        case .brush: 4
        case .eraser: 7
        default: 1
        }
    }
}

/// A small picture drawn pixel by pixel, without smoothing.
struct PaintSheet: Equatable {
    static let width = 304, height = 150
    private(set) var pixels = [UInt32](repeating: PaintSheet.packed(0xffffff), count: PaintSheet.width * PaintSheet.height)

    /// A color as it is stored: red, green, blue and opacity bytes in that order.
    static func packed(_ color: UInt32) -> UInt32 {
        (0xff00_0000 | (color & 255) << 16 | (color & 0xff00) | color >> 16 & 255).littleEndian
    }

    private mutating func set(_ x: Int, _ y: Int, _ ink: UInt32) {
        if x >= 0, y >= 0, x < Self.width, y < Self.height { pixels[y * Self.width + x] = ink }
    }

    mutating func dot(_ x: Double, _ y: Double, _ radius: Int, _ color: UInt32) {
        let ink = Self.packed(color), x = Int(x.rounded()), y = Int(y.rounded())
        for down in -radius...radius {
            let room = Double(radius * radius - down * down) + Double(radius) * 0.8
            let half = Int(max(0, room).squareRoot())
            for across in -half...half { set(x + across, y + down, ink) }
        }
    }

    mutating func line(_ from: CGPoint, _ to: CGPoint, _ radius: Int, _ color: UInt32) {
        let steps = max(1, Int(max(abs(to.x - from.x), abs(to.y - from.y)).rounded(.up)))
        // A pointer far outside the sheet must not take long to follow.
        guard steps < 5000 else { return }
        for step in 0...steps {
            let part = Double(step) / Double(steps)
            dot(from.x + (to.x - from.x) * part, from.y + (to.y - from.y) * part, radius, color)
        }
    }

    mutating func spray(_ center: CGPoint, _ color: UInt32) {
        for _ in 0..<16 {
            let angle = Double.random(in: 0..<(2 * .pi)), far = Double.random(in: 0...1).squareRoot() * 11
            set(Int((center.x + cos(angle) * far).rounded()), Int((center.y + sin(angle) * far).rounded()), Self.packed(color))
        }
    }

    /// Fills every touching pixel of one color with another.
    mutating func fill(_ x: Int, _ y: Int, _ color: UInt32) {
        guard x >= 0, y >= 0, x < Self.width, y < Self.height else { return }
        let from = pixels[y * Self.width + x], to = Self.packed(color)
        guard from != to else { return }
        var waiting = [y * Self.width + x]
        while let at = waiting.popLast() {
            guard pixels[at] == from else { continue }
            pixels[at] = to
            let column = at % Self.width
            if column > 0 { waiting.append(at - 1) }
            if column < Self.width - 1 { waiting.append(at + 1) }
            if at >= Self.width { waiting.append(at - Self.width) }
            if at < Self.width * (Self.height - 1) { waiting.append(at + Self.width) }
        }
    }

    var image: CGImage? { Bitmap.image(pixels, width: Self.width, height: Self.height) }

    init() {}

    init?(png: Data) {
        guard let image = NSBitmapImageRep(data: png)?.cgImage, image.width == Self.width, image.height == Self.height,
              let context = Bitmap.context(Self.width, Self.height, flipped: false), let data = context.data else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: Self.width, height: Self.height))
        let rows = data.bindMemory(to: UInt32.self, capacity: Self.width * Self.height)
        pixels = Array(UnsafeBufferPointer(start: rows, count: Self.width * Self.height))
    }

    /// A house in the country, drawn with the card's own tools.
    static let sample: PaintSheet = {
        var sheet = PaintSheet()
        func draw(_ color: UInt32, _ radius: Int = 1, _ lines: [(Double, Double, Double, Double)]) {
            for line in lines { sheet.line(CGPoint(x: line.0, y: line.1), CGPoint(x: line.2, y: line.3), radius, color) }
        }
        func dots(_ color: UInt32, _ places: [(Double, Double, Int)]) { for place in places { sheet.dot(place.0, place.1, place.2, color) } }
        let black: UInt32 = 0x000000, white: UInt32 = 0xffffff, yellow: UInt32 = 0xffe11f, green: UInt32 = 0x25a53a
        draw(black, 1, [(0, 112, 60, 98), (60, 98, 150, 108), (150, 108, 230, 96), (230, 96, 303, 106)])
        sheet.fill(5, 5, 0x1fb4e8)
        sheet.fill(5, 145, green)
        dots(yellow, [(258, 32, 15)])
        draw(yellow, 1, [(258, 6, 258, 12), (258, 52, 258, 58), (232, 32, 238, 32), (278, 32, 284, 32),
                         (240, 14, 244, 18), (272, 46, 276, 50), (276, 14, 272, 18), (244, 46, 240, 50)])
        for y in 71...123 { draw(white, 0, [(92, Double(y), 159, Double(y))]) }
        draw(black, 1, [(92, 70, 92, 124), (160, 70, 160, 124), (92, 124, 160, 124), (84, 72, 126, 40), (126, 40, 168, 72), (84, 72, 168, 72)])
        draw(black, 1, [(118, 124, 118, 96), (118, 96, 134, 96), (134, 96, 134, 124)])
        draw(black, 1, [(140, 82, 152, 82), (152, 82, 152, 92), (152, 92, 140, 92), (140, 92, 140, 82)])
        draw(black, 1, [(100, 82, 111, 82), (111, 82, 111, 92), (111, 92, 100, 92), (100, 92, 100, 82)])
        sheet.fill(126, 60, 0xe8261c)
        sheet.fill(126, 110, 0x8a4b22)
        sheet.fill(146, 87, yellow)
        sheet.fill(105, 87, yellow)
        draw(0x8a4b22, 3, [(212, 118, 212, 84)])
        dots(green, [(212, 66, 13), (200, 76, 13), (224, 76, 13)])
        dots(0xe8261c, [(204, 70, 2), (218, 62, 2), (226, 78, 2), (210, 80, 2)])
        dots(white, [(40, 30, 9), (52, 26, 11), (66, 31, 8)])
        dots(0xff8fc4, [(20, 132, 3), (48, 126, 3), (256, 128, 3), (284, 136, 3)])
        return sheet
    }()
}

/// One picture for the whole app, so the Island and a module never overwrite each other's.
@MainActor
final class PaintStudio: ObservableObject {
    static let shared = PaintStudio()
    static let mostUndo = 25
    @Published private(set) var image: CGImage?
    @Published private(set) var canUndo = false
    private(set) var sheet: PaintSheet { didSet { image = sheet.image } }
    private var past: [PaintSheet] = []
    private var last: CGPoint?
    private var tool = PaintTool.pencil
    private var color: UInt32 = 0
    private var spraying: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sheet = defaults.data(forKey: "PaintPicture").flatMap(PaintSheet.init(png:)) ?? .sample
        image = sheet.image
    }

    func press(_ point: CGPoint, tool: PaintTool, color: UInt32) {
        remember()
        self.tool = tool
        self.color = tool == .eraser ? 0xffffff : color
        last = point
        switch tool {
        case .fill: sheet.fill(Int(point.x.rounded(.down)), Int(point.y.rounded(.down)), color)
        case .spray:
            sheet.spray(point, color)
            // Paint keeps coming while the button is held.
            spraying = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(25))
                    guard let self, !Task.isCancelled, let last = self.last else { return }
                    self.sheet.spray(last, self.color)
                }
            }
        default: sheet.line(point, point, tool.reach, self.color)
        }
    }

    func move(to point: CGPoint) {
        guard let from = last, tool != .fill else { return }
        last = point
        if tool == .spray { sheet.spray(point, color) } else { sheet.line(from, point, tool.reach, color) }
    }

    func release() {
        spraying?.cancel()
        spraying = nil
        last = nil
        save()
    }

    func undo() {
        guard let old = past.popLast() else { return }
        sheet = old
        canUndo = !past.isEmpty
        save()
    }

    func clear() {
        remember()
        sheet = PaintSheet()
        save()
    }

    /// Large enough to print or frame, with every pixel still sharp.
    var finished: CGImage? { sheet.image.flatMap { Bitmap.enlarged($0, by: 4) } }

    private func remember() {
        past.append(sheet)
        if past.count > Self.mostUndo { past.removeFirst() }
        canUndo = true
    }

    private func save() {
        if let data = sheet.image.flatMap(CardPicture.png) { defaults.set(data, forKey: "PaintPicture") }
    }
}

struct PaintCard: View {
    let keepOpen: () -> Void
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var studio = PaintStudio.shared
    @AppStorage("PaintTool") private var tool = PaintTool.pencil
    @AppStorage("PaintColor") private var color = 4
    @Environment(\.cardExtraHeight) private var extra

    static let colors: [(UInt32, String)] = [
        (0x000000, "Black"), (0xffffff, "White"), (0x7f7f7f, "Gray"), (0x8a4b22, "Brown"), (0xe8261c, "Red"), (0xff8a14, "Orange"),
        (0xffe11f, "Yellow"), (0x25a53a, "Green"), (0x1fb4e8, "Sky blue"), (0x2438c9, "Blue"), (0x8d2bb8, "Purple"), (0xff8fc4, "Pink")
    ]
    private var ink: UInt32 { Self.colors.indices.contains(color) ? Self.colors[color].0 : 0 }

    var body: some View {
        HStack(spacing: 5) {
            kit.frame(width: 54)
            VStack(spacing: 4) {
                // The drawing comes first. The colors take the height that is left.
                sheet.layoutPriority(1)
                pots.frame(minHeight: 14)
            }
        }
        .foregroundStyle(CardArtwork.color(0x17181b))
        .padding(.horizontal, 7).padding(.bottom, 7)
    }

    private var sheet: some View {
        GeometryReader { proxy in
            let scale: CGFloat = CGFloat(PaintSheet.width) / max(1, proxy.size.width)
            func place(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x * scale, y: point.y * scale) }
            return Color.white
                .overlay {
                    if let image = studio.image { Image(decorative: image, scale: 1).resizable().interpolation(.none) }
                }
                .pressing(active: interaction, down: { studio.press(place($0), tool: tool, color: ink) },
                          moved: { studio.move(to: place($0)) }, up: { studio.release() })
        }
        .aspectRatio(CGFloat(PaintSheet.width) / CGFloat(PaintSheet.height), contentMode: .fit)
        .overlay { Rectangle().strokeBorder(CardArtwork.color(0x6c7076), lineWidth: 1).padding(-1).allowsHitTesting(false) }
        .help("Drag to draw")
        .accessibilityElement().accessibilityLabel("Drawing")
    }

    private var pots: some View {
        // Where the card is taller, two rows keep the colors from turning into long strips.
        let rows = extra > 0 ? 2 : 1
        let columns = Self.colors.count / rows
        return VStack(spacing: 1.2) {
            ForEach(0..<rows, id: \.self) { row in potRow(row * columns..<(row + 1) * columns) }
        }
        .buttonStyle(.card)
    }

    private func potRow(_ colors: Range<Int>) -> some View {
        HStack(spacing: 1.2) {
            ForEach(colors, id: \.self) { index in
                let chosen: Bool = index == color
                Button {
                    color = index
                    if tool == .eraser { tool = .pencil }
                } label: {
                    CardArtwork.color(Self.colors[index].0)
                        .overlay {
                            if chosen {
                                Rectangle().strokeBorder(.white, lineWidth: 2.6)
                                Rectangle().strokeBorder(.black, lineWidth: 1.2)
                            } else {
                                BevelEdge(raised: false, width: 0.8)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .help(Self.colors[index].1).accessibilityLabel(Self.colors[index].1)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }

    private var kit: some View {
        Grid(horizontalSpacing: 2, verticalSpacing: 2) {
            GridRow { toolButton(.pencil); toolButton(.brush) }
            GridRow { toolButton(.spray); toolButton(.fill) }
            GridRow {
                toolButton(.eraser)
                action("arrow.uturn.backward", "Undo") { studio.undo() }.disabled(!studio.canUndo).opacity(studio.canUndo ? 1 : 0.55)
            }
            GridRow {
                action("trash", "Clear the picture") { studio.clear() }
                PictureMenu(name: "Paint picture", keepOpen: keepOpen) { studio.finished }
                    .background { KitFace(pressed: false) }
            }
        }
        .buttonStyle(.card)
    }

    private func toolButton(_ choice: PaintTool) -> some View {
        let chosen: Bool = choice == tool
        return Button { tool = choice } label: {
            PaintToolIcon(tool: choice)
                .foregroundStyle(CardArtwork.color(chosen ? 0x1430b8 : 0x17181b))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { KitFace(pressed: chosen) }
                .contentShape(Rectangle())
        }
        .help(choice.rawValue).accessibilityLabel(choice.rawValue).accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func action(_ icon: String, _ label: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { KitFace(pressed: false) }
                .contentShape(Rectangle())
        }
        .help(label).accessibilityLabel(label)
    }
}

/// The square edges of an early desktop's buttons.
private struct BevelEdge: View {
    let raised: Bool
    var width: CGFloat = 1

    var body: some View {
        Canvas { context, size in
            let corner = Path { path in
                path.addLines([CGPoint(x: 0, y: size.height), .zero, CGPoint(x: size.width, y: 0)])
            }
            let other = Path { path in
                path.addLines([CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height), CGPoint(x: size.width, y: 0)])
            }
            let light = Color.white.opacity(raised ? 1 : 0.6), dark = Color.black.opacity(raised ? 0.45 : 0.4)
            // Half of each stroke falls outside.
            context.stroke(other, with: .color(raised ? dark : light), lineWidth: 2 * width)
            context.stroke(corner, with: .color(raised ? light : dark), lineWidth: 2 * width)
        }
        .allowsHitTesting(false)
    }
}

private struct KitFace: View {
    let pressed: Bool

    var body: some View {
        CardArtwork.color(pressed ? 0xeceef0 : 0xd5d8dc).overlay { BevelEdge(raised: !pressed) }
    }
}

private struct PaintToolIcon: View {
    let tool: PaintTool
    private static let can = Path(drawing: "M8 21V11L10 9H15L17 11V21zM10.500 9V6H14.500V9")
    private static let mist = Path(drawing: "M7 4h.1M4 2.500h.1M4 6h.1M1.500 4h.1")
    private static let bucket = Path(drawing: "M4 12L12 4L19 11L11 19z")
    private static let handle = Path(drawing: "M9 7L6 3")
    private static let drop = Path(drawing: "M21 14Q24 20 21 20.500T21 14z")

    var body: some View {
        switch tool {
        case .pencil: symbol("pencil")
        case .brush: symbol("paintbrush.pointed.fill")
        case .eraser: symbol("eraser")
        case .spray, .fill:
            Canvas { context, size in
                let unit = min(size.width, size.height) / 24
                context.scaleBy(x: unit, y: unit)
                let line = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                if tool == .spray {
                    context.stroke(Self.can, with: .foreground, style: line)
                    context.stroke(Self.mist, with: .foreground, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                } else {
                    context.fill(Self.bucket, with: .foreground)
                    context.stroke(Self.bucket, with: .foreground, style: line)
                    context.stroke(Self.handle, with: .foreground, style: line)
                    context.fill(Self.drop, with: .foreground)
                }
            }
            .frame(width: 16, height: 16)
        }
    }

    private func symbol(_ name: String) -> some View { Image(systemName: name).font(.system(size: 12, weight: .semibold)) }
}
