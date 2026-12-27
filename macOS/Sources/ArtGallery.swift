import SwiftUI

/// Paintings by artists whose work is in the public domain. `macOS/ArtPictures.py` writes the pictures and `art.json`.
struct ArtCatalog: Decodable {
    struct Work: Decodable, Equatable {
        /// The picture's name in `Resources/Art`, without `.jpg`.
        let file: String
        let title: String
        let year: String
        /// Where the drift down a tall painting starts and ends, when the usual one would miss a face.
        let down: [Double]?

        init(file: String, title: String, year: String, down: [Double]? = nil) {
            self.file = file
            self.title = title
            self.year = year
            self.down = down
        }

        /// How far down the painting is at each point of its drift, from 0 at the top to 1.
        func down(at progress: Double) -> Double {
            let ends: [Double] = down?.count == 2 ? down ?? [] : [0.22, 0.58]
            return ends[0] + (ends[1] - ends[0]) * progress
        }

        /// The year is left out when the line would be too long for the card.
        var line: String { title.count + year.count > 21 ? title : title + ", " + year }
    }

    struct Artist: Decodable {
        let id: String
        let name: String
        /// For the tiles, where a full name doesn't fit.
        let short: String
        let works: [Work]
    }

    let artists: [Artist]

    static let shared: ArtCatalog? = {
        guard let url = Bundle.main.url(forResource: "art", withExtension: "json", subdirectory: "Art"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(ArtCatalog.self, from: data),
              catalog.artists.allSatisfy({ !$0.works.isEmpty }), !catalog.artists.isEmpty else { return nil }
        return catalog
    }()
}

/// Reads pictures as they are needed and keeps only a few.
@MainActor
enum ArtPictures {
    private static let kept: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.countLimit = 6
        return cache
    }()
    private static var tiles: [String: CGImage] = [:]

    static func picture(_ file: String) -> CGImage? {
        if let image = kept.object(forKey: file as NSString) { return image }
        guard let image = read(file, pixels: 2_000) else { return nil }
        kept.setObject(image, forKey: file as NSString)
        return image
    }

    /// Small enough to keep them all.
    static func tile(_ file: String) -> CGImage? {
        if let image = tiles[file] { return image }
        let image = read(file, pixels: 360)
        tiles[file] = image
        return image
    }

    private static func read(_ file: String, pixels: Int) -> CGImage? {
        guard let url = Bundle.main.url(forResource: file, withExtension: "jpg", subdirectory: "Art"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        // Decoded now, not while it is first drawn.
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: pixels]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// One tour for the whole app, so every copy of the card shows the same painting.
@MainActor
final class GallerySession: ObservableObject {
    static let shared = GallerySession()
    static let interval: TimeInterval = 7
    private static let artistKey = "ArtGalleryArtist", workKey = "ArtGalleryWork", pausedKey = "ArtGalleryPaused"

    let artists: [ArtCatalog.Artist]
    @Published private(set) var artist = 0
    @Published private(set) var index = 0
    @Published private(set) var paused: Bool
    /// What the painting now showing replaced, when that one had appeared, and when it was replaced.
    private(set) var before: ArtCatalog.Work?
    private(set) var appeared = Date.distantPast
    private(set) var changed = Date.distantPast
    private var deadline: Date
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, catalog: ArtCatalog? = ArtCatalog.shared, now: Date = Date()) {
        self.defaults = defaults
        artists = catalog?.artists ?? []
        paused = defaults.bool(forKey: Self.pausedKey)
        deadline = now.addingTimeInterval(Self.interval)
        let saved: String = defaults.string(forKey: Self.artistKey) ?? "vangogh"
        artist = artists.firstIndex { $0.id == saved } ?? 0
        let file: String? = defaults.string(forKey: Self.workKey)
        index = works.firstIndex { $0.file == file } ?? 0
    }

    var works: [ArtCatalog.Work] { artists.indices.contains(artist) ? artists[artist].works : [] }
    var work: ArtCatalog.Work? { works.indices.contains(index) ? works[index] : nil }

    func step(_ by: Int, now: Date = Date()) {
        guard !works.isEmpty else { return }
        show(artist, (index + by + works.count) % works.count, now: now)
    }

    func choose(_ next: Int, now: Date = Date()) {
        guard artists.indices.contains(next) else { return }
        if next != artist { show(next, 0, now: now) } else { linger(now: now) }
    }

    func toggle(now: Date = Date()) {
        paused.toggle()
        defaults.set(paused, forKey: Self.pausedKey)
        linger(now: now)
    }

    /// Gives the painting its full time, such as when a card appears.
    func linger(now: Date = Date()) { deadline = now.addingTimeInterval(Self.interval) }

    /// Every visible card calls this. Only the first one after the time is up moves on.
    func tick(now: Date = Date()) {
        if !paused, now >= deadline { step(1, now: now) }
    }

    private func show(_ nextArtist: Int, _ nextIndex: Int, now: Date) {
        before = work
        appeared = changed
        changed = now
        artist = nextArtist
        index = nextIndex
        defaults.set(artists[artist].id, forKey: Self.artistKey)
        defaults.set(work?.file, forKey: Self.workKey)
        linger(now: now)
    }
}

struct ArtGalleryCard: View {
    @ObservedObject private var session = GallerySession.shared
    @State private var choosing = false
    /// Off once the painting has finished drifting.
    @State private var drifting = true
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private static let fade: Double = 0.9
    private static let drift: Double = 8

    private var still: Bool { reducedMotion || !motion }

    var body: some View {
        Group {
            if session.work == nil {
                Text("The paintings are missing. Reinstall the app to bring them back.").font(.system(size: 12))
                    .multilineTextAlignment(.center).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if choosing {
                chooser.padding(.horizontal, 9).padding(.bottom, 8)
            } else {
                gallery.behindHeader()
            }
        }
        .foregroundStyle(.white)
        .onAppear { session.linger() }
        .task(id: choosing) {
            // The tour waits while an artist is being chosen.
            while !choosing, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                if !Task.isCancelled { session.tick() }
            }
        }
    }

    // MARK: The painting

    private var gallery: some View {
        paintings
            .overlay { shade }
            .overlay(alignment: .bottom) { bar.padding(.horizontal, 9).padding(.bottom, 8) }
            .task(id: session.changed) {
                drifting = true
                try? await Task.sleep(for: .seconds(Self.drift + 0.2))
                if !Task.isCancelled { drifting = false }
            }
    }

    private var paintings: some View {
        GeometryReader { proxy in
            CalmTimeline(running: drifting) { date in
                // Without motion the painting rests where its drift would end, which is where a face shows best.
                let elapsed: Double = still ? Self.drift : max(0, date.timeIntervalSince(session.changed))
                let progress: Double = still ? 1 : Self.progress(since: session.changed, at: date)
                ZStack {
                    if !still, elapsed < Self.fade, let before = session.before {
                        // The last one keeps drifting while it fades.
                        painting(before, progress: Self.progress(since: session.appeared, at: date), in: proxy.size)
                    }
                    if let work = session.work {
                        painting(work, progress: progress, in: proxy.size)
                            .opacity(still || session.before == nil ? 1 : min(1, elapsed / Self.fade))
                    }
                }
            }
        }
        .background(CardArtwork.color(0x15171a))
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    /// How much of its drift a painting has done, from 0 to 1.
    static func progress(since start: Date, at date: Date) -> Double { min(1, max(0, date.timeIntervalSince(start) / drift)) }

    private var label: String {
        guard let work = session.work else { return "" }
        return "\(work.title) by \(session.artists[session.artist].name), \(work.year)"
    }

    @ViewBuilder private func painting(_ work: ArtCatalog.Work, progress: Double, in frame: CGSize) -> some View {
        if let image = ArtPictures.picture(work.file) {
            let place: CGRect = Self.place(CGSize(width: image.width, height: image.height), in: frame, across: 0.35 + 0.3 * progress, down: work.down(at: progress))
            Image(decorative: image, scale: 1).resizable().interpolation(.high)
                .frame(width: place.width, height: place.height)
                .offset(x: place.minX, y: place.minY)
                .frame(width: frame.width, height: frame.height, alignment: .topLeading)
        }
    }

    /// Where a painting that covers the whole card sits. `across` and `down` say which part of the rest is out of view, from 0 to 1.
    static func place(_ image: CGSize, in frame: CGSize, across: Double, down: Double) -> CGRect {
        guard image.width > 0, image.height > 0 else { return CGRect(origin: .zero, size: frame) }
        let scale: CGFloat = max(frame.width / image.width, frame.height / image.height)
        let size = CGSize(width: image.width * scale, height: image.height * scale)
        return CGRect(x: (frame.width - size.width) * across, y: (frame.height - size.height) * down, width: size.width, height: size.height)
    }

    /// Keeps the header and names readable over any painting.
    private var shade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.62), .clear], startPoint: .top, endPoint: .bottom).frame(height: 46)
            Spacer(minLength: 0)
            LinearGradient(colors: [.clear, .black.opacity(0.78)], startPoint: .top, endPoint: .bottom).frame(height: 64)
        }
        .allowsHitTesting(false)
    }

    private var bar: some View {
        HStack(spacing: 4) {
            Button { choosing = true } label: { names }
                .buttonStyle(.card).help("Choose an artist")
                .accessibilityLabel("Choose an artist, now \(session.artists[session.artist].name)")
            button("chevron.left", "Previous painting") { session.step(-1) }
            button(session.paused ? "play.fill" : "pause.fill", session.paused ? "Play" : "Pause") { session.toggle() }
            button("chevron.right", "Next painting") { session.step(1) }
        }
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(session.artists[session.artist].name).font(.system(size: 12, weight: .bold))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
            }
            Text(session.work?.line ?? "").font(.system(size: 11)).opacity(0.92)
        }
        .lineLimit(1).minimumScaleFactor(0.92)
        .shadow(color: .black.opacity(0.6), radius: 1.5, y: 0.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func button(_ symbol: String, _ name: String, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold))
                .frame(width: 22, height: 22)
                .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }
        .buttonStyle(.card).help(name).accessibilityLabel(name)
    }

    // MARK: Choosing an artist

    private var chooser: some View {
        VStack(spacing: 3) {
            ForEach(Array(stride(from: 0, to: session.artists.count, by: 3)), id: \.self) { first in
                HStack(spacing: 3) {
                    ForEach(first..<first + 3, id: \.self) { index in
                        if session.artists.indices.contains(index) { tile(index) } else { Color.clear }
                    }
                }
            }
        }
    }

    private func tile(_ index: Int) -> some View {
        let artist: ArtCatalog.Artist = session.artists[index]
        let chosen: Bool = index == session.artist
        let shape = RoundedRectangle(cornerRadius: 6)
        return Button {
            session.choose(index)
            choosing = false
        } label: {
            GeometryReader { proxy in tilePicture(artist, in: proxy.size) }
                .overlay { LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: UnitPoint(x: 0.5, y: 0.1), endPoint: .bottom) }
                .overlay(alignment: .bottomLeading) {
                    Text(artist.short).font(.system(size: 11, weight: .bold)).lineLimit(1)
                        .shadow(color: .black, radius: 1.5, y: 0.5).padding(.leading, 5).padding(.bottom, 3)
                }
                .clipShape(shape)
                .overlay { if chosen { shape.strokeBorder(.white, lineWidth: 1.5) } }
                .contentShape(shape)
        }
        .buttonStyle(.card).help(artist.name).accessibilityLabel(artist.name)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    @ViewBuilder private func tilePicture(_ artist: ArtCatalog.Artist, in frame: CGSize) -> some View {
        if let image = ArtPictures.tile(artist.works[0].file) {
            let place: CGRect = Self.place(CGSize(width: image.width, height: image.height), in: frame, across: 0.5,
                                           down: min(artist.works[0].down(at: 0), artist.works[0].down(at: 1)))
            Image(decorative: image, scale: 1).resizable()
                .frame(width: place.width, height: place.height)
                .offset(x: place.minX, y: place.minY)
                .frame(width: frame.width, height: frame.height, alignment: .topLeading)
        }
    }
}
