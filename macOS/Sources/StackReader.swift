import AppKit
import SwiftUI

/// A drawn page and the places on it that respond to a click.
struct StackPage {
    struct Spot: Identifiable {
        enum Kind { case button(StackAction), reading(String) }
        let id: Int
        let name: String
        let frame: CGRect
        let kind: Kind
    }

    let image: NSImage
    let size: CGSize
    let spots: [Spot]
}

/// Draws a card much as its Mac would have: picture, then parts, background first.
@MainActor
struct StackPainter {
    let stack: StackFile
    let card: StackFile.Layer

    private var size: CGSize { CGSize(width: stack.width, height: stack.height) }

    func page() -> StackPage? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: stack.width * 2, pixelsHigh: stack.height * 2,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let bitmap = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        let context = bitmap.cgContext
        context.translateBy(x: 0, y: size.height * 2)
        context.scaleBy(x: 2, y: -2)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        context.setFillColor(.white)
        context.fill(CGRect(origin: .zero, size: size))

        var spots: [StackPage.Spot] = []
        if let background = stack.backgrounds[card.background] { draw(background, inBackground: true, context, &spots) }
        draw(card, inBackground: false, context, &spots)
        rep.size = size
        let image = NSImage(size: size)
        image.addRepresentation(rep)
        return StackPage(image: image, size: size, spots: spots)
    }

    private func draw(_ layer: StackFile.Layer, inBackground: Bool, _ context: CGContext, _ spots: inout [StackPage.Spot]) {
        if layer.showsPicture, let picture = stack.picture(layer.picture), let image = Self.image(picture) {
            Self.place(image, in: CGRect(origin: .zero, size: size), context)
        }
        for part in layer.parts where part.visible && !part.frame.isEmpty {
            let text = stack.text(of: part, on: card, inBackground: inBackground)
            context.saveGState()
            let overflows = part.isField ? drawField(part, text, context) : drawButton(part, text, context)
            context.restoreGState()
            let kind: StackPage.Spot.Kind
            if part.isField {
                guard overflows else { continue }
                kind = .reading(text)
            } else {
                let action = StackAction(script: part.script)
                guard part.enabled, action != .none else { continue }
                kind = .button(action)
            }
            spots.append(StackPage.Spot(id: spots.count, name: part.name.isEmpty ? (part.isField ? "Text" : "Button") : part.name,
                                        frame: part.frame, kind: kind))
        }
    }

    // MARK: Pictures

    private static func image(_ picture: StackFile.Picture) -> CGImage? {
        var pixels = [UInt8](repeating: 0, count: picture.pixels.count * 4)
        for (index, value) in picture.pixels.enumerated() where value > 0 {
            let level: UInt8 = value == 1 ? 255 : 0
            pixels[index * 4] = level
            pixels[index * 4 + 1] = level
            pixels[index * 4 + 2] = level
            pixels[index * 4 + 3] = 255
        }
        return image(pixels, width: picture.width, height: picture.height)
    }

    private static func icon(_ bits: [UInt8]) -> CGImage? {
        var pixels = [UInt8](repeating: 0, count: 32 * 32 * 4)
        for index in 0..<1024 where bits[index / 8] & (0x80 >> UInt8(index % 8)) != 0 { pixels[index * 4 + 3] = 255 }
        return image(pixels, width: 32, height: 32)
    }

    private static func image(_ pixels: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// The page's coordinates run down, and images would otherwise land upside down.
    private static func place(_ image: CGImage, in frame: CGRect, _ context: CGContext) {
        context.saveGState()
        context.interpolationQuality = .none
        context.translateBy(x: frame.minX, y: frame.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: frame.size))
        context.restoreGState()
    }

    // MARK: Parts

    private func box(_ frame: CGRect, radius: CGFloat = 0, fill: Bool = true, line: CGFloat = 1, _ context: CGContext) {
        let inset = frame.insetBy(dx: line / 2, dy: line / 2)
        guard inset.width > 0, inset.height > 0 else { return }
        let radius = min(radius, inset.width / 2, inset.height / 2)
        let path = CGPath(roundedRect: inset, cornerWidth: radius, cornerHeight: radius, transform: nil)
        if fill {
            context.addPath(path)
            context.setFillColor(.white)
            context.fillPath()
        }
        guard line > 0 else { return }
        context.addPath(path)
        context.setStrokeColor(.black)
        context.setLineWidth(line)
        context.strokePath()
    }

    private func shadow(_ frame: CGRect, radius: CGFloat = 0, _ context: CGContext) -> CGRect {
        let face = CGRect(x: frame.minX, y: frame.minY, width: max(1, frame.width - 2), height: max(1, frame.height - 2))
        let corner = min(radius, face.width / 2, face.height / 2)
        context.addPath(CGPath(roundedRect: face.offsetBy(dx: 2, dy: 2), cornerWidth: corner, cornerHeight: corner, transform: nil))
        context.setFillColor(.black)
        context.fillPath()
        box(face, radius: radius, context)
        return face
    }

    /// Returns whether some of the text doesn't fit.
    private func drawField(_ part: StackFile.Part, _ text: String, _ context: CGContext) -> Bool {
        var face = part.frame
        switch part.style {
        case .transparent: break
        case .opaque: box(face, line: 0, context)
        case .shadow: face = shadow(face, context)
        case .scrolling:
            box(face, context)
            let track = CGRect(x: face.maxX - 16, y: face.minY, width: 16, height: face.height)
            if face.width > 32 {
                box(track, context)
                face.size.width -= 15
            }
        default: box(face, context)
        }
        let margin: CGFloat = part.wideMargins ? 8 : 4
        let room = face.insetBy(dx: margin, dy: part.wideMargins ? 6 : 2)
        guard room.width > 0, room.height > 0 else { return false }
        let words = NSAttributedString(string: text, attributes: attributes(part, field: true))
        let line = part.lineHeight > 0 ? CGFloat(part.lineHeight) : CGFloat(max(9, part.size)) * 1.33
        context.clip(to: face)
        if part.showsLines {
            context.setStrokeColor(.black)
            context.setLineWidth(0.5)
            context.setLineDash(phase: 0, lengths: [1, 2])
            for y in stride(from: room.minY + line, to: face.maxY, by: line) {
                context.move(to: CGPoint(x: room.minX, y: y))
                context.addLine(to: CGPoint(x: room.maxX, y: y))
            }
            context.strokePath()
        }
        words.draw(with: CGRect(x: room.minX, y: room.minY, width: room.width, height: 100_000), options: .usesLineFragmentOrigin)
        let needed = words.boundingRect(with: CGSize(width: room.width, height: 100_000), options: .usesLineFragmentOrigin).height
        return needed > face.maxY - room.minY + line / 2
    }

    private func drawButton(_ part: StackFile.Part, _ text: String, _ context: CGContext) -> Bool {
        var face = part.frame
        switch part.style {
        case .opaque: box(face, line: 0, context)
        case .rectangle, .scrolling: box(face, context)
        case .roundRect: face = shadow(face, radius: 7, context)
        case .shadow, .popup: face = shadow(face, context)
        case .standard: box(face, radius: 7, context)
        case .normal:
            box(face, radius: 11, line: 3, context)
            face = face.insetBy(dx: 4, dy: 4)
            box(face, radius: 7, context)
        case .transparent, .oval, .checkBox, .radio: break
        }
        // A background button's highlight on this card is kept as its text.
        let on = part.shared ? part.highlighted : text == "1" || part.highlighted
        context.clip(to: part.frame)
        switch part.style {
        case .checkBox, .radio:
            let mark = CGRect(x: face.minX + 3, y: face.midY - 6, width: 12, height: 12)
            box(mark, radius: part.style == .radio ? 6 : 0, context)
            context.setFillColor(.black)
            if on, part.style == .radio { context.fillEllipse(in: mark.insetBy(dx: 3, dy: 3)) }
            if on, part.style == .checkBox {
                context.setStrokeColor(.black)
                context.strokeLineSegments(between: [CGPoint(x: mark.minX, y: mark.minY), CGPoint(x: mark.maxX, y: mark.maxY),
                                                     CGPoint(x: mark.maxX, y: mark.minY), CGPoint(x: mark.minX, y: mark.maxY)])
            }
            if part.showsName { title(part.name, part, in: CGRect(x: mark.maxX + 5, y: face.minY, width: face.maxX - mark.maxX - 5, height: face.height), .left) }
        case .popup:
            let first = text.split(separator: "\n").first.map(String.init) ?? ""
            let label = part.showsName ? CGFloat(min(part.titleWidth, Int(face.width))) : 0
            if label > 0 { title(part.name, part, in: CGRect(x: face.minX + 3, y: face.minY, width: label, height: face.height), .left) }
            title(first, part, in: CGRect(x: face.minX + label + 6, y: face.minY, width: face.width - label - 20, height: face.height), .left)
            context.setFillColor(.black)
            context.addLines(between: [CGPoint(x: face.maxX - 14, y: face.midY - 3), CGPoint(x: face.maxX - 4, y: face.midY - 3), CGPoint(x: face.maxX - 9, y: face.midY + 3)])
            context.fillPath()
        default:
            if part.icon != 0 {
                let label: CGFloat = part.showsName ? 12 : 0
                let frame = CGRect(x: face.midX - 16, y: (face.midY - 16 - label / 2).rounded(), width: 32, height: 32)
                if let icon = stack.icon(part.icon).flatMap(Self.icon) {
                    Self.place(icon, in: frame, context)
                } else {
                    // The icon belonged to HyperCard or was lost in copying. Show that something is here to click.
                    context.setStrokeColor(.black)
                    context.setLineWidth(1)
                    context.setLineDash(phase: 0, lengths: [2, 2])
                    context.stroke(frame.insetBy(dx: 4.5, dy: 4.5).intersection(face.insetBy(dx: 0.5, dy: 0.5)))
                }
                if part.showsName { title(part.name, part, in: CGRect(x: face.minX, y: frame.maxY - 2, width: face.width, height: 14), .center, size: 9) }
            } else if part.showsName {
                title(part.name, part, in: face, Self.alignment(part))
            }
            if on {
                context.setBlendMode(.difference)
                context.setFillColor(.white)
                context.fill(face.insetBy(dx: 1, dy: 1))
            }
        }
        return false
    }

    private static func alignment(_ part: StackFile.Part) -> NSTextAlignment {
        part.alignment == 1 ? .center : part.alignment == -1 ? .right : .left
    }

    private func title(_ name: String, _ part: StackFile.Part, in frame: CGRect, _ alignment: NSTextAlignment, size: CGFloat? = nil) {
        var attributes = attributes(part, field: false)
        if let size, let font = attributes[.font] as? NSFont { attributes[.font] = NSFont(descriptor: font.fontDescriptor, size: size) ?? font }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byClipping
        attributes[.paragraphStyle] = paragraph
        if !part.enabled { attributes[.foregroundColor] = NSColor(white: 0.5, alpha: 1) }
        let words = NSAttributedString(string: name, attributes: attributes)
        let height = words.size().height
        words.draw(in: CGRect(x: frame.minX, y: frame.midY - height / 2, width: max(0, frame.width), height: height))
    }

    private func attributes(_ part: StackFile.Part, field: Bool) -> [NSAttributedString.Key: Any] {
        let size = CGFloat(part.size == 0 ? 12 : min(200, part.size))
        let usual = [0: "Chicago", 1: "Geneva", 2: "New York", 3: "Geneva", 4: "Monaco", 20: "Times", 21: "Helvetica", 22: "Courier"]
        let name = stack.fonts[part.font] ?? usual[part.font] ?? "Geneva"
        var font: NSFont
        switch name {
        // These left with the old Mac, so use the nearest one that comes with macOS.
        case "Chicago", "Charcoal": font = .systemFont(ofSize: size, weight: .semibold)
        case "New York":
            let system = NSFont.systemFont(ofSize: size)
            font = system.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? system
        default: font = NSFont(name: name, size: size) ?? NSFont(name: "Geneva", size: size) ?? .systemFont(ofSize: size)
        }
        if part.face & 0x01 != 0 { font = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask) }
        if part.face & 0x02 != 0 { font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = Self.alignment(part)
        if field, part.fixedLines, part.lineHeight > 0 {
            paragraph.minimumLineHeight = CGFloat(part.lineHeight)
            paragraph.maximumLineHeight = CGFloat(part.lineHeight)
        }
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black, .paragraphStyle: paragraph]
        if part.face & 0x04 != 0 { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        return attributes
    }
}

/// An original stack that comes with the app. Settings keep its file name, so don't rename one.
struct StackSample: Identifiable, Equatable {
    let id: String
    let title: String
    var url: URL? { Bundle.main.url(forResource: id, withExtension: "stack") }

    static let pondNotes = StackSample(id: "PondNotes", title: "Pond Notes")
    static let all = [pondNotes, StackSample(id: "BlockByBlock", title: "Block by Block"),
                      StackSample(id: "LowTide", title: "Low Tide"), StackSample(id: "WinterSky", title: "Winter Sky")]
}

/// One open stack for the whole app, so the card and its window turn pages together.
@MainActor
final class StackReader: ObservableObject {
    static let shared = StackReader()
    private static let mostRecent = 5

    enum Overlay: Equatable { case scripts, reading(String) }

    @Published private(set) var stack: StackFile?
    @Published private(set) var title = ""
    @Published private(set) var index = 0
    @Published private(set) var page: StackPage?
    @Published private(set) var loading = false
    @Published private(set) var note = ""
    @Published var overlay: Overlay?
    @Published private(set) var recents: [String]
    /// The sample on show, or nil for a stack of the owner's.
    @Published private(set) var sample: StackSample?
    private var history: [Int] = []
    private var work: Task<Void, Never>?
    private var window: NSWindow?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        recents = defaults.stringArray(forKey: "StackReaderRecents") ?? []
    }

    var count: Int { stack?.cards.count ?? 0 }

    /// Opens the last stack, or the last sample, the first time a card appears.
    func wake() {
        guard stack == nil, !loading, note.isEmpty else { return }
        let saved = defaults.string(forKey: "StackReaderPath") ?? ""
        let card = defaults.integer(forKey: "StackReaderCard")
        if !saved.isEmpty, FileManager.default.fileExists(atPath: saved) {
            open(URL(fileURLWithPath: saved), card: card)
        } else {
            let last = defaults.string(forKey: "StackReaderSample")
            openSample(StackSample.all.first { $0.id == last } ?? .pondNotes, card: saved.isEmpty ? card : 0)
        }
    }

    func openSample(_ sample: StackSample, card: Int = 0) {
        guard let url = sample.url else {
            note = "Choose Open to read a stack."
            return
        }
        read(url, sample: sample, card: card)
    }

    func open(_ url: URL, card: Int = 0) { read(url, sample: nil, card: card) }

    private func read(_ url: URL, sample: StackSample?, card: Int) {
        work?.cancel()
        loading = true
        note = ""
        work = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) { () -> Result<StackFile, Error> in
                Result { try StackFile(contentsOf: url) }
            }.value
            guard let self, !Task.isCancelled else { return }
            loading = false
            switch result {
            case .success(let stack):
                if let sample { show(stack, sample: sample, card: card) } else { show(stack, at: url, card: card) }
            case .failure(let error): note = Self.reason(error)
            }
        }
    }

    func show(_ stack: StackFile, sample: StackSample, card: Int = 0) {
        self.sample = sample
        defaults.set("", forKey: "StackReaderPath")
        defaults.set(sample.id, forKey: "StackReaderSample")
        show(stack, title: sample.title, card: card)
    }

    func show(_ stack: StackFile, at url: URL, card: Int = 0) {
        sample = nil
        recents = Array(([url.path] + recents.filter { $0 != url.path }).prefix(Self.mostRecent))
        defaults.set(url.path, forKey: "StackReaderPath")
        defaults.set(recents, forKey: "StackReaderRecents")
        show(stack, title: url.deletingPathExtension().lastPathComponent, card: card)
    }

    private func show(_ stack: StackFile, title: String, card: Int) {
        self.stack = stack
        self.title = title
        history = []
        window?.title = title
        turn(to: stack.index(of: card) ?? 0)
    }

    static func reason(_ error: Error) -> String {
        switch error as? StackFile.Failure {
        case .notAStack: "That isn’t a HyperCard stack."
        case .tooOld: "HyperCard 1 stacks can’t be read. HyperCard 2 can convert them."
        case .locked: "This stack is locked with a password."
        case .damaged: "This stack is damaged and has no readable cards."
        case .tooLarge: "Stacks over 64 MB can’t be opened."
        case nil: "The stack couldn’t be read. It may have moved."
        }
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.title = "Open a HyperCard Stack"
        panel.message = "Choose a stack that has been copied out of its disk image or archive."
        panel.prompt = "Open"
        NSApp.activate()
        if panel.runModal() == .OK, let url = panel.url { open(url) }
    }

    // MARK: Turning pages

    private func turn(to next: Int) {
        guard let stack, stack.cards.indices.contains(next) else { return }
        index = next
        note = ""
        overlay = nil
        page = StackPainter(stack: stack, card: stack.cards[next]).page()
        defaults.set(stack.cards[next].id, forKey: "StackReaderCard")
    }

    func go(to next: Int) {
        guard next != index else { return }
        history.append(index)
        if history.count > 100 { history.removeFirst() }
        turn(to: next)
    }

    func step(_ offset: Int) {
        guard count > 0 else { return }
        go(to: ((index + offset) % count + count) % count)
    }

    func press(_ spot: StackPage.Spot) {
        switch spot.kind {
        case .reading(let text): overlay = .reading(text)
        case .button(let action): follow(action)
        }
    }

    func follow(_ action: StackAction) {
        guard let stack else { return }
        overlay = nil
        note = ""
        var target: Int?
        switch action {
        case .none: return
        case .unsupported:
            note = "This button’s script can’t run here."
            return
        case .otherStack:
            note = "This button opens another stack."
            return
        case .back:
            if let last = history.popLast() { turn(to: last) }
            return
        case .offset(let offset): return step(offset)
        case .position(let place): target = place
        case .last: target = count - 1
        case .id(let id): target = stack.index(of: id)
        case .named(let name): target = stack.cards.firstIndex { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        }
        if let target, stack.cards.indices.contains(target) { go(to: target) } else { note = "That card isn’t in this stack." }
    }

    /// Looks through the following cards first, then comes round to this one.
    func find(_ words: String) {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let stack, !words.isEmpty else { return }
        overlay = nil
        for offset in 1...count {
            let next = (index + offset) % count
            guard stack.searchable(stack.cards[next]).localizedCaseInsensitiveContains(words) else { continue }
            if next == index { note = "Only this card mentions “\(words)”." } else { go(to: next) }
            return
        }
        note = "No card mentions “\(words)”."
    }

    func toggleScripts() { overlay = overlay == .scripts ? nil : .scripts }

    /// Every script on this page, ready to read.
    var scripts: String {
        guard let stack, stack.cards.indices.contains(index) else { return "" }
        if stack.hidesScripts { return "This stack keeps its scripts private." }
        let card = stack.cards[index]
        var all: [String] = []
        func add(_ owner: String, _ script: String) {
            let script = script.trimmingCharacters(in: .whitespacesAndNewlines)
            if !script.isEmpty { all.append("-- \(owner)\n\(script)") }
        }
        func add(_ parts: [StackFile.Part]) {
            for part in parts {
                let kind = part.isField ? "Field" : "Button"
                add(part.name.isEmpty ? "\(kind) \(part.id)" : "\(kind) “\(part.name)”", part.script)
            }
        }
        add(card.parts)
        add("Card", card.script)
        if let background = stack.backgrounds[card.background] {
            add(background.parts)
            add("Background", background.script)
        }
        add("Stack", stack.script)
        return all.isEmpty ? "No scripts on this card." : all.joined(separator: "\n\n")
    }

    func enlarge() {
        wake()
        if window == nil {
            let next = NSWindow(contentViewController: NSHostingController(rootView: StackWindowView(reader: self)))
            next.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            next.isReleasedWhenClosed = false
            let room = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1280, height: 800)
            let page = page?.size ?? CGSize(width: 512, height: 342)
            let scale = max(1, min(2, (room.width - 80) / page.width, (room.height - 140) / page.height))
            next.setContentSize(CGSize(width: page.width * scale, height: page.height * scale + StackWindowView.barHeight))
            next.contentMinSize = CGSize(width: 480, height: 340)
            next.center()
            window = next
        }
        window?.title = title.isEmpty ? "Stack Reader" : title
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

/// The current page with its buttons, and any text or note above it.
private struct StackPageView: View {
    @ObservedObject var reader: StackReader
    var textSize: CGFloat = Readability.smallest

    private var shape: CGSize { reader.page?.size ?? CGSize(width: 512, height: 342) }

    var body: some View {
        ZStack {
            Color.white
            if let page = reader.page {
                Image(nsImage: page.image).resizable().interpolation(.high)
                    .accessibilityElement().accessibilityLabel(description)
                GeometryReader { proxy in
                    let scale = proxy.size.width / page.size.width
                    ForEach(page.spots) { spot in
                        Button { reader.press(spot) } label: { Color.clear.contentShape(Rectangle()) }
                            .buttonStyle(.card).accessibilityLabel(spot.name)
                            .frame(width: spot.frame.width * scale, height: spot.frame.height * scale)
                            .offset(x: spot.frame.minX * scale, y: spot.frame.minY * scale)
                    }
                }
            } else if reader.loading {
                ProgressView().controlSize(.small)
            }
            if let overlay = reader.overlay { panel(overlay) }
        }
        .overlay(alignment: .bottom) { if !reader.note.isEmpty { note } }
        .aspectRatio(shape, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(CardArtwork.color(0x1d2f2b), lineWidth: 1) }
    }

    private var description: String {
        guard let stack = reader.stack, stack.cards.indices.contains(reader.index) else { return "Page" }
        return stack.searchable(stack.cards[reader.index])
    }

    private var note: some View {
        Text(reader.note).font(.system(size: textSize, weight: .medium)).foregroundStyle(.white)
            .multilineTextAlignment(.leading).minimumScaleFactor(0.8)
            .padding(.horizontal, 7).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
            .background(CardArtwork.color(0x1d2f2b))
    }

    private func panel(_ overlay: StackReader.Overlay) -> some View {
        let text: String = if case .reading(let words) = overlay { words } else { reader.scripts }
        return ScrollView {
            Text(text).font(.system(size: textSize, design: overlay == .scripts ? .monospaced : .default))
                .foregroundStyle(CardArtwork.color(0xeef5ef)).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading).padding(7).padding(.trailing, 12)
        }
        .background(CardArtwork.color(0x1d2f2b))
        .overlay(alignment: .topTrailing) {
            Button { reader.overlay = nil } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: textSize + 3)).foregroundStyle(CardArtwork.color(0xf5c56b))
                    .padding(4).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Back to the page").accessibilityLabel("Close")
        }
    }
}

struct StackReaderCard: View {
    @ObservedObject private var reader = StackReader.shared
    var interaction: (Bool) -> Void = { _ in }
    private let ink = CardArtwork.color(0x1d2f2b)

    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            StackPageView(reader: reader).frame(maxWidth: .infinity, maxHeight: .infinity)
            controls.frame(width: 46)
        }
        .foregroundStyle(ink).buttonStyle(.card)
        .padding(.horizontal, 9).padding(.bottom, 8)
        .onAppear { reader.wake() }
    }

    private var controls: some View {
        VStack(spacing: 4) {
            Text(reader.count > 0 ? "\(reader.index + 1) of \(reader.count)" : " ").font(.system(size: 11, weight: .semibold))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).frame(height: 12)
            HStack(spacing: 4) {
                Button { reader.step(-1) } label: { key { Image(systemName: "chevron.left") } }.accessibilityLabel("Previous card")
                Button { reader.step(1) } label: { key { Image(systemName: "chevron.right") } }.accessibilityLabel("Next card")
            }
            .disabled(reader.count < 2)
            // Drawn beneath the menu, because a menu keeps only the text of its own label.
            key { Text("Open") }.accessibilityHidden(true)
                .overlay {
                    Menu { stacks } label: { Color.clear.contentShape(Rectangle()) }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                        .accessibilityLabel("Open a stack").help("Open a HyperCard stack")
                }
            Button { reader.toggleScripts() } label: { key(pressed: reader.overlay == .scripts) { Text("Script") } }
                .help("Read the scripts on this card")
            Button { reader.enlarge() } label: { key { Text("Enlarge") } }
                .help("Open this stack in a window, where you can also search it")
        }
    }

    @ViewBuilder private var stacks: some View {
        Button("Choose a File…") {
            interaction(true)
            reader.choose()
            interaction(false)
        }
        if !reader.recents.isEmpty {
            Divider()
            ForEach(reader.recents, id: \.self) { path in
                Button(URL(fileURLWithPath: path).lastPathComponent) { reader.open(URL(fileURLWithPath: path)) }
            }
        }
        Section("Samples") {
            ForEach(StackSample.all) { sample in
                Toggle(sample.title, isOn: Binding(get: { reader.sample == sample }, set: { _ in reader.openSample(sample) }))
            }
        }
    }

    private func key<Label: View>(pressed: Bool = false, @ViewBuilder _ label: () -> Label) -> some View {
        label().font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, maxHeight: 20)
            .background {
                RoundedRectangle(cornerRadius: 5).fill(CardArtwork.color(pressed ? 0xf5c56b : 0xfbfaf4))
                    .shadow(color: CardArtwork.color(0x93a59c), radius: 0, y: 1)
            }
            .contentShape(Rectangle())
    }
}

private struct StackWindowView: View {
    static let barHeight: CGFloat = 46
    @ObservedObject var reader: StackReader
    @State private var words = ""

    var body: some View {
        VStack(spacing: 0) {
            StackPageView(reader: reader, textSize: 13).frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 8) {
                Button { reader.step(-1) } label: { Image(systemName: "chevron.left") }
                    .keyboardShortcut(.leftArrow, modifiers: .command).accessibilityLabel("Previous card")
                Button { reader.step(1) } label: { Image(systemName: "chevron.right") }
                    .keyboardShortcut(.rightArrow, modifiers: .command).accessibilityLabel("Next card")
                Text("\(reader.index + 1) of \(max(1, reader.count))").monospacedDigit()
                Button("Script") { reader.toggleScripts() }
                Button("Open…") { reader.choose() }
                Spacer(minLength: 8)
                TextField("Find", text: $words).textFieldStyle(.roundedBorder).frame(maxWidth: 200).onSubmit { reader.find(words) }
                Button("Next Match") { reader.find(words) }.disabled(words.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .foregroundStyle(CardArtwork.color(0x1d2f2b))
            .padding(.horizontal, 12).frame(height: Self.barHeight)
        }
        .background(CardArtwork.color(0xc3d2ca))
        .environment(\.colorScheme, .light)
    }
}
