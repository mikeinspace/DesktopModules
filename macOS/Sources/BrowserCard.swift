import SwiftUI
import WebKit

/// Web pages and favorites. At double size the page is live and the card's header holds the controls. At its usual
/// size the card shows favorites or a picture of the page, and opening either enlarges it.
struct BrowserCard: View {
    /// A page is drawn at its real size instead of being magnified, so the card needs this much room to show one.
    static let liveWidth: CGFloat = 400
    /// Room for tabs beside the usual controls.
    static let wideWidth: CGFloat = 640

    /// How far a card this wide is magnified. Its header is not, so the grip, arrow and title match every card beside it.
    static func scale(width: CGFloat) -> CGFloat { width / CardFit.card.width }
    /// Tabs are smaller than the header, so the page keeps its room.
    static let tabHeight: CGFloat = 13
    /// What is left of the header and tabs while a full-screen page scrolls down.
    static let stripHeight: CGFloat = 9.5

    static func isLive(width: CGFloat, doubled: Bool) -> Bool { doubled || width >= liveWidth }

    let live: Bool
    var wide = false
    /// The header has shrunk to a strip, and takes the tabs with it.
    var tucked = false
    /// How far other cards of this size are magnified. Favorites and messages are drawn that much larger.
    var scale: CGFloat = 1
    /// How far the header is magnified. The tabs match it.
    var controls: CGFloat = 1
    var keepOpen: () -> Void = {}
    /// Makes the card large enough for a page. Without it, pages open in the owner's browser.
    var enlarge: (() -> Void)?
    @ObservedObject private var session = BrowserSession.shared
    @State private var card = UUID()

    var body: some View {
        Group {
            if live { page } else { small }
        }
        .onAppear { claim() }
        .onChange(of: live) { _, live in
            if live { claim() } else { session.release(card) }
        }
        .onChange(of: session.holder) { _, holder in
            if holder == nil { claim() }
        }
        .onDisappear { session.release(card) }
    }

    /// The page stays where it is until the other card lets go of it or this one is clicked.
    private func claim() { if live, session.holder == nil { session.claim(card) } }

    private func visit(_ url: URL) {
        guard live || enlarge != nil else {
            NSWorkspace.shared.open(url)
            return
        }
        session.open(url)
        if !live { enlarge?() }
    }

    // MARK: Double size

    /// How much taller the page is once the header has shrunk.
    private var gain: CGFloat {
        (IslandDashboardModule.headerHeight + (wide ? Self.tabHeight : 0) - Self.stripHeight) * controls
    }

    private var page: some View {
        VStack(spacing: 0) {
            if wide, !tucked { BrowserTabStrip(session: session, scale: controls) }
            ZStack {
                if session.holder != card {
                    elsewhere
                } else {
                    let covered: Bool = session.editing || session.current.isBlank
                    if !session.current.isBlank {
                        // Stays in place behind the favorites, so a video isn't cut off by a look at the address.
                        BrowserPage(session: session, tab: session.current.id, tucked: tucked, gain: gain, keepOpen: keepOpen).background(.white)
                            .opacity(covered ? 0 : 1).allowsHitTesting(!covered)
                    }
                    if covered { favorites } else if let problem = session.current.problem { trouble(problem) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var favorites: some View {
        VStack(alignment: .leading, spacing: 5 * scale) {
            Text("Favorites").font(.system(size: 6.5 * scale, weight: .semibold))
                .offset(x: -0.25 * scale)  // The F has room of its own before it. This puts it level with the tiles.
            BrowserFavorites(session: session, size: 22 * scale, text: max(11, 6 * scale), aligned: true, visit: visit)
        }
        .fixedSize(horizontal: true, vertical: false).padding(.top, 9 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.black.opacity(0.12))
    }

    private var message: CGFloat { scale / 2 }

    /// The system's buttons keep their small margins at every size, and a theme's accent can be too pale to read here.
    private func messageButton(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13 * message, weight: .medium)).lineLimit(1)
                .padding(.horizontal, 12 * message).padding(.vertical, 5 * message)
                .background(.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 7 * message)).contentShape(Rectangle())
        }
        .buttonStyle(.card)
    }

    private var elsewhere: some View {
        VStack(spacing: 10 * message) {
            Image(systemName: "macwindow.on.rectangle").font(.system(size: 26 * message))
            Text("The browser is open in another card.").font(.system(size: 13 * message))
            messageButton("Show Here") { session.claim(card) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func trouble(_ problem: String) -> some View {
        VStack(spacing: 12 * message) {
            Text(problem).font(.system(size: 13 * message)).multilineTextAlignment(.center).frame(maxWidth: 340 * message)
            HStack(spacing: 8 * message) {
                messageButton("Try Again") { session.reload() }
                messageButton("Open in \(BrowserSession.otherBrowser)") { session.openElsewhere() }
            }
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.96)).environment(\.colorScheme, .light).foregroundStyle(.black)
    }

    // MARK: Usual size

    @ViewBuilder private var small: some View {
        if session.current.isBlank || enlarge == nil {
            VStack(spacing: 10) {
                if let enlarge {
                    Button {
                        session.editing = true
                        enlarge()
                    } label: {
                        Label("Search or enter address", systemImage: "magnifyingglass").font(.system(size: 12))
                            .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                            .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 7)).contentShape(Rectangle())
                    }
                    .buttonStyle(.card)
                }
                BrowserFavorites(session: session, size: 34, text: 11, most: enlarge == nil ? 8 : 4, visit: visit)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
        } else {
            Button { enlarge?() } label: { still }.buttonStyle(.card)
                .padding(.horizontal, 10).padding(.bottom, 10)
                .accessibilityLabel("Open \(session.current.name)")
        }
    }

    private var still: some View {
        Color.black.opacity(0.22)
            .overlay(alignment: .top) {
                if let picture = session.current.still { Image(nsImage: picture).resizable().scaledToFill() }
            }
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.current.name).font(.system(size: 12, weight: .semibold))
                    Text(BrowserAddress.name(of: session.current.url)).font(.system(size: 11)).opacity(0.85)
                }
                .lineLimit(1).foregroundStyle(.white)
                .padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
                .background(CardArtwork.color(0x0a141c).opacity(0.88))
            }
            .clipShape(RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
    }
}

private struct BrowserFavorites: View {
    @ObservedObject var session: BrowserSession
    let size: CGFloat
    let text: CGFloat
    var most = BrowserFavorite.limit
    /// Starts the first tile at the edge, under a heading.
    var aligned = false
    let visit: (URL) -> Void

    private static let colors: [UInt32] = [0x1d4e6e, 0x1f6f78, 0x8a3b2a, 0x3d6b35, 0x5b4a8a, 0x8a5a12, 0x7a2f5c, 0x3b4c5a]

    var body: some View {
        if session.favorites.isEmpty {
            Text("Open a page, then choose Add to Favorites in the card’s menu.").font(.system(size: max(11, text)))
                .multilineTextAlignment(aligned ? .leading : .center).frame(width: aligned ? size * 5.5 : nil, alignment: .leading)
                .frame(maxWidth: aligned ? nil : .infinity)
        } else {
            let column: GridItem = aligned ? GridItem(.fixed(size), spacing: size / 2) : GridItem(.flexible(), spacing: 0)
            LazyVGrid(columns: Array(repeating: column, count: 4), spacing: aligned ? size / 4 : 6) {
                ForEach(Array(session.favorites.prefix(most).enumerated()), id: \.element.id) { place, favorite in
                    Button { visit(favorite.url) } label: { tile(favorite, color: Self.colors[place % Self.colors.count]) }
                        .buttonStyle(.card).help(favorite.url.absoluteString)
                        .contextMenu {
                            Button("Rename…") { rename(favorite) }
                            Button("Remove from Favorites") { session.removeFavorite(favorite.url) }
                        }
                }
            }
        }
    }

    private func tile(_ favorite: BrowserFavorite, color: UInt32) -> some View {
        VStack(spacing: aligned ? size / 12 : 4) {
            Text(favorite.name.prefix(1).uppercased()).font(.system(size: size * 0.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white).frame(width: size, height: size)
                .background(CardArtwork.color(color), in: RoundedRectangle(cornerRadius: size * 0.25))
                .accessibilityHidden(true)
            Text(favorite.name).font(.system(size: text)).lineLimit(1).allowsTightening(true)
                .frame(width: aligned ? size * 1.4 : nil)
        }
        .frame(width: aligned ? size : nil).frame(maxWidth: aligned ? nil : .infinity).contentShape(Rectangle())
    }

    private func rename(_ favorite: BrowserFavorite) {
        let answer = CardPrompt.ask("Rename Favorite", fields: [CardPrompt.Field(label: "Name", value: favorite.name)])
        if let name = answer?.first { session.renameFavorite(favorite.url, name) }
    }
}

/// The live page. The session owns the web view, so it survives the card being hidden or moved.
private struct BrowserPage: NSViewRepresentable {
    @ObservedObject var session: BrowserSession
    let tab: UUID
    let tucked: Bool
    let gain: CGFloat
    let keepOpen: () -> Void

    func makeNSView(context: Context) -> BrowserPageFrame { BrowserPageFrame() }

    func updateNSView(_ view: BrowserPageFrame, context: Context) {
        if let web = session.liveView() {
            web.onPress = keepOpen
            if web.superview !== view { view.hold(web) }
        }
        view.tuck(tucked, gain: gain)
    }

    static func dismantleNSView(_ view: BrowserPageFrame, coordinator: ()) {
        view.subviews.forEach { $0.removeFromSuperview() }
    }
}

/// Holds the page while the header shrinks or returns. A page draws a moment after it is resized, so it takes its
/// taller size before the movement and gives it up after, and this view's lower edge hides the rest.
private final class BrowserPageFrame: NSView {
    private var tucked = false
    private var settling: Task<Void, Never>?

    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { nil }

    func hold(_ web: BrowserWebView) {
        subviews.forEach { $0.removeFromSuperview() }
        addSubview(web)
        settle()
    }

    func tuck(_ next: Bool, gain: CGFloat) {
        guard next != tucked else { return }
        tucked = next
        // After a quick change of direction the page still has its taller size.
        if next, settling == nil { place(bounds.height + gain) }
        settleSoon()
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        guard settling != nil, oldSize.width == bounds.width else { return settle() }
        place(max(bounds.height, subviews.first?.frame.height ?? 0))
        settleSoon()
    }

    /// Level with the top, where the page is scrolled from.
    private func place(_ height: CGFloat) {
        for view in subviews { view.frame = CGRect(x: 0, y: bounds.height - height, width: bounds.width, height: height) }
    }

    private func settle() {
        settling?.cancel()
        settling = nil
        place(bounds.height)
    }

    /// Every step of the movement puts this off.
    private func settleSoon() {
        settling?.cancel()
        settling = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.15))
            if !Task.isCancelled { self?.settle() }
        }
    }
}

/// The controls in a live card's header, between the grip and the card menu.
/// Sizes are for a header at the usual size, which is magnified with it.
struct BrowserBar: View {
    @ObservedObject private var session = BrowserSession.shared
    let ink: Color
    let wide: Bool
    var keepOpen: () -> Void = {}
    @State private var text = ""
    @FocusState private var focused: Bool

    init(ink: Color, wide: Bool, keepOpen: @escaping () -> Void = {}) {
        self.ink = ink
        self.wide = wide
        self.keepOpen = keepOpen
    }

    private var web: BrowserWebView? { session.current.web }

    var body: some View {
        HStack(spacing: 1) {
            key("chevron.left", "Back") { session.back() }.disabled(!session.canGoBack)
            key("chevron.right", "Forward") { session.forward() }.disabled(web?.canGoForward != true)
            address.padding(.horizontal, 3)
            let loading: Bool = web?.isLoading == true
            key(loading ? "xmark" : "arrow.clockwise", loading ? "Stop" : "Reload") { session.reload() }
                .disabled(session.current.isBlank)
            // With room for a row of tabs, the menu is not needed.
            if !wide { tabs }
        }
        .foregroundStyle(ink)
        .onChange(of: session.editing) { _, editing in if editing { begin() } }
        .onAppear { if session.editing { begin() } }
    }

    private func begin() {
        text = session.current.address?.absoluteString ?? ""
        keepOpen()
        // The field takes the focus once it is on screen.
        DispatchQueue.main.async { focused = true }
    }

    private func key(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 8.5, weight: .semibold)).frame(width: 17, height: 20).contentShape(Rectangle())
        }
        .buttonStyle(.card).help(label).accessibilityLabel(label)
    }

    @ViewBuilder private var address: some View {
        if session.editing {
            TextField("Search or enter address", text: $text).textFieldStyle(.plain).font(.system(size: 8.5))
                .focused($focused)
                .onSubmit { session.go(text) }
                .onExitCommand { session.editing = false }
                .padding(.horizontal, 5).frame(height: 16)
                .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 5))
                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(ink.opacity(0.6), lineWidth: 0.7) }
        } else {
            Button { session.editing = true } label: {
                HStack(spacing: 3) {
                    Image(systemName: icon).font(.system(size: 7, weight: .semibold))
                    ViewThatFits(in: .horizontal) {
                        Text(label).lineLimit(1)
                        Text(shortLabel).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .font(.system(size: 8.5, weight: .medium))
                }
                .padding(.horizontal, 5).frame(maxWidth: .infinity, minHeight: 16)
                .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 5)).contentShape(Rectangle())
            }
            .buttonStyle(.card).help(session.current.address?.absoluteString ?? "Search or enter address")
            .accessibilityLabel("Address and search")
            .accessibilityValue(session.current.isBlank ? "" : label)
        }
    }

    private var icon: String {
        if session.current.isBlank { return "magnifyingglass" }
        return session.current.address?.scheme == "https" ? "lock.fill" : "lock.slash.fill"
    }

    private var label: String {
        if session.current.isBlank { return "Search or enter address" }
        let name = BrowserAddress.name(of: session.current.address)
        return session.current.address?.scheme == "http" ? name + " — Not Secure" : name
    }

    private var shortLabel: String {
        session.current.isBlank ? "Search" : BrowserAddress.name(of: session.current.address)
    }

    private var tabs: some View {
        Menu {
            ForEach(Array(session.tabs.enumerated()), id: \.element.id) { place, tab in
                Toggle(String(tab.name.prefix(50)), isOn: Binding(get: { place == session.index }, set: { _ in session.select(place) }))
            }
            Divider()
            Button("New Tab") { session.addTab() }.disabled(!session.canAddTab)
            Button("Close Tab") { session.close(session.index) }
        } label: {
            // The count is an image, because a menu keeps only the text or image of its label.
            Image(systemName: "\(session.tabs.count).square").font(.system(size: 10, weight: .medium))
                .foregroundStyle(ink).frame(width: 17, height: 20).contentShape(Rectangle())
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
        .help("Tabs").accessibilityLabel("\(session.tabs.count) tabs")
    }
}

/// The site's name in place of the header. A click brings the whole header back.
struct BrowserStrip: View {
    @ObservedObject private var session = BrowserSession.shared
    let ink: Color
    let scale: CGFloat

    init(ink: Color, scale: CGFloat) {
        self.ink = ink
        self.scale = scale
    }

    var body: some View {
        let secure: Bool = session.current.address?.scheme == "https"
        Button { BrowserTopBar.shared.show() } label: {
            HStack(spacing: 1.8 * scale) {
                Image(systemName: secure ? "lock.fill" : "lock.slash.fill").font(.system(size: 3.8 * scale, weight: .semibold))
                Text(BrowserAddress.name(of: session.current.address)).font(.system(size: 4.7 * scale, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(ink).padding(.horizontal, IslandDashboardModule.gripInset * scale)
            .frame(maxWidth: .infinity).frame(height: BrowserCard.stripHeight * scale).contentShape(Rectangle())
        }
        .buttonStyle(.card).help("Show the address and tabs").accessibilityLabel("Show the address and tabs")
    }
}

private struct BrowserTabStrip: View {
    @ObservedObject var session: BrowserSession
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 2 * scale) {
            ForEach(Array(session.tabs.enumerated()), id: \.element.id) { place, tab in chip(tab, place) }
            Button { session.addTab() } label: {
                Image(systemName: "plus").font(.system(size: 5 * scale, weight: .semibold))
                    .frame(width: 10.5 * scale, height: 10.5 * scale).contentShape(Rectangle())
            }
            .buttonStyle(.card).disabled(!session.canAddTab)
            .help(session.canAddTab ? "New Tab" : "Close a tab to open another").accessibilityLabel("New Tab")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, IslandDashboardModule.gripInset * scale)
        // The tabs are nearer the address than the page, so they read as part of the header.
        .frame(height: BrowserCard.tabHeight * scale, alignment: .top)
    }

    private func chip(_ tab: BrowserTab, _ place: Int) -> some View {
        let front: Bool = place == session.index
        return HStack(spacing: 0) {
            Button { session.select(place) } label: {
                Text(tab.name).font(.system(size: 5 * scale, weight: front ? .semibold : .regular)).lineLimit(1)
                    .padding(.leading, 4 * scale).frame(maxWidth: .infinity, minHeight: 10.5 * scale, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.card).accessibilityAddTraits(front ? .isSelected : [])
            Button { session.close(place) } label: {
                Image(systemName: "xmark").font(.system(size: 3.6 * scale, weight: .bold))
                    .frame(width: 10 * scale, height: 10.5 * scale).contentShape(Rectangle())
            }
            .buttonStyle(.card).help("Close Tab").accessibilityLabel("Close \(tab.name)")
        }
        .frame(maxWidth: 80 * scale)
        .background(.primary.opacity(front ? 0.18 : 0.06), in: RoundedRectangle(cornerRadius: 3 * scale))
    }
}
