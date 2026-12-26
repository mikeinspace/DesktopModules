import SwiftUI

/// Four frames of 16 by 16 squares. A frame holds color numbers, or -1 for an empty square.
@MainActor
final class PixelPad: ObservableObject {
    static let shared = PixelPad()
    static let side = 16
    static let empty = -1
    static let blank = [Int](repeating: empty, count: side * side)
    static let ground: UInt32 = 0x191338
    static let colors: [(UInt32, String)] = [
        (0x14182b, "Ink"), (0xffffff, "White"), (0xff4f5e, "Red"), (0xff9d3c, "Orange"), (0xffe05c, "Yellow"),
        (0x5fdc6a, "Green"), (0x3fb8ff, "Blue"), (0x6a5cff, "Violet"), (0xff86cf, "Pink")
    ]

    @Published private(set) var frames: [[Int]]
    @Published private(set) var current = 0
    @Published private(set) var playing = false
    /// What Clear removed, until something else changes.
    @Published private(set) var cleared: (frames: [[Int]], current: Int)?
    private var last: (x: Int, y: Int)?
    private var film: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = (defaults.data(forKey: "PixelPadFrames").flatMap { try? JSONDecoder().decode([[Int]].self, from: $0) }) ?? []
        frames = Self.valid(saved) ? saved : Self.sample
    }

    static func valid(_ frames: [[Int]]) -> Bool {
        frames.count == 4 && frames.allSatisfy { frame in
            frame.count == side * side && frame.allSatisfy { $0 == empty || colors.indices.contains($0) }
        }
    }

    /// A slime that squashes, then hops. A dot is an empty square and a digit is a color.
    static let sample: [[Int]] = {
        let none = "................"
        let poses: [[String]] = [
            [none, none, none, none, ".....555555.....", "...5551155555...", "..551155555555..", "..555555555555..",
             ".55505555550555.", ".55505555550555.", ".58555000555855.", ".55555555555555.", "..555555555555..", none, none, none],
            [none, none, none, none, none, none, "....55555555....", "..555115555555..",
             ".55115555555555.", "5555055555505555", "5555055555505555", "5585550005558555", "5555555555555555", none, none, none],
            [none, ".....555555.....", "....55115555....", "...5511555555...", "...5555555555...", "..555055550555..", "..555055550555..", "..585550055585..",
             "..555555555555..", "...5555555555...", "....55555555....", none, none, none, none, none],
            ["......5555......", "....55115555....", "...5511555555...", "...5555555555...", "...5505555055...", "...5505555055...", "...8555005558...", "...5555555555...",
             "....55555555....", ".....555555.....", none, none, none, none, none, none]
        ]
        return poses.map { rows in
            // The last three rows are the ground.
            rows.joined(separator: "").enumerated().map { index, mark in mark.wholeNumberValue ?? (index >= 13 * side ? 7 : empty) }
        }
    }()

    // MARK: Drawing

    func press(_ point: CGPoint, ink: Int) {
        stop()
        last = nil
        move(to: point, ink: ink)
    }

    /// Fills every square between the last one and this one.
    func move(to point: CGPoint, ink: Int) {
        func square(_ value: CGFloat) -> Int { Int(min(64, max(-64, value)).rounded(.down)) }
        let x = square(point.x), y = square(point.y)
        let from = last ?? (x, y)
        let steps = max(1, abs(x - from.x), abs(y - from.y))
        var frame = frames[current]
        for step in 0...steps {
            let part = Double(step) / Double(steps)
            let px = from.x + Int((Double(x - from.x) * part).rounded()), py = from.y + Int((Double(y - from.y) * part).rounded())
            if (0..<Self.side).contains(px), (0..<Self.side).contains(py) { frame[py * Self.side + px] = ink }
        }
        last = (x, y)
        if frame != frames[current] { frames[current] = frame }
    }

    func release() {
        last = nil
        cleared = nil
        save()
    }

    // MARK: Buttons

    func show(_ frame: Int) {
        stop()
        if frames.indices.contains(frame) { current = frame }
    }

    func copyPrevious() {
        guard current > 0 else { return }
        stop()
        cleared = nil
        frames[current] = frames[current - 1]
        save()
    }

    func clear(all: Bool = false) {
        stop()
        cleared = (frames, current)
        if all {
            frames = frames.map { _ in Self.blank }
            current = 0
        } else {
            frames[current] = Self.blank
        }
        save()
    }

    func undoClear() {
        guard let cleared else { return }
        stop()
        frames = cleared.frames
        current = cleared.current
        self.cleared = nil
        save()
    }

    func play() {
        stop()
        playing = true
        film = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(190))
                guard let self, !Task.isCancelled else { return }
                self.current = Self.next(after: self.current, in: self.frames)
            }
        }
    }

    func stop() {
        film?.cancel()
        film = nil
        if playing { playing = false }
    }

    /// Skips empty frames, so two drawings already make a loop.
    static func next(after frame: Int, in frames: [[Int]]) -> Int {
        for step in 1...frames.count {
            let next = (frame + step) % frames.count
            if frames[next] != blank { return next }
        }
        return frame
    }

    private func save() {
        if let data = try? JSONEncoder().encode(frames) { defaults.set(data, forKey: "PixelPadFrames") }
    }

    var finished: CGImage? {
        let pixels: [UInt32] = frames[current].map { PaintSheet.packed(Self.colors.indices.contains($0) ? Self.colors[$0].0 : Self.ground) }
        return Bitmap.image(pixels, width: Self.side, height: Self.side).flatMap { Bitmap.enlarged($0, by: 40) }
    }
}

struct PixelPadCard: View {
    let keepOpen: () -> Void
    var interaction: (Bool) -> Void = { _ in }
    @ObservedObject private var pad = PixelPad.shared
    @AppStorage("PixelPadInk") private var ink = 2
    private static let paper: UInt32 = 0x2b2358

    var body: some View {
        HStack(spacing: 9) {
            board
            VStack(spacing: 6) {
                inks
                reel
                controls.frame(height: 25)
            }
            .frame(maxWidth: 190)
        }
        .foregroundStyle(CardArtwork.color(0xf0ebff))
        .padding(.leading, 9).padding(.trailing, 10).padding(.bottom, 8)
        .onDisappear { pad.stop() }
    }

    private var board: some View {
        GeometryReader { proxy in
            let unit: CGFloat = max(0.1, proxy.size.width / CGFloat(PixelPad.side))
            func place(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x / unit, y: point.y / unit) }
            return PixelFrame(frame: pad.frames[pad.current], grid: !pad.playing)
                .background(CardArtwork.color(PixelPad.ground))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .pressing(active: interaction, down: { pad.press(place($0), ink: ink) },
                          moved: { pad.move(to: place($0), ink: ink) }, up: { pad.release() })
        }
        .aspectRatio(1, contentMode: .fit)
        .help("Drag to draw")
        .accessibilityElement().accessibilityLabel("Pixel drawing, frame \(pad.current + 1) of \(pad.frames.count)")
    }

    private var inks: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow { ForEach(0..<5, id: \.self) { inkButton($0) } }
            GridRow {
                ForEach(5..<9, id: \.self) { inkButton($0) }
                eraser
            }
        }
    }

    private func inkButton(_ index: Int) -> some View {
        InkButton(color: PixelPad.colors[index].0, name: PixelPad.colors[index].1, chosen: ink == index, card: Self.paper) { ink = index }
    }

    private var eraser: some View {
        let chosen: Bool = ink == PixelPad.empty
        return Button { ink = PixelPad.empty } label: {
            RoundedRectangle(cornerRadius: 5).fill(CardArtwork.color(PixelPad.ground))
                .overlay { Image(systemName: "line.diagonal").font(.system(size: 11, weight: .bold)) }
                .inkRing(chosen, card: Self.paper)
                .contentShape(Rectangle())
        }
        .buttonStyle(.card).help("Eraser").accessibilityLabel("Eraser").accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private var reel: some View {
        HStack(spacing: 4) {
            ForEach(pad.frames.indices, id: \.self) { index in
                let chosen: Bool = index == pad.current
                Button { pad.show(index) } label: {
                    PixelFrame(frame: pad.frames[index], grid: false)
                        .background(CardArtwork.color(PixelPad.ground))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay { if chosen { RoundedRectangle(cornerRadius: 5.5).strokeBorder(.white, lineWidth: 1.8).padding(-1.8) } }
                        .aspectRatio(1, contentMode: .fit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.card).help("Frame \(index + 1)").accessibilityLabel("Frame \(index + 1)")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .frame(maxHeight: 26)
    }

    private var controls: some View {
        HStack(spacing: 4) {
            Button { pad.playing ? pad.stop() : pad.play() } label: {
                face(pad.playing ? "stop.fill" : "play.fill", CardArtwork.color(0xffe05c)).foregroundStyle(CardArtwork.color(Self.paper))
            }
            .help(pad.playing ? "Stop" : "Play the frames").accessibilityLabel(pad.playing ? "Stop" : "Play")
            Button { pad.copyPrevious() } label: { face("square.on.square") }
                .disabled(pad.current == 0).opacity(pad.current == 0 ? 0.5 : 1)
                .help("Copy the frame before").accessibilityLabel("Copy the frame before")
            Button { pad.cleared == nil ? pad.clear() : pad.undoClear() } label: { face(pad.cleared == nil ? "trash" : "arrow.uturn.backward") }
                .help(pad.cleared == nil ? "Clear this frame. Right-click to clear all of them." : "Bring back what you cleared")
                .accessibilityLabel(pad.cleared == nil ? "Clear frame" : "Undo clear")
                .contextMenu { Button("Clear All Frames") { pad.clear(all: true) } }
            PictureMenu(name: "Pixel picture", keepOpen: keepOpen) {
                pad.stop()
                return pad.finished
            }
            .background(CardArtwork.color(0x46399a), in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.card)
    }

    private func face(_ icon: String, _ color: Color = CardArtwork.color(0x46399a)) -> some View {
        Image(systemName: icon).font(.system(size: 11, weight: .bold))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(color, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
    }
}

private struct PixelFrame: View {
    let frame: [Int]
    let grid: Bool

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let unit = size.width / CGFloat(PixelPad.side)
            for (index, value) in frame.enumerated() where PixelPad.colors.indices.contains(value) {
                // A little overlap hides the seams between squares.
                let square = CGRect(x: CGFloat(index % PixelPad.side) * unit, y: CGFloat(index / PixelPad.side) * unit, width: unit + 0.3, height: unit + 0.3)
                context.fill(Path(square), with: .color(CardArtwork.color(PixelPad.colors[value].0)))
            }
            guard grid else { return }
            for line in 1..<PixelPad.side {
                let width: CGFloat = line.isMultiple(of: 4) ? 0.7 : 0.35
                let at = CGFloat(line) * unit - width / 2
                context.fill(Path(CGRect(x: at, y: 0, width: width, height: size.height)), with: .color(.white.opacity(0.14)))
                context.fill(Path(CGRect(x: 0, y: at, width: size.width, height: width)), with: .color(.white.opacity(0.14)))
            }
        }
    }
}
