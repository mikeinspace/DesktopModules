import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Redraws a moving picture up to 30 times a second while any of its window can be seen.
/// With motion turned off it holds still, and moves only for a moment after a touch.
struct CalmTimeline<Content: View>: View {
    /// Changes with every touch.
    var touches = 0
    /// Off while nothing in the picture is moving.
    var running = true
    /// The pointer is down, which counts as a touch for as long as it lasts.
    var held = false
    @ViewBuilder let content: (Date) -> Content
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var seen = true
    @State private var stirred = false
    @State private var last = Date()

    var body: some View {
        let moves: Bool = running && seen && (stirred || held || (motion && !reducedMotion))
        // Read every time: SwiftUI redraws for a new beat only if the last drawing read it.
        let still = last
        content(moves ? Date() : still)
            .background { SightWatch(moves: moves, changed: { seen = $0 }, beat: { last = Date() }) }
            .task(id: touches) {
                guard touches > 0 else { return }
                stirred = true
                try? await Task.sleep(for: .seconds(2.5))
                if !Task.isCancelled { stirred = false }
            }
    }
}

/// Reports whether other windows leave any of this one in view, as desktop modules are often covered, and calls for
/// the next drawing. `TimelineView(.animation)` keeps the window busy between drawings too, which takes a whole core.
private struct SightWatch: NSViewRepresentable {
    let moves: Bool
    let changed: (Bool) -> Void
    let beat: () -> Void

    func makeNSView(context: Context) -> WatchView { WatchView() }

    func updateNSView(_ view: WatchView, context: Context) {
        view.changed = changed
        view.beat = beat
        view.moves = moves
    }

    static func dismantleNSView(_ view: WatchView, coordinator: ()) { view.stop() }

    final class WatchView: NSView {
        var changed: ((Bool) -> Void)?
        var beat: (() -> Void)?
        var moves = false { didSet { link?.isPaused = !moves } }
        private var last = true
        /// It keeps this view alive until it is stopped.
        private var link: CADisplayLink?
        private var drawn: CFTimeInterval = 0

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            stop()
            guard let window else { return }
            NotificationCenter.default.addObserver(self, selector: #selector(refresh),
                                                   name: NSWindow.didChangeOcclusionStateNotification, object: window)
            let link = displayLink(target: self, selector: #selector(tick(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
            link.isPaused = !moves
            // Also while the pointer is held down.
            link.add(to: .main, forMode: .common)
            self.link = link
            // Not during the update that adds this view.
            DispatchQueue.main.async { [weak self] in self?.refresh() }
        }

        func stop() {
            link?.invalidate()
            link = nil
        }

        @objc private func tick(_ link: CADisplayLink) {
            // A screen may refresh faster than asked. The margin allows for small differences between refreshes.
            guard link.timestamp - drawn > 1 / 30 - 0.004 else { return }
            drawn = link.timestamp
            beat?()
        }

        @objc private func refresh() {
            guard let window else { return }
            let seen = window.occlusionState.contains(.visible)
            guard seen != last else { return }
            last = seen
            changed?(seen)
        }
    }
}

/// Time between two drawings of a picture. A pause doesn't count.
struct CalmClock {
    private var last: Date?

    mutating func step(to now: Date) -> Double {
        defer { last = max(now, last ?? now) }
        guard let last else { return 0 }
        return min(0.05, max(0, now.timeIntervalSince(last)))
    }
}

/// Places a picture so that it fills a view without stretching.
struct SceneFit {
    let scale: CGFloat
    let origin: CGPoint

    init(_ scene: CGSize, filling size: CGSize) {
        scale = max(0.01, size.width / scene.width, size.height / scene.height)
        origin = CGPoint(x: (size.width - scene.width * scale) / 2, y: (size.height - scene.height * scale) / 2)
    }

    /// A point of the view, in the units its picture uses.
    func scene(_ point: CGPoint) -> CGPoint { CGPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale) }

    func apply(to context: inout GraphicsContext) {
        context.translateBy(x: origin.x, y: origin.y)
        context.scaleBy(x: scale, y: scale)
    }
}

// MARK: - Pressing

private struct Pressing: ViewModifier {
    let active: (Bool) -> Void
    let down: (CGPoint) -> Void
    let moved: (CGPoint) -> Void
    let up: () -> Void
    @GestureState private var held = false
    @State private var pressed = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($held) { _, state, _ in state = true }
                .onChanged { event in
                    if pressed { return moved(event.location) }
                    pressed = true
                    active(true)
                    down(event.startLocation)
                    if event.location != event.startLocation { moved(event.location) }
                })
            // Also when macOS cancels the drag, which ends it without a last event.
            .onChange(of: held) { if !held { finish() } }
            .onDisappear(perform: finish)
    }

    private func finish() {
        guard pressed else { return }
        pressed = false
        up()
        active(false)
    }
}

extension View {
    /// Follows the pointer from a press to its release, in this view's own points.
    /// `active` keeps the Island open meanwhile.
    func pressing(active: @escaping (Bool) -> Void, down: @escaping (CGPoint) -> Void,
                  moved: @escaping (CGPoint) -> Void = { _ in }, up: @escaping () -> Void = {}) -> some View {
        modifier(Pressing(active: active, down: down, moved: moved, up: up))
    }

    /// Lets a card's picture run up behind its header.
    func behindHeader() -> some View { modifier(BehindHeader()) }
}

private struct BehindHeader: ViewModifier {
    @Environment(\.cardExtraHeight) private var extra
    func body(content: Content) -> some View { content.padding(.top, extra - IslandDashboardModule.headerHeight) }
}

// MARK: - Drawing into pictures

enum Bitmap {
    static let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    /// An empty picture. Its origin is at the top left when `flipped`.
    static func context(_ width: Int, _ height: Int, flipped: Bool = true) -> CGContext? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        if flipped {
            context?.translateBy(x: 0, y: CGFloat(height))
            context?.scaleBy(x: 1, y: -1)
        }
        return context
    }

    static func color(_ hex: UInt32, _ opacity: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: opacity)
    }

    /// A picture from rows of red, green, blue and opacity bytes.
    static func image(_ bytes: Data, width: Int, height: Int, alpha: CGImageAlphaInfo) -> CGImage? {
        guard bytes.count == width * height * 4, let provider = CGDataProvider(data: bytes as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: alpha.rawValue), provider: provider, decode: nil,
                       shouldInterpolate: true, intent: .defaultIntent)
    }

    static func image(_ pixels: [UInt32], width: Int, height: Int, alpha: CGImageAlphaInfo = .noneSkipLast) -> CGImage? {
        image(pixels.withUnsafeBufferPointer { Data(buffer: $0) }, width: width, height: height, alpha: alpha)
    }

    /// Larger, with every pixel still a square.
    static func enlarged(_ image: CGImage, by scale: Int) -> CGImage? {
        guard let context = context(image.width * scale, image.height * scale, flipped: false) else { return nil }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width * scale, height: image.height * scale))
        return context.makeImage()
    }
}

// MARK: - Bundled scenes

/// The rendered pictures behind Zen Garden, Fish Tank, Fortune Cookie, Metronome and Boiled Sweets, in `Resources/Scenes`.
enum ScenePicture {
    /// A picture, unpacked so that parts of it can be drawn at once.
    static func load(_ name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "Scenes"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let packed = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let context = Bitmap.context(packed.width, packed.height, flipped: false) else { return nil }
        context.draw(packed, in: CGRect(x: 0, y: 0, width: packed.width, height: packed.height))
        return context.makeImage()
    }

    static func image(_ name: String) -> Image? { load(name).map { Image(decorative: $0, scale: 1) } }

    /// Part of a picture, with its top and height as shares of the whole.
    struct Piece {
        let image: Image
        let top: CGFloat, height: CGFloat
    }

    /// A picture cut into equal pieces, row by row. `overlap` adds pixels to the bottom of all but the last row.
    static func pieces(_ name: String, across: Int, down: Int, overlap: Int = 0) -> [Piece] {
        guard let whole = load(name) else { return [] }
        let width = whole.width / across, tall = CGFloat(whole.height)
        return (0..<down).flatMap { row -> [Piece] in
            let top = whole.height * row / down
            let height = min(whole.height, whole.height * (row + 1) / down + overlap) - top
            return (0..<across).compactMap { column -> Piece? in
                let part = CGRect(x: column * width, y: top, width: width, height: height)
                guard let cut = whole.cropping(to: part) else { return nil }
                return Piece(image: Image(decorative: cut, scale: 1), top: CGFloat(top) / tall, height: CGFloat(height) / tall)
            }
        }
    }
}

// MARK: - Keeping pictures

/// What the drawing cards do with a finished picture.
@MainActor
enum CardPicture {
    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Desktop Modules/Pictures", isDirectory: true)
    }

    nonisolated static func png(_ image: CGImage) -> Data? {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    static func copy(_ image: CGImage) -> Bool {
        guard let data = png(image) else { return false }
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setData(data, forType: .png)
    }

    static func save(_ image: CGImage, name: String) -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = name + ".png"
        NSApp.activate()
        guard let data = png(image), panel.runModal() == .OK, let url = panel.url else { return false }
        return written { try data.write(to: url, options: .atomic) }
    }

    /// Photo Frame links to files, so it gets a copy that later drawing can't change.
    static func frame(_ image: CGImage, name: String) -> Bool {
        written { try addToFrame(image, name: name, folder: folder, defaults: .standard) }
    }

    static func addToFrame(_ image: CGImage, name: String, folder: URL, defaults: UserDefaults) throws {
        guard let data = png(image) else { throw CocoaError(.fileWriteUnknown) }
        var links: [FileLink] = []
        if let saved = defaults.data(forKey: "ShelfPhotos"), !saved.isEmpty { links = try JSONDecoder().decode([FileLink].self, from: saved) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("\(name) \(UUID().uuidString.prefix(8)).png")
        try data.write(to: file, options: .withoutOverwriting)
        let link = FileLink(url: file)
        defaults.set(try JSONEncoder().encode(links + [link]), forKey: "ShelfPhotos")
        defaults.set(link.id.uuidString, forKey: "ShelfPhotoSelection")
        // Show the new picture for a full turn of the slideshow.
        defaults.set(Date().timeIntervalSince1970 + SlideshowStep.interval, forKey: "ShelfPhotoDeadline")
    }

    private static func written(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            return true
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
            return false
        }
    }
}

/// The button that saves, copies or frames a drawing. Its card draws the background.
struct PictureMenu: View {
    let name: String
    var size: CGFloat = 11
    /// Words in place of the symbol.
    var title: String?
    let keepOpen: () -> Void
    let picture: () -> CGImage?
    @State private var done = 0
    @State private var showsDone = false

    var body: some View {
        Menu {
            Button("Save Picture…") {
                keepOpen()
                finish { CardPicture.save($0, name: name) }
            }
            Button("Copy Picture") { finish { CardPicture.copy($0) } }
            Button("Send to Photo Frame") { finish { CardPicture.frame($0, name: name) } }
        } label: {
            Group {
                if let title { Text(showsDone ? "Done" : title) } else { Image(systemName: showsDone ? "checkmark" : "square.and.arrow.down") }
            }
            .font(.system(size: size, weight: .bold))
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help("Save, copy or frame this picture").accessibilityLabel("Keep picture")
        .task(id: done) {
            guard done > 0 else { return }
            showsDone = true
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { showsDone = false }
        }
    }

    private func finish(_ work: (CGImage) -> Bool) {
        if let image = picture(), work(image) { done += 1 }
    }
}

/// One color in a card's palette, ringed when chosen.
struct InkButton: View {
    let color: UInt32
    let name: String
    let chosen: Bool
    let card: UInt32
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            RoundedRectangle(cornerRadius: 5).fill(CardArtwork.color(color))
                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.25), lineWidth: 0.8) }
                .inkRing(chosen, card: card)
                .contentShape(Rectangle())
        }
        .buttonStyle(.card).help(name).accessibilityLabel(name).accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

extension View {
    func inkRing(_ shown: Bool, card: UInt32) -> some View {
        background {
            if shown {
                RoundedRectangle(cornerRadius: 8).fill(.white).padding(-3)
                RoundedRectangle(cornerRadius: 6.2).fill(CardArtwork.color(card)).padding(-1.2)
            }
        }
    }
}
