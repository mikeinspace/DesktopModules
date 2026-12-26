import AppKit
import ImageIO
import SwiftUI

/// `tiles` lists the piece in each place. The highest number is the gap.
struct SlidingBoard: Equatable, Codable {
    let size: Int
    private(set) var tiles: [Int]
    private(set) var moves = 0

    init(size: Int, tiles: [Int]? = nil) {
        self.size = size
        self.tiles = tiles ?? Array(0..<size * size)
    }

    /// Moves the gap about at random, so the picture can always be put back.
    init<Source: RandomNumberGenerator>(shuffled size: Int, using source: inout Source) {
        self.init(size: size)
        var hole = gap
        var last = -1
        repeat {
            for _ in 0..<size * size * 25 {
                let near = [hole % size > 0 ? hole - 1 : -1, (hole + 1) % size > 0 ? hole + 1 : -1, hole - size, hole + size]
                    .filter { tiles.indices.contains($0) && $0 != last }
                guard let next = near.randomElement(using: &source) else { return }
                tiles.swapAt(hole, next)
                last = hole
                hole = next
            }
        } while solved
    }

    var gap: Int { size * size - 1 }
    var hole: Int { tiles.firstIndex(of: gap) ?? gap }
    var solved: Bool { tiles.indices.allSatisfy { tiles[$0] == $0 } }

    /// Whether a saved board can be solved. Half of all arrangements can't.
    var isSound: Bool {
        guard [3, 4].contains(size), tiles.sorted() == Array(0..<size * size), moves >= 0 else { return false }
        let steps = size - 1 - hole % size + size - 1 - hole / size
        let swaps = tiles.indices.reduce(0) { total, place in total + tiles[place...].filter { $0 < tiles[place] }.count }
        return (steps + swaps) % 2 == 0
    }

    /// Slides every piece between a place and the gap, when they share a row or column.
    @discardableResult mutating func slide(_ place: Int) -> Bool {
        var hole = hole
        let column: Bool = place % size == hole % size
        guard tiles.indices.contains(place), place != hole, !solved, column || place / size == hole / size else { return false }
        let step = (column ? size : 1) * (place > hole ? 1 : -1)
        while hole != place {
            tiles.swapAt(hole, hole + step)
            hole += step
            moves += 1
        }
        return true
    }

    /// Moves the piece beside the gap in the direction of an arrow key.
    @discardableResult mutating func push(_ dx: Int, _ dy: Int) -> Bool {
        let x = hole % size - dx, y = hole / size - dy
        return (0..<size).contains(x) && (0..<size).contains(y) && slide(y * size + x)
    }
}

@MainActor
final class SlidingSession: ObservableObject {
    static let shared = SlidingSession()
    static let preference = "SlidingTiles"
    private struct Saved: Codable {
        let board: SlidingBoard
        let picture: String
    }

    @Published private(set) var board: SlidingBoard
    @Published private(set) var image: CGImage?
    /// A drawing's name, or the ID of a photo in Photo Frame.
    private(set) var picture: String
    private let defaults: UserDefaults
    private let scenes: [PuzzleSet.Picture]
    private var loading: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, scenes: [PuzzleSet.Picture] = PuzzleSet.shared.scenes) {
        self.defaults = defaults
        self.scenes = scenes
        let saved: Saved? = PuzzleStore.read(Self.preference, from: defaults)
        var source = SystemRandomNumberGenerator()
        board = saved.flatMap { $0.board.isSound ? $0.board : nil } ?? SlidingBoard(shuffled: 3, using: &source)
        picture = saved?.picture ?? scenes.first?.name ?? ""
        paint()
    }

    private var photos: [FileLink] { PuzzleStore.read("ShelfPhotos", from: defaults) ?? [] }

    func slide(_ place: Int) { change { $0.slide(place) } }

    func press(_ key: PuzzleKey) {
        if case .move(let dx, let dy) = key { change { $0.push(dx, dy) } }
    }

    func shuffle(size: Int? = nil) {
        var source = SystemRandomNumberGenerator()
        board = SlidingBoard(shuffled: size ?? board.size, using: &source)
        save()
    }

    /// Goes through the drawings, then the photos in Photo Frame.
    func nextPicture() {
        let choices = scenes.map(\.name) + photos.map(\.id.uuidString)
        guard !choices.isEmpty else { return }
        picture = choices[((choices.firstIndex(of: picture) ?? -1) + 1) % choices.count]
        save()
        paint()
    }

    private func change(_ edit: (inout SlidingBoard) -> Bool) {
        guard edit(&board) else { return }
        save()
        if board.solved { GameSound.play(.puzzleSolved) }
    }

    private func save() { PuzzleStore.write(Saved(board: board, picture: picture), Self.preference, to: defaults) }

    /// Shows the chosen picture, or the first drawing when its photo is gone.
    private func paint() {
        loading?.cancel()
        if let scene = scenes.first(where: { $0.name == picture }) {
            image = Self.draw(scene)
            return
        }
        let photo = photos.first { $0.id.uuidString == picture }
        loading = Task { [weak self] in
            let loaded: CGImage? = await Task.detached { photo.flatMap { Self.square($0.url) } }.value
            guard !Task.isCancelled, let self else { return }
            // The photo's disk may only be away, so the choice stays saved.
            image = loaded ?? scenes.first.flatMap(Self.draw)
        }
    }

    static func draw(_ scene: PuzzleSet.Picture) -> CGImage? {
        let side = 960
        guard let context = Bitmap.context(side, side) else { return nil }
        context.scaleBy(x: CGFloat(side) / 240, y: CGFloat(side) / 240)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for shape in scene.shapes.compactMap(PuzzleShape.init) {
            context.addPath(shape.path.cgPath)
            if shape.line > 0 {
                context.setStrokeColor(Bitmap.color(shape.color))
                context.setLineWidth(shape.line)
                context.strokePath()
            } else {
                context.setFillColor(Bitmap.color(shape.color))
                context.fillPath()
            }
        }
        return context.makeImage()
    }

    /// The middle of a photo, cut square.
    nonisolated static func square(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let photo = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 1_600] as CFDictionary) else { return nil }
        let side = min(photo.width, photo.height)
        return photo.cropping(to: CGRect(x: (photo.width - side) / 2, y: (photo.height - side) / 2, width: side, height: side))
    }
}

struct SlidingTilesCard: View {
    let keepOpen: () -> Void
    @ObservedObject private var session = SlidingSession.shared
    @StateObject private var keys = PuzzleKeys()
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.cardExtraHeight) private var extra
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }
    private var board: SlidingBoard { session.board }

    var body: some View {
        HStack(alignment: .top, spacing: scale(scale.big ? 12 : 8)) {
            tray
            controls
        }
        .foregroundStyle(CardArtwork.color(0xe9fbf7))
        .buttonStyle(.card)
        .padding(.horizontal, scale(9)).padding(.bottom, scale(8))
    }

    private var tray: some View {
        let side: CGFloat = scale(scale.big ? 248 : 102)
        let inset: CGFloat = scale(scale.big ? 3 : 1.5)
        let cell: CGFloat = (side - 2 * inset) / CGFloat(board.size)
        let shape = RoundedRectangle(cornerRadius: scale(scale.big ? 8 : 5))
        return ZStack(alignment: .topLeading) {
            shape.fill(CardArtwork.color(0x0a2f33))
            ForEach(0..<board.gap, id: \.self) { piece($0, cell: cell).offset(x: inset, y: inset) }
                .opacity(board.solved ? 0 : 1)
            // One whole picture, so no seams show once it is finished.
            if board.solved { whole(side: side).transition(.opacity) }
        }
        .frame(width: side, height: side)
        .clipShape(shape)
        .animation(motion && !reducedMotion ? .easeOut(duration: 0.14) : nil, value: board.tiles)
        .background { PuzzleKeyCatcher(keys: keys) { session.press($0) } }
    }

    private func piece(_ tile: Int, cell: CGFloat) -> some View {
        let size: Int = board.size
        let place: Int = board.tiles.firstIndex(of: tile) ?? 0
        let gap: CGFloat = scale(scale.big ? 1 : 0.5)
        let shape = RoundedRectangle(cornerRadius: scale(scale.big ? 5 : 3))
        return Button {
            session.slide(place)
            keepOpen()
            keys.take()
        } label: {
            whole(side: cell * CGFloat(size))
                .offset(x: -CGFloat(tile % size) * cell, y: -CGFloat(tile / size) * cell)
                .frame(width: cell, height: cell, alignment: .topLeading)
                .clipShape(shape.inset(by: gap))
                .shadow(color: .black.opacity(0.45), radius: scale(0.8), y: scale(0.8))
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Piece \(tile + 1), row \(place / size + 1), column \(place % size + 1)")
        .offset(x: CGFloat(place % size) * cell, y: CGFloat(place / size) * cell)
    }

    @ViewBuilder private func whole(side: CGFloat) -> some View {
        if let image = session.image {
            Image(decorative: image, scale: 1).resizable().interpolation(.high).frame(width: side, height: side)
        } else {
            CardArtwork.color(0x2b7f83).frame(width: side, height: side)
        }
    }

    private var controls: some View {
        let gap: CGFloat = scale.big ? 6 : 4
        let height: CGFloat = scale.big ? 32 : 22
        let goal: CGFloat = scale(scale.big ? 110 : 46)
        return VStack(spacing: scale(gap)) {
            HStack(alignment: .top, spacing: scale(scale.big ? 10 : 7)) {
                whole(side: goal).clipShape(RoundedRectangle(cornerRadius: scale(scale.big ? 8 : 5)))
                    .accessibilityElement().accessibilityLabel("The finished picture")
                VStack(alignment: .leading, spacing: 0) {
                    Text(board.solved ? "Done!" : "Moves").font(scale.font(scale.big ? 15 : 11, .medium))
                    Text("\(board.moves)").font(scale.font(scale.big ? 30 : 18, .bold)).monospacedDigit().minimumScaleFactor(0.6)
                }
                .lineLimit(1).accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            HStack(spacing: scale(gap)) {
                PuzzleButton(title: board.size == 3 ? "4 × 4" : "3 × 3", ink: 0xffffff, paper: 0x2b7f83, scale: scale, height: height, width: scale.big ? 72 : 38) {
                    session.shuffle(size: board.size == 3 ? 4 : 3)
                }
                .help("Start again with \(board.size == 3 ? "15" : "8") pieces")
                PuzzleButton(title: "Picture", ink: 0xffffff, paper: 0x2b7f83, scale: scale, height: height) { session.nextPicture() }
                    .help("Show the next drawing, or a photo from Photo Frame")
            }
            PuzzleButton(title: "Shuffle", ink: 0x12393c, paper: 0xffe08a, scale: scale, height: height) { session.shuffle() }
        }
        .frame(maxWidth: .infinity)
    }
}
