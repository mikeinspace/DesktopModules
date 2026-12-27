import ImageIO
import SwiftUI

/// The Bhagavad Gita's 18 chapters, retold in plain words as one question and one answer each.
/// The wording is original. The paintings are in the public domain, and `Resources/Gita/SOURCES.md` lists them.
struct GitaBook: Decodable {
    struct Chapter: Decodable {
        let title: String
        /// What Arjuna asks.
        let question: String
        /// Krishna's answer, short enough for a card at its usual size.
        let answer: String
        /// The longer answer, for double size.
        let telling: String
    }

    let chapters: [Chapter]

    static let shared: GitaBook? = {
        guard let url = Bundle.main.url(forResource: "gita", withExtension: "json", subdirectory: "Gita"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(GitaBook.self, from: data)
    }()

    /// The first chapter follows the last.
    static func turned(_ chapter: Int, by step: Int, of count: Int) -> Int {
        count > 0 ? ((chapter + step) % count + count) % count : 0
    }

    // MARK: Pictures

    private static let kept: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.countLimit = 24
        return cache
    }()

    /// A bundled picture, no larger than this many pixels on its longer side.
    static func picture(_ name: String, pixels: Int) -> CGImage? {
        let key = "\(name) \(pixels)" as NSString
        if let image = kept.object(forKey: key) { return image }
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "Gita"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: pixels,
                                        kCGImageSourceShouldCacheImmediately: true]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        kept.setObject(image, forKey: key)
        return image
    }

    /// Each chapter has a painting cropped to the card's shape and an upright one.
    static func wide(_ chapter: Int) -> String { "wide\(chapter + 1)" }
    static func tall(_ chapter: Int) -> String { "tall\(chapter + 1)" }
}

/// The open chapter, shared by the Island and every module. A card's buttons are in its header, apart from its contents.
@MainActor
final class GitaReader: ObservableObject {
    static let shared = GitaReader()
    static let preference = "BhagavadGitaChapter"

    @Published private(set) var chapter: Int
    /// Whether the card shows its list of chapters.
    @Published var listing = false
    let count: Int
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, count: Int = GitaBook.shared?.chapters.count ?? 0) {
        self.defaults = defaults
        self.count = count
        chapter = min(max(0, defaults.integer(forKey: Self.preference)), max(0, count - 1))
    }

    func open(_ index: Int) {
        guard (0..<count).contains(index) else { return }
        chapter = index
        listing = false
        defaults.set(index, forKey: Self.preference)
    }

    func turn(_ step: Int) { open(GitaBook.turned(chapter, by: step, of: count)) }
}

struct GitaCard: View {
    @ObservedObject private var reader = GitaReader.shared
    @Environment(\.cardExtraHeight) private var extra
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }

    var body: some View {
        if let book = GitaBook.shared, book.chapters.indices.contains(reader.chapter) {
            let chapter: GitaBook.Chapter = book.chapters[reader.chapter]
            Group {
                if reader.listing {
                    GitaChapters(book: book, reader: reader, scale: scale)
                } else if scale.big {
                    spread(chapter)
                } else {
                    talk(chapter)
                }
            }
            .foregroundStyle(.white)
            .buttonStyle(.card)
        } else {
            Text("The chapters are missing. Reinstall the app to bring them back.").font(.system(size: 12))
                .foregroundStyle(.white).multilineTextAlignment(.center).padding(12)
        }
    }

    // MARK: Usual size

    private func talk(_ chapter: GitaBook.Chapter) -> some View {
        VStack(spacing: 6) {
            GitaLine(speaker: .arjuna, words: chapter.question, portrait: 29, scale: scale)
            GitaLine(speaker: .krishna, words: chapter.answer, portrait: 29, scale: scale)
        }
        .padding(.horizontal, 12).padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { backdrop.behindHeader() }
    }

    /// The chapter's painting, dimmed so that the header and the words stay clear.
    private var backdrop: some View {
        let shade = CardArtwork.color(0x141d38)
        let stops: [Gradient.Stop] = [.init(color: shade.opacity(0.94), location: 0.12), .init(color: shade.opacity(0.38), location: 0.3),
                                      .init(color: shade.opacity(0.38), location: 0.71), .init(color: shade.opacity(0.7), location: 1)]
        return GitaPicture(name: GitaBook.wide(reader.chapter), pixels: 1100)
            .overlay { LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Double size

    private func spread(_ chapter: GitaBook.Chapter) -> some View {
        HStack(alignment: .center, spacing: scale(15)) {
            VStack(spacing: scale(9)) {
                GitaPicture(name: GitaBook.tall(reader.chapter), pixels: 670)
                    .clipShape(RoundedRectangle(cornerRadius: scale(8)))
                    .accessibilityElement()
                    .accessibilityLabel("Old Indian painting for chapter \(reader.chapter + 1)")
                    .accessibilityAddTraits(.isImage)
                HStack(spacing: 0) {
                    GitaButton(kind: .previous, side: 28, scale: scale)
                    Spacer(minLength: 0)
                    GitaButton(kind: .chapters, side: 28, scale: scale)
                    Spacer(minLength: 0)
                    GitaButton(kind: .next, side: 28, scale: scale)
                }
            }
            .frame(width: scale(158))
            VStack(spacing: scale(11)) {
                GitaLine(speaker: .arjuna, words: chapter.question, portrait: 39, scale: scale)
                GitaLine(speaker: .krishna, words: chapter.telling, portrait: 39, scale: scale)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, scale(16)).padding(.top, scale(2)).padding(.bottom, scale(14))
    }
}

/// One turn in the conversation: a portrait and what that person says.
private struct GitaLine: View {
    enum Speaker: String { case arjuna = "Arjuna", krishna = "Krishna" }
    let speaker: Speaker
    let words: String
    let portrait: CGFloat
    let scale: PuzzleScale

    var body: some View {
        let asks: Bool = speaker == .arjuna
        let ink: Color = CardArtwork.color(asks ? 0x2b1a10 : 0x17203c)
        let paper: Color = asks ? CardArtwork.color(0xf6d98a) : .white
        // Only over the painting, and only on the shapes. On the whole row it would blur the words.
        let shade: Color = .black.opacity(scale.big ? 0 : 0.35)
        HStack(alignment: scale.big ? .top : .center, spacing: scale(scale.big ? 9 : 7)) {
            GitaPicture(name: speaker.rawValue, pixels: 240)
                .frame(width: scale(portrait), height: scale(portrait))
                .clipShape(Circle())
                .background { Circle().fill(CardArtwork.color(0xe8b23a)).padding(scale(-1.5)).shadow(color: shade, radius: 2.5, y: 1.5) }
            Text(words)
                .font(scale.font(scale.big ? 13 : 11, .semibold))
                .lineSpacing(scale(scale.big ? 1.5 : 0))
                .foregroundStyle(ink)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, scale(scale.big ? 11 : 7)).padding(.vertical, scale(scale.big ? 8 : 4))
                .background { RoundedRectangle(cornerRadius: scale(scale.big ? 11 : 8)).fill(paper).shadow(color: shade, radius: 2.5, y: 1.5) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(speaker.rawValue): \(words)")
    }
}

/// Fills the space it is given.
private struct GitaPicture: View {
    let name: String
    let pixels: Int

    var body: some View {
        Color.clear
            .overlay(alignment: .top) {
                if let image = GitaBook.picture(name, pixels: pixels) {
                    Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFill()
                }
            }
            .clipped()
    }
}

private struct GitaButton: View {
    enum Kind { case previous, chapters, next }
    let kind: Kind
    let side: CGFloat
    let scale: PuzzleScale
    @ObservedObject private var reader = GitaReader.shared

    var body: some View {
        Button(action: act) {
            label
                .foregroundStyle(.white)
                .frame(width: scale(kind == .chapters ? side * 1.45 : side), height: scale(side))
                .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: scale(6)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.card).help(name).accessibilityLabel(name)
        .accessibilityValue(kind == .chapters ? "Chapter \(reader.chapter + 1) of \(reader.count)" : "")
    }

    private var name: String {
        switch kind {
        case .previous: "Previous chapter"
        case .chapters: reader.listing ? "Close the list" : "Choose a chapter"
        case .next: "Next chapter"
        }
    }

    @ViewBuilder private var label: some View {
        switch kind {
        case .previous: Image(systemName: "chevron.left").font(scale.font(11, .bold))
        case .next: Image(systemName: "chevron.right").font(scale.font(11, .bold))
        case .chapters:
            HStack(spacing: scale(3)) {
                Text("\(reader.chapter + 1)").font(scale.font(scale.big ? 14 : 11.5, .bold)).monospacedDigit()
                Image(systemName: reader.listing ? "chevron.up" : "chevron.down").font(scale.font(7, .bold))
            }
        }
    }

    private func act() {
        switch kind {
        case .previous: reader.turn(-1)
        case .chapters: reader.listing.toggle()
        case .next: reader.turn(1)
        }
    }
}

/// The buttons in the header of a card at its usual size. Double size has room for them under the painting.
struct GitaTurns: View {
    var body: some View {
        HStack(spacing: 3) {
            GitaButton(kind: .chapters, side: 22, scale: PuzzleScale(extra: 0))
            GitaButton(kind: .next, side: 22, scale: PuzzleScale(extra: 0))
        }
    }
}

private struct GitaChapters: View {
    let book: GitaBook
    @ObservedObject var reader: GitaReader
    let scale: PuzzleScale

    var body: some View {
        let gap: CGFloat = scale(scale.big ? 5 : 3)
        VStack(spacing: gap) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<6, id: \.self) { column in
                        tile(row * 6 + column)
                    }
                }
            }
        }
        .padding(.horizontal, scale(scale.big ? 16 : 12)).padding(.top, scale(2)).padding(.bottom, scale(scale.big ? 14 : 8))
    }

    @ViewBuilder private func tile(_ index: Int) -> some View {
        if book.chapters.indices.contains(index) {
            let shape = RoundedRectangle(cornerRadius: scale(6))
            let open: Bool = index == reader.chapter
            let name: String = "\(index + 1). \(book.chapters[index].title)"
            Button { reader.open(index) } label: {
                GitaPicture(name: GitaBook.tall(index), pixels: 200)
                    .overlay(alignment: .bottomLeading) {
                        Text("\(index + 1)").font(scale.font(scale.big ? 14 : 11, .bold)).monospacedDigit()
                            .frame(minWidth: scale(scale.big ? 22 : 16)).padding(.horizontal, scale(1)).frame(height: scale(scale.big ? 20 : 14))
                            .background(.black.opacity(0.78), in: UnevenRoundedRectangle(topTrailingRadius: scale(5)))
                    }
                    .clipShape(shape)
                    .overlay { if open { shape.strokeBorder(CardArtwork.color(0xffd257), lineWidth: scale(2)) } }
                    .contentShape(Rectangle())
            }
            .help(name).accessibilityLabel(name).accessibilityAddTraits(open ? .isSelected : [])
        }
    }
}
