import SwiftUI
import Foundation

struct IslandHeadline: Identifiable, Equatable, Sendable {
    var id: URL { link }
    let title: String
    let link: URL
    let published: Date?
    let thumbnail: URL?
}

private final class IslandNewsRSS: NSObject, XMLParserDelegate {
    private let parser: XMLParser
    private let apOnly: Bool
    private var depth = 0
    private var itemDepth: Int?
    private var field: String?
    private var fields: [String: String] = [:]
    private var headlines: [IslandHeadline] = []

    private static let thumbnailPattern = try! NSRegularExpression(
        pattern: #"<img\b[^>]*?\ssrc\s*=\s*['"]([^'"]+)['"]"#, options: .caseInsensitive
    )
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        formatter.timeZone = .gmt
        return formatter
    }()

    init(_ data: Data, apOnly: Bool) {
        self.apOnly = apOnly
        parser = XMLParser(data: data)
        super.init()
    }

    func read() throws -> [IslandHeadline] {
        parser.delegate = self
        parser.shouldResolveExternalEntities = false
        guard parser.parse(), !headlines.isEmpty else { throw URLError(.cannotParseResponse) }
        return headlines
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String]) {
        depth += 1
        if depth == 3 && elementName == "item" {
            itemDepth = depth
            fields.removeAll(keepingCapacity: true)
            return
        }
        guard let itemDepth else { return }
        if depth == itemDepth + 1 {
            field = ["title", "link", "pubDate", "description", "content:encoded"].contains(elementName)
                ? elementName : nil
        }
        if depth == itemDepth + 1, elementName == "source", let source = attributes["url"] {
            fields["sourceHost"] = IslandNewsFeed.httpsURL(source)?.host?.lowercased()
        }
        // Some feeds, including The Guardian, supply the image URL without a media type.
        let imageExtension = attributes["url"].flatMap { URL(string: $0)?.pathExtension.lowercased() }
        let isImage = attributes["medium"] == "image" || attributes["type"]?.hasPrefix("image/") == true
            || (attributes["medium"] == nil && attributes["type"] == nil
                && ["jpg", "jpeg", "png", "webp"].contains(imageExtension ?? ""))
        if fields["thumbnail"] == nil,
           elementName == "media:thumbnail" || (["media:content", "enclosure"].contains(elementName) && isImage),
           let rawURL = attributes["url"], let url = IslandNewsFeed.httpsURL(rawURL) {
            fields["thumbnail"] = url.absoluteString
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if let field { fields[field, default: ""] += string }
    }

    func parser(_ parser: XMLParser, foundCDATA data: Data) {
        if let field, let string = String(data: data, encoding: .utf8) { fields[field, default: ""] += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?) {
        defer { depth -= 1 }
        guard let itemDepth else { return }
        if depth == itemDepth + 1 { field = nil }
        if depth == itemDepth && elementName == "item" {
            self.itemDepth = nil
            appendHeadline()
        }
    }

    private func appendHeadline() {
        guard headlines.count < 30, var title = fields["title"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty, let rawLink = fields["link"], let link = IslandNewsFeed.httpsURL(rawLink),
              !headlines.contains(where: { $0.link == link }) else { return }
        if apOnly {
            guard ["apnews.com", "www.apnews.com"].contains(fields["sourceHost"] ?? "") else { return }
            for suffix in [" - AP News", " - Associated Press"] where title.hasSuffix(suffix) {
                title.removeLast(suffix.count)
                break
            }
        }
        let date = fields["pubDate"].flatMap { dateFormatter.date(from: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        let thumbnail = fields["thumbnail"].flatMap(IslandNewsFeed.httpsURL)
            ?? fields["description"].flatMap(thumbnailURL)
            ?? fields["content:encoded"].flatMap(thumbnailURL)
        headlines.append(IslandHeadline(title: title, link: link, published: date, thumbnail: thumbnail))
    }

    private func thumbnailURL(_ description: String) -> URL? {
        guard let match = Self.thumbnailPattern.firstMatch(in: description, range: NSRange(description.startIndex..., in: description)),
              let range = Range(match.range(at: 1), in: description) else { return nil }
        let rawURL = description[range].replacingOccurrences(of: "&amp;", with: "&")
        return IslandNewsFeed.httpsURL(rawURL)
    }

}

enum IslandNewsFeed: String, CaseIterable, Identifiable {
    case toronto = "CBC Toronto"
    case canada = "CBC Canada"
    case world = "CBC World"
    case ap = "AP News"
    case bbcWorld = "BBC World"
    case guardianWorld = "Guardian World"
    case bbcTech = "BBC Tech"
    case guardianTech = "Guardian Tech"
    case ars = "Ars Technica"
    case custom = "Custom RSS"

    var publisher: String {
        switch self {
        case .toronto, .canada, .world: "CBC News"
        case .bbcWorld, .bbcTech: "BBC News"
        case .guardianWorld, .guardianTech: "The Guardian"
        case .ap, .ars, .custom: rawValue
        }
    }

    var id: Self { self }

    func url(custom: String) -> URL? {
        switch self {
        case .toronto: URL(string: "https://www.cbc.ca/webfeed/rss/rss-canada-toronto")
        case .canada: URL(string: "https://www.cbc.ca/webfeed/rss/rss-canada")
        case .world: URL(string: "https://www.cbc.ca/webfeed/rss/rss-world")
        case .ap: URL(string: "https://news.google.com/rss/search?q=site%3Aapnews.com&hl=en-CA&gl=CA&ceid=CA:en")
        case .bbcWorld: URL(string: "https://feeds.bbci.co.uk/news/world/rss.xml")
        case .guardianWorld: URL(string: "https://www.theguardian.com/world/rss")
        case .bbcTech: URL(string: "https://feeds.bbci.co.uk/news/technology/rss.xml")
        case .guardianTech: URL(string: "https://www.theguardian.com/technology/rss")
        case .ars: URL(string: "https://feeds.arstechnica.com/arstechnica/index")
        case .custom: Self.httpsURL(custom)
        }
    }

    static func httpsURL(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil else { return nil }
        return url
    }
}

@MainActor
final class IslandNews: ObservableObject {
    private static let feedKey = "IslandNewsFeed"
    private static let customKey = "IslandNewsCustomURL"
    private let defaults: UserDefaults

    @Published private(set) var feed: IslandNewsFeed
    @Published private(set) var headlines: [IslandHeadline] = []
    @Published private(set) var unavailable = false
    @Published private(set) var page = 0
    private(set) var customURL: String
    private var pendingFetch: Task<Void, Never>?
    private var nextRefresh = Date.distantPast

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        customURL = defaults.string(forKey: Self.customKey) ?? ""
        let saved = defaults.string(forKey: Self.feedKey).flatMap(IslandNewsFeed.init(rawValue:)) ?? .toronto
        feed = saved.url(custom: customURL) == nil ? .toronto : saved
    }

    var pageCount: Int { headlines.count }
    var visibleHeadline: IslandHeadline? { headlines.indices.contains(page) ? headlines[page] : nil }
    var feedLabel: String { feed == .custom ? feed.url(custom: customURL)?.host ?? feed.rawValue : feed.rawValue }
    var publisher: String { feed == .custom ? feedLabel : feed.publisher }

    func movePage(_ offset: Int) {
        page = min(max(0, page + offset), max(0, pageCount - 1))
    }

    func select(_ choice: IslandNewsFeed, customURL: String? = nil) {
        let candidate = customURL ?? self.customURL
        guard let url = choice.url(custom: candidate),
              choice != feed || (choice == .custom && url.absoluteString != self.customURL) else { return }
        pendingFetch?.cancel()
        pendingFetch = nil
        if choice == .custom {
            self.customURL = url.absoluteString
            defaults.set(self.customURL, forKey: Self.customKey)
        }
        feed = choice
        defaults.set(choice.rawValue, forKey: Self.feedKey)
        headlines = []
        page = 0
        unavailable = false
        nextRefresh = .distantPast
        refresh()
    }

    func refresh() {
        guard pendingFetch == nil, Date() >= nextRefresh, let url = feed.url(custom: customURL) else { return }
        let choice = feed
        pendingFetch = Task { [weak self] in
            let latest = try? await Self.fetch(url, feed: choice)
            guard let self, !Task.isCancelled else { return }
            pendingFetch = nil
            unavailable = latest == nil
            if let latest {
                headlines = latest
                movePage(0)
            }
            nextRefresh = Date().addingTimeInterval(unavailable ? 120 : 600)
        }
    }

    nonisolated static func decode(_ data: Data, feed: IslandNewsFeed = .custom) throws -> [IslandHeadline] {
        try IslandNewsRSS(data, apOnly: feed == .ap).read()
    }

    private nonisolated static func fetch(_ url: URL, feed: IslandNewsFeed) async throws -> [IslandHeadline] {
        let request = URLRequest(url: url, timeoutInterval: 12)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 2_000_000 else {
            throw URLError(.badServerResponse)
        }
        return try decode(data, feed: feed)
    }
}

struct IslandNewsCard: View {
    static let paper = Color(.sRGB, red: 246/255, green: 246/255, blue: 243/255)
    @Environment(\.cardsResting) private var resting
    @Environment(\.macAccent) private var macAccent
    @Environment(\.themeCraft) private var craft
    @AppStorage("StudioGlass") private var glass = 1.0
    private var ink: Color { macAccent == nil ? Self.ink(at: glass) : craft?.ink ?? .primary }
    private func fade(_ amount: Double) -> Double { macAccent == nil ? CardArtwork.fade(amount, at: glass) : amount }
    /// Red is hard to read once a dark background shows through. The feed button still marks stale headlines.
    private var bylineInk: Color { news.unavailable && fade(0) == 0 ? Self.rule : ink.opacity(fade(0.73)) }
    static func ink(at opacity: Double) -> Color {
        guard CardLayout.override(.news) == nil else { return .white }
        return CardArtwork.showsDark(.news, at: opacity) ? CardArtwork.lightInk : Color(.sRGB, red: 32/255, green: 31/255, blue: 29/255)
    }
    private static let rule = Color(.sRGB, red: 178/255, green: 29/255, blue: 37/255)

    @ObservedObject var news: IslandNews
    let now: Date
    let activateEditor: () -> Void
    let interactionChanged: (Bool) -> Void
    @State private var pickerOpen = false
    @State private var editingCustom = false
    @AppStorage("RotateNews") private var rotate = false
    @State private var reading = false
    @State private var draft = ""
    @FocusState private var urlFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Self.rule.frame(height: 2.5)
            Group {
                if let headline = news.visibleHeadline {
                    story(headline)
                } else {
                    Text(news.unavailable ? "Headlines unavailable" : "Loading headlines…")
                        .font(.system(size: 11))
                        .fadedText(fade(0.75), ink)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            ink.opacity(0.35).frame(height: 0.5)
            feedControls.frame(height: 30)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 5)
        .foregroundStyle(ink)
        .onChange(of: pickerOpen) { _, open in interactionChanged(open) }
        .onDisappear { if pickerOpen { interactionChanged(false) } }
    }

    private var feedControls: some View {
        HStack(spacing: 5) {
            Button {
                editingCustom = false
                draft = news.customURL
                pickerOpen.toggle()
            } label: {
                HStack(spacing: 4) {
                    if news.unavailable && !news.headlines.isEmpty {
                        Image(systemName: "exclamationmark.circle").accessibilityLabel("Refresh unavailable")
                    }
                    Text(news.feedLabel).lineLimit(1).minimumScaleFactor(0.85)
                    Image(systemName: "chevron.down").font(.system(size: 7, weight: .semibold))
                }
                .padding(.horizontal, 6)
                .frame(height: 20)
                .background(ink.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.card)
            .help("Choose a news feed")
            .accessibilityLabel("Choose news feed, \(news.feedLabel)")
            .popover(isPresented: $pickerOpen, arrowEdge: .top) { feedPicker }
            Spacer(minLength: 0)
            if news.pageCount > 1 {
                pageButton("chevron.left", "Previous headline", offset: -1, disabled: news.page == 0)
                Text("\(news.page + 1)/\(news.pageCount)")
                    .monospacedDigit().fixedSize()
                    .accessibilityLabel("Page \(news.page + 1) of \(news.pageCount)")
                pageButton("chevron.right", "Next headline", offset: 1, disabled: news.page + 1 >= news.pageCount)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(ink)
    }

    private func pageButton(_ icon: String, _ label: String, offset: Int, disabled: Bool) -> some View {
        Button { news.movePage(offset) } label: {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 18, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.card)
        .disabled(disabled)
        .opacity(disabled ? 0.32 : 1)
        .help(label)
        .accessibilityLabel(label)
    }

    private var feedPicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            if editingCustom {
                Text("Custom RSS feed").font(.callout.weight(.semibold))
                TextField("https://example.com/feed.xml", text: $draft)
                    .focused($urlFocused)
                    .onAppear { urlFocused = true }
                    .onSubmit { saveCustom() }
                    .accessibilityLabel("HTTPS RSS feed URL")
                HStack {
                    Button("Back") { editingCustom = false }
                    Spacer()
                    Button("Use Feed", action: saveCustom)
                        .disabled(IslandNewsFeed.httpsURL(draft) == nil)
                }
                .padding(.top, 3)
            } else {
                ForEach(IslandNewsFeed.allCases) { feed in
                    if feed == .ap || feed == .bbcTech || feed == .custom { Divider() }
                    Button {
                        if feed == .custom {
                            activateEditor()
                            editingCustom = true
                        } else {
                            news.select(feed)
                            pickerOpen = false
                        }
                    } label: {
                        HStack {
                            Text(feed == .ap ? "AP News via Google News" : feed.rawValue)
                            Spacer()
                            if feed == news.feed { Image(systemName: "checkmark") }
                            else if feed == .custom { Image(systemName: "chevron.right") }
                        }
                        .frame(minHeight: 22)
                        .padding(.horizontal, 5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.card)
                }
            }
        }
        .padding(9)
        .frame(width: editingCustom ? 240 : 214)
        .background(Color(red: 0.11, green: 0.12, blue: 0.15))
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }

    private func saveCustom() {
        guard IslandNewsFeed.httpsURL(draft) != nil else { return }
        news.select(.custom, customURL: draft)
        pickerOpen = false
    }

    private func story(_ item: IslandHeadline) -> some View {
        Link(destination: item.link) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .foregroundStyle(ink)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(byline(item.published))
                        .font(.system(size: 11))
                        .foregroundStyle(bylineInk)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let url = item.thumbnail { thumbnail(url) }
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
            .multilineTextAlignment(.leading)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.card)
        .help(item.title)
        .onHover { reading = $0 }
        .task(id: rotate && !resting && !reading && !pickerOpen && !editingCustom) {
            guard rotate, !resting, !reading, !pickerOpen, !editingCustom else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
                if news.pageCount > 1 { news.movePage(news.page + 1 == news.pageCount ? -news.page : 1) }
            }
        }
    }

    private func thumbnail(_ url: URL?) -> some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill().grayscale(1)
            } else {
                Image(systemName: "newspaper")
                    .font(.system(size: 13, weight: .medium))
                    .fadedText(0.65, ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(ink.opacity(0.08))
            }
        }
        .frame(width: 72, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .accessibilityHidden(true)
    }

    private func byline(_ published: Date?) -> String {
        guard let published else { return news.publisher }
        let minutes = max(0, Int(now.timeIntervalSince(published) / 60))
        let age: String
        switch minutes {
        case 0: age = "Just now"
        case 1..<60: age = "\(minutes)m ago"
        case 60..<1440: age = "\(minutes / 60)h ago"
        default: age = "\(minutes / 1440)d ago"
        }
        return "\(news.publisher) · \(age)"
    }
}
