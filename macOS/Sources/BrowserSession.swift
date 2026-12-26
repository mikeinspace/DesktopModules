import AppKit
import Combine
import WebKit

/// Whether the browser's header has shrunk to a strip in a full-screen module, which follows the page's scrolling.
@MainActor
final class BrowserTopBar: ObservableObject {
    static let shared = BrowserTopBar()
    /// How far to scroll one way before the header follows.
    static let distance = 24.0
    /// Resizing a page can scroll it, which isn't the owner's doing.
    static let settling: TimeInterval = 0.5

    /// Where a page is scrolled to, and how far it can go.
    struct Place {
        let top: Double
        let height: Double
        let room: Double
        /// A different part of the page scrolls now.
        var isNew = false
    }

    @Published private(set) var isTucked = false
    /// The furthest the page went in the direction that changes nothing.
    private var turn: Double?
    private var changed = Date.distantPast

    func show() {
        turn = nil
        if isTucked { isTucked = false }
    }

    func scrolled(to place: Place, at now: Date = .now) {
        // A page can be pulled past its ends, and springs back.
        let top = min(max(0, place.top), max(0, place.room))
        guard top > 4 else { return show() }
        guard !place.isNew, now.timeIntervalSince(changed) >= Self.settling, let turn else {
            self.turn = top
            return
        }
        let furthest = isTucked ? max(turn, top) : min(turn, top)
        self.turn = furthest
        guard abs(top - furthest) >= Self.distance else { return }
        // A short page would no longer scroll in the larger space, and could not bring the header back.
        guard isTucked || place.room > place.height / 2 else { return }
        self.turn = nil
        changed = now
        isTucked.toggle()
    }

    /// Runs apart from the page's own scripts, which can't see it.
    static let world = WKContentWorld.world(name: "TopBar")
    static let messageName = "scrolled"
    static let script = """
    (() => {
        let last = null, sent = 0, waiting = false;
        addEventListener("scroll", event => {
            const box = event.target === document ? document.scrollingElement : event.target;
            if (waiting || !box) return;
            waiting = true;
            requestAnimationFrame(() => {
                waiting = false;
                // Menus and other small lists scroll too.
                if (box.clientHeight * 2 < innerHeight) return;
                const top = box.scrollTop, isNew = box !== last;
                if (!isNew && top > 4 && Math.abs(top - sent) < 4) return;
                last = box;
                sent = top;
                webkit.messageHandlers.scrolled.postMessage([top, box.clientHeight, box.scrollHeight - box.clientHeight, isNew ? 1 : 0]);
            });
        }, { capture: true, passive: true });
    })();
    """
}

/// What was typed in the address field: an address to open, or words to search for.
enum BrowserAddress {
    static func url(for text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let url = URL(string: text), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            return url.host?.isEmpty == false ? url : nil
        }
        if looksLikeAddress(text), let url = URL(string: "https://" + text), url.host != nil { return url }
        var search = URLComponents(string: "https://duckduckgo.com/")!
        search.queryItems = [URLQueryItem(name: "q", value: text)]
        // URLComponents leaves a plus as it is, which a site reads as a space.
        search.percentEncodedQuery = search.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return search.url
    }

    private static func looksLikeAddress(_ text: String) -> Bool {
        guard !text.contains(where: \.isWhitespace), !text.contains("@") else { return false }
        let host = text.prefix { !"/?#:".contains($0) }
        if host.lowercased() == "localhost" { return true }
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count > 1, !parts.contains(where: \.isEmpty), let last = parts.last else { return false }
        // Four numbers are an address on a network. A lone number such as 3.14 is something to look up.
        if parts.allSatisfy({ UInt8($0) != nil }) { return parts.count == 4 }
        return last.count > 1 && !last.allSatisfy(\.isNumber)
    }

    /// Pages load over the web only, so a site can't read files or start other apps.
    static func allows(_ url: URL) -> Bool {
        ["https", "http", "about", "blob", "data"].contains(url.scheme?.lowercased() ?? "")
    }

    /// Links that belong to another app, opened only when clicked.
    static func belongsElsewhere(_ url: URL) -> Bool {
        ["mailto", "tel", "sms", "facetime"].contains(url.scheme?.lowercased() ?? "")
    }

    static func name(of url: URL?) -> String {
        guard let host = url?.host, !host.isEmpty else { return "" }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

struct BrowserFavorite: Codable, Equatable, Identifiable {
    var name: String
    var url: URL
    var id: URL { url }

    static let limit = 8
    static let starters: [BrowserFavorite] = [
        BrowserFavorite(name: "Wikipedia", url: URL(string: "https://www.wikipedia.org/")!),
        BrowserFavorite(name: "YouTube", url: URL(string: "https://www.youtube.com/")!),
        BrowserFavorite(name: "Maps", url: URL(string: "https://www.openstreetmap.org/")!),
        BrowserFavorite(name: "Archive", url: URL(string: "https://archive.org/")!)
    ]
}

final class BrowserWebView: WKWebView {
    var onPress: (() -> Void)?

    override func mouseDown(with event: NSEvent) {
        onPress?()
        super.mouseDown(with: event)
    }

    /// The web view that has the keyboard, which can be a view inside it.
    static func holding(_ responder: NSResponder?) -> BrowserWebView? {
        var view = responder as? NSView
        while let current = view {
            if let web = current as? BrowserWebView { return web }
            view = current.superview
        }
        return nil
    }

    static func under(_ event: NSEvent) -> Bool {
        guard let content = event.window?.contentView else { return false }
        let point = content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
        return holding(content.hitTest(point)) != nil
    }
}

@MainActor
final class BrowserTab: Identifiable {
    let id = UUID()
    fileprivate(set) var url: URL?
    fileprivate(set) var title: String
    fileprivate(set) var web: BrowserWebView?
    /// The page as it last finished loading, for the card at its usual size.
    fileprivate(set) var still: NSImage?
    fileprivate(set) var problem: String?
    /// What couldn't be reached. The web view itself goes back to the page before it.
    fileprivate(set) var failed: URL?
    /// A page that still works is under the problem.
    fileprivate(set) var coversPage = false
    /// Messages the page has shown since it loaded, and whether the owner has had enough of them.
    fileprivate var messages = 0
    fileprivate var isQuiet = false
    fileprivate var history: Any?
    fileprivate var watches: Set<AnyCancellable> = []
    fileprivate var unloading: Task<Void, Never>?

    init(url: URL? = nil, title: String = "") {
        self.url = url
        self.title = title
    }

    var isBlank: Bool { url == nil }
    /// The address to show and to try again.
    var address: URL? { failed ?? url }
    var name: String {
        if isBlank { return "New Tab" }
        if let failed { return BrowserAddress.name(of: failed) }
        return title.isEmpty ? BrowserAddress.name(of: url) : title
    }

    fileprivate func clearProblem() {
        problem = nil
        failed = nil
        coversPage = false
    }
}

/// The Web Browser card's tabs. The Island and every module share them, and one card at a time shows the live page.
@MainActor
final class BrowserSession: NSObject, ObservableObject {
    private(set) static var shared = BrowserSession()
    static let tabLimit = 5
    /// A page that has been out of view this long gives back its memory and loads again when it returns.
    static let unloadDelay: Duration = .seconds(600)
    /// Its own cookies and logins, apart from the Sahur card's player.
    private static let storeID = UUID(uuidString: "6E0C1F0B-3B0B-4C7E-9D35-6A5E0C2B8F41")!

    private let defaults: UserDefaults
    private let store: () -> WKWebsiteDataStore
    @Published private(set) var tabs: [BrowserTab] = []
    @Published private(set) var index = 0
    @Published private(set) var favorites: [BrowserFavorite]
    @Published private(set) var zoom: Double
    /// The card that shows the live page.
    @Published private(set) var holder: UUID?
    /// The address field is open, with the favorites below it.
    @Published var editing = false { didSet { if editing { BrowserTopBar.shared.show() } } }

    init(defaults: UserDefaults = .standard, store: (() -> WKWebsiteDataStore)? = nil) {
        self.defaults = defaults
        self.store = store ?? { WKWebsiteDataStore(forIdentifier: Self.storeID) }
        let saved = defaults.data(forKey: "BrowserFavorites").flatMap { try? JSONDecoder().decode([BrowserFavorite].self, from: $0) }
        favorites = saved.map { Array($0.filter { BrowserAddress.allows($0.url) }.prefix(BrowserFavorite.limit)) } ?? BrowserFavorite.starters
        zoom = Self.clamped(defaults.object(forKey: "BrowserZoom") as? Double ?? 1)
        super.init()
        for entry in (defaults.array(forKey: "BrowserTabs") as? [[String: String]] ?? []).prefix(Self.tabLimit) {
            let url = entry["url"].flatMap(URL.init(string:)).flatMap { BrowserAddress.allows($0) ? $0 : nil }
            tabs.append(BrowserTab(url: url, title: entry["title"] ?? ""))
        }
        if tabs.isEmpty { tabs = [BrowserTab()] }
        index = min(max(0, defaults.integer(forKey: "BrowserTabIndex")), tabs.count - 1)
    }

    var current: BrowserTab { tabs[index] }
    var canAddTab: Bool { tabs.count < Self.tabLimit }

    // MARK: Which card shows the page

    func claim(_ card: UUID) { if holder != card { holder = card } }

    func release(_ card: UUID) {
        guard holder == card else { return }
        editing = false
        BrowserTopBar.shared.show()
        holder = nil
        rest(current)
    }

    /// The live view for the tab in front, made when it is first needed.
    func liveView() -> BrowserWebView? {
        let tab = current
        guard let url = tab.url else { return nil }
        tab.unloading?.cancel()
        tab.unloading = nil
        if let web = tab.web { return web }
        let web = makeView(WKWebViewConfiguration(), store: store())
        adopt(web, in: tab)
        if let history = tab.history {
            web.interactionState = history
            tab.history = nil
        }
        if web.url == nil && !web.isLoading { web.load(URLRequest(url: url)) }
        return web
    }

    /// Stops a page that has left the screen, then unloads it if it stays away.
    private func rest(_ tab: BrowserTab) {
        guard let web = tab.web else { return }
        web.pauseAllMediaPlayback()
        tab.unloading?.cancel()
        tab.unloading = Task { [weak self, weak tab] in
            try? await Task.sleep(for: Self.unloadDelay)
            guard !Task.isCancelled, let self, let tab, holder == nil || tab !== current else { return }
            unload(tab, keepingHistory: true)
            objectWillChange.send()
        }
    }

    private func unload(_ tab: BrowserTab, keepingHistory: Bool) {
        tab.unloading?.cancel()
        tab.unloading = nil
        guard let web = tab.web else { return }
        tab.history = keepingHistory ? web.interactionState : nil
        tab.watches = []
        web.pauseAllMediaPlayback()
        web.stopLoading()
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.removeFromSuperview()
        tab.web = nil
    }

    private func makeView(_ configuration: WKWebViewConfiguration, store: WKWebsiteDataStore? = nil) -> BrowserWebView {
        // A window that a page opens already shares these with it.
        if let store {
            configuration.websiteDataStore = store
            let scripts = configuration.userContentController
            scripts.addUserScript(WKUserScript(source: BrowserTopBar.script, injectionTime: .atDocumentStart, forMainFrameOnly: true,
                                               in: BrowserTopBar.world))
            scripts.add(self, contentWorld: BrowserTopBar.world, name: BrowserTopBar.messageName)
        }
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        // Windows open only after a click, or one page could fill every tab.
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        // Only the page in view runs.
        configuration.preferences.inactiveSchedulingPolicy = .suspend
        let web = BrowserWebView(frame: CGRect(x: 0, y: 0, width: 458, height: 260), configuration: configuration)
        // Files dropped here belong to the Island or the module.
        web.unregisterDraggedTypes()
        web.allowsBackForwardNavigationGestures = true
        web.navigationDelegate = self
        web.uiDelegate = self
        web.pageZoom = zoom
        return web
    }

    private func adopt(_ web: BrowserWebView, in tab: BrowserTab) {
        tab.web = web
        tab.watches = []
        web.publisher(for: \.title).sink { [weak self, weak tab] title in
            guard let self, let tab, let title, !title.isEmpty, title != tab.title else { return }
            objectWillChange.send()
            tab.title = title
            save()
        }.store(in: &tab.watches)
        web.publisher(for: \.url).sink { [weak self, weak tab] url in
            guard let self, let tab, let url, BrowserAddress.allows(url), url != tab.url else { return }
            objectWillChange.send()
            if url.host != tab.url?.host { tab.title = "" }
            tab.url = url
            save()
        }.store(in: &tab.watches)
        Publishers.Merge3(web.publisher(for: \.canGoBack), web.publisher(for: \.canGoForward), web.publisher(for: \.isLoading))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &tab.watches)
    }

    private func tab(of web: WKWebView) -> BrowserTab? { tabs.first { $0.web === web } }

    // MARK: Browsing

    func open(_ url: URL) {
        guard BrowserAddress.allows(url) else { return }
        objectWillChange.send()
        editing = false
        BrowserTopBar.shared.show()
        let tab = current
        tab.clearProblem()
        tab.url = url
        tab.title = ""
        tab.still = nil
        tab.history = nil
        tab.web?.load(URLRequest(url: url))
        save()
    }

    func go(_ text: String) {
        editing = false
        if let url = BrowserAddress.url(for: text) { open(url) }
    }

    var canGoBack: Bool { current.coversPage || current.web?.canGoBack == true }

    func back() {
        let tab = current
        // The page before a failed one is still there, under the message.
        let covered = tab.coversPage
        clearProblem()
        guard covered else {
            tab.web?.goBack()
            return
        }
        if let title = tab.web?.title, !title.isEmpty { tab.title = title }
    }

    func forward() { clearProblem(); current.web?.goForward() }

    func reload() {
        let tab = current
        if tab.web?.isLoading == true {
            tab.web?.stopLoading()
        } else if tab.problem != nil || tab.web?.url == nil, let url = tab.address {
            clearProblem()
            tab.web?.load(URLRequest(url: url))
        } else {
            tab.web?.reload()
        }
    }

    private func clearProblem() {
        guard current.problem != nil else { return }
        objectWillChange.send()
        current.clearProblem()
    }

    // MARK: Tabs

    func select(_ next: Int) {
        guard tabs.indices.contains(next), next != index else { return }
        editing = false
        BrowserTopBar.shared.show()
        rest(current)
        index = next
        save()
    }

    func addTab(_ url: URL? = nil, inFront: Bool = true) {
        guard canAddTab else { return }
        let tab = BrowserTab(url: url)
        insert(tab, inFront: inFront)
    }

    private func insert(_ tab: BrowserTab, inFront: Bool) {
        editing = false
        tabs.append(tab)
        if inFront {
            BrowserTopBar.shared.show()
            rest(current)
            index = tabs.count - 1
        }
        save()
    }

    /// Closing the last tab leaves an empty one.
    func close(_ position: Int) {
        guard tabs.indices.contains(position) else { return }
        editing = false
        if position == index { BrowserTopBar.shared.show() }
        unload(tabs[position], keepingHistory: false)
        if tabs.count == 1 {
            tabs = [BrowserTab()]
        } else {
            // Keep the index valid at every step, because each change redraws the card.
            let next = position < index || index == tabs.count - 1 ? max(0, index - 1) : index
            var left = tabs
            left.remove(at: position)
            if next < index { index = next }
            tabs = left
        }
        save()
    }

    private func save() {
        defaults.set(tabs.map { ["url": $0.url?.absoluteString ?? "", "title": $0.title] }, forKey: "BrowserTabs")
        defaults.set(index, forKey: "BrowserTabIndex")
    }

    // MARK: Favorites, text size and data

    var isFavorite: Bool { favorites.contains { $0.url == current.address } }

    func toggleFavorite() {
        guard let url = current.address else { return }
        if isFavorite { removeFavorite(url) } else if favorites.count < BrowserFavorite.limit {
            favorites.append(BrowserFavorite(name: current.name, url: url))
            saveFavorites()
        }
    }

    func removeFavorite(_ url: URL) {
        favorites.removeAll { $0.url == url }
        saveFavorites()
    }

    func renameFavorite(_ url: URL, _ name: String) {
        guard !name.isEmpty, let place = favorites.firstIndex(where: { $0.url == url }) else { return }
        favorites[place].name = name
        saveFavorites()
    }

    private func saveFavorites() { defaults.set(try? JSONEncoder().encode(favorites), forKey: "BrowserFavorites") }

    static func clamped(_ zoom: Double) -> Double { min(2, max(0.5, (zoom * 10).rounded() / 10)) }

    func changeZoom(_ step: Double) {
        zoom = Self.clamped(zoom + step)
        defaults.set(zoom, forKey: "BrowserZoom")
        for tab in tabs { tab.web?.pageZoom = zoom }
    }

    static var otherBrowser: String {
        guard let app = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!) else { return "Browser" }
        return FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
    }

    func openElsewhere() { if let url = current.address { NSWorkspace.shared.open(url) } }

    func askToClear() {
        let alert = NSAlert()
        alert.messageText = "Clear browsing data?"
        alert.informativeText = "This closes the card’s tabs and signs you out of its sites. Your favorites stay."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { clear() }
    }

    func clear() {
        editing = false
        BrowserTopBar.shared.show()
        for tab in tabs { unload(tab, keepingHistory: false) }
        index = 0
        tabs = [BrowserTab()]
        save()
        store().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
    }

    /// What the card's menu adds, on the Island, in a module and from the keyboard.
    struct Action: Identifiable {
        let title: String
        let icon: String
        var enabled = true
        let run: () -> Void
        var id: String { title }
    }

    var actions: [Action] {
        let page = !current.isBlank
        return [
            Action(title: "Open in \(Self.otherBrowser)", icon: "arrow.up.right.square", enabled: page) { self.openElsewhere() },
            Action(title: isFavorite ? "Remove from Favorites" : "Add to Favorites", icon: isFavorite ? "star.slash" : "star",
                   enabled: page && (isFavorite || favorites.count < BrowserFavorite.limit)) { self.toggleFavorite() },
            Action(title: "Larger Page Text", icon: "textformat.size.larger", enabled: zoom < 2) { self.changeZoom(0.1) },
            Action(title: "Smaller Page Text", icon: "textformat.size.smaller", enabled: zoom > 0.5) { self.changeZoom(-0.1) },
            Action(title: "Clear Browsing Data…", icon: "trash") { self.askToClear() }
        ]
    }

    @objc func runAction(_ sender: NSMenuItem) {
        if let title = sender.representedObject as? String { actions.first { $0.title == title }?.run() }
    }

    /// Runs a check against a session that saves nothing of the owner's and keeps no website data.
    static func checking(_ defaults: UserDefaults, _ check: @MainActor (BrowserSession) -> Void) {
        let kept = shared
        shared = BrowserSession(defaults: defaults, store: { .nonPersistent() })
        check(shared)
        for tab in shared.tabs { shared.unload(tab, keepingHistory: false) }
        shared = kept
    }
}

extension BrowserSession: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.webView === current.web, current.problem == nil, let place = message.body as? [Double], place.count == 4 else { return }
        BrowserTopBar.shared.scrolled(to: .init(top: place[0], height: place[1], room: place[2], isNew: place[3] == 1))
    }
}

extension BrowserSession: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        let clicked = action.navigationType == .linkActivated
        if clicked, BrowserAddress.belongsElsewhere(url) {
            NSWorkspace.shared.open(url)
            return decisionHandler(.cancel)
        }
        guard BrowserAddress.allows(url), !action.shouldPerformDownload else { return decisionHandler(.cancel) }
        if clicked, action.modifierFlags.contains(.command), canAddTab {
            addTab(url, inFront: false)
            return decisionHandler(.cancel)
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
        let attached = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")?
            .lowercased().hasPrefix("attachment") == true
        if response.canShowMIMEType, !attached { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        if response.isForMainFrame {
            report("This card can’t download files. Open the page in \(Self.otherBrowser) to get this one.", for: webView, coversPage: true)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        guard let tab = tab(of: webView) else { return }
        tab.messages = 0
        tab.isQuiet = false
        guard tab.problem != nil else { return }
        objectWillChange.send()
        tab.clearProblem()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if webView === current.web { BrowserTopBar.shared.show() }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let tab = tab(of: webView) else { return }
        Task { [weak self, weak tab, weak webView] in
            // Give the page a moment to draw its pictures.
            try? await Task.sleep(for: .milliseconds(700))
            guard let self, let tab, let webView, tab.web === webView, webView.window != nil else { return }
            let configuration = WKSnapshotConfiguration()
            configuration.snapshotWidth = 458
            guard let picture = try? await webView.takeSnapshot(configuration: configuration) else { return }
            objectWillChange.send()
            tab.still = picture
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(webView, error, arrived: true) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(webView, error, arrived: false)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { report("This page stopped working.", for: webView) }

    /// `arrived` when some of the page had already loaded.
    private func failed(_ web: WKWebView, _ error: Error, arrived: Bool) {
        let error = error as NSError
        // A stopped load, and one that this class turned away, are not failures.
        if error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled { return }
        if error.domain == "WebKitErrorDomain" && error.code == 102 { return }
        report(error.localizedDescription, for: web, coversPage: !arrived)
        if !arrived, let url = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL, BrowserAddress.allows(url) { tab(of: web)?.failed = url }
    }

    private func report(_ problem: String, for web: WKWebView, coversPage: Bool = false) {
        guard let tab = tab(of: web) else { return }
        objectWillChange.send()
        if tab === current { BrowserTopBar.shared.show() }
        tab.clearProblem()
        tab.problem = problem
        tab.coversPage = coversPage && web.backForwardList.currentItem != nil
    }

    /// Links that ask for a new window open a tab, or the same one when there are five.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let url = action.request.url, url.absoluteString.isEmpty || BrowserAddress.allows(url) else { return nil }
        guard canAddTab else {
            if !url.absoluteString.isEmpty { webView.load(action.request) }
            return nil
        }
        let tab = BrowserTab(url: url.absoluteString.isEmpty ? URL(string: "about:blank") : url)
        let web = makeView(configuration)
        adopt(web, in: tab)
        insert(tab, inFront: true)
        return web
    }

    func webViewDidClose(_ webView: WKWebView) {
        if let position = tabs.firstIndex(where: { $0.web === webView }) { close(position) }
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        decisionHandler(.deny)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor () -> Void) {
        _ = ask(message, from: frame, in: webView, cancels: false)
        completionHandler()
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor (Bool) -> Void) {
        completionHandler(ask(message, from: frame, in: webView, cancels: true))
    }

    private func ask(_ message: String, from frame: WKFrameInfo, in web: WKWebView, cancels: Bool) -> Bool {
        let page = self.tab(of: web)
        if page?.isQuiet == true { return false }
        let alert = NSAlert()
        // Names the site, so its words can't pass for the app's own.
        alert.messageText = "\(frame.securityOrigin.host.isEmpty ? "This page" : frame.securityOrigin.host) says:"
        alert.informativeText = String(message.prefix(1000))
        alert.addButton(withTitle: "OK")
        if cancels { alert.addButton(withTitle: "Cancel") }
        // A page can show these without end, which would lock the whole app.
        if let page, page.messages > 0 {
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = "Don’t show more messages from this page"
        }
        NSApp.activate()
        let answer = alert.runModal()
        page?.messages += 1
        if alert.suppressionButton?.state == .on { page?.isQuiet = true }
        return answer == .alertFirstButtonReturn
    }

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.message = "Choose what to send to \(frame.securityOrigin.host)."
        NSApp.activate()
        completionHandler(panel.runModal() == .OK ? panel.urls : nil)
    }
}
