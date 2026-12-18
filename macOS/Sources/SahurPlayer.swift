import AppKit
import SwiftUI
import WebKit

private final class SahurPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() }
}

@MainActor
final class SahurPlayer: NSObject, NSWindowDelegate {
    private var panel: SahurPanel?

    static func frame(below anchor: CGRect, visible: CGRect) -> CGRect {
        let area = visible.insetBy(dx: 10, dy: 10)
        let top = min(anchor.minY - 8, area.maxY)
        let available = top - area.minY
        let height = max(120, min(642, available >= 432 ? available : area.height))
        let width = min(area.width, max(220, ((height - 74) * 9 / 16).rounded()))
        return CGRect(x: min(max(area.minX, anchor.midX - width / 2), area.maxX - width).rounded(),
                      y: max(area.minY, top - height), width: width, height: height)
    }

    func show(_ id: String, below anchor: CGRect, screen: NSScreen) {
        close()
        let frame = Self.frame(below: anchor, visible: screen.visibleFrame)
        let window = SahurPanel(contentRect: frame, styleMask: [.borderless, .closable, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isMovableByWindowBackground = true
        window.level = .floating
        window.title = "Tung Tung Tung Sahur"
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let host = NSHostingView(rootView: SahurPlayerView(id: id, pin: { [weak window] pinned in
            window?.level = pinned ? .floating : .normal
        }, close: { [weak window] in window?.close() }))
        host.sizingOptions = []
        window.contentView = host
        panel = window
        window.makeKeyAndOrderFront(nil)
    }

    func close() { panel?.close() }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing === panel else { return }
        closing.contentView = nil
        panel = nil
    }
}

private struct SahurPlayerView: View {
    @State var id: String
    let pin: (Bool) -> Void
    let close: () -> Void
    @State private var pinned = true
    @State private var route = SahurEmbed.Route.embed
    @State private var ready = false
    @State private var playing = false
    @State private var videoMuted = UserDefaults.standard.bool(forKey: "SahurMuted")
    @State private var controls = SahurEmbed.Controls()
    @State private var load = UUID()
    @AppStorage("SahurLastVideo") private var previous = ""


    private func select(_ next: String) {
        id = next
        previous = next
        playing = false
        ready = false
        route = .embed
        load = UUID()
    }

    private func advance() {
        guard route != .failed else { return }
        route = route.afterFailure
        playing = false
        ready = false
        load = UUID()
    }

    private func openBrowser() {
        if NSWorkspace.shared.open(SahurVideos.url(for: id)) { close() }
    }

    private func button(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 26, height: 28).contentShape(Rectangle())
        }.help(label).accessibilityLabel(label)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                button("xmark", "Close player", close)
                Spacer()
                Text("@creativestorydiy").font(.system(size: 12, weight: .semibold, design: .rounded))
                Spacer()
                button(pinned ? "pin.fill" : "pin", pinned ? "Unpin player" : "Keep on top") {
                    pinned.toggle()
                    pin(pinned)
                }.foregroundStyle(pinned ? .orange : .white)
            }.padding(.horizontal, 8).frame(height: 36)
            ZStack {
                Color.black
                if route == .failed {
                    VStack(spacing: 14) {
                        Image(systemName: "play.slash").font(.title)
                        Text("This clip couldn’t load here.").font(.callout)
                        Button("Open in browser ↗", action: openBrowser).buttonStyle(.borderedProminent)
                        Button("Try again") { select(id) }
                    }
                } else {
                    SahurEmbed(id: id, page: route == .page, muted: videoMuted, token: load, controls: controls) { token, state in
                        guard token == load else { return }
                        switch state {
                        case .failed: advance()
                        case .ready: ready = true
                        case .playing: ready = true; playing = true
                        case .paused: playing = false
                        case .muted: videoMuted = true
                        case .audible: videoMuted = false
                        }
                    }
                    .id(load)
                    if !ready { ProgressView().controlSize(.small).allowsHitTesting(false) }
                }
            }
            HStack(spacing: 6) {
                button("backward.fill", "Previous video") { select(SahurVideos.adjacent(id, step: -1)) }
                if route == .embed {
                    button(playing ? "pause.fill" : "play.fill", playing ? "Pause" : "Play") {
                        controls.send(playing ? .pause : .play)
                    }.disabled(!ready)
                }
                button("forward.fill", "Next video") { select(SahurVideos.adjacent(id, step: 1)) }
                Spacer()
                button("shuffle", "Random video") { select(SahurVideos.next(after: id)) }
                if route == .embed {
                    button(videoMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", videoMuted ? "Unmute" : "Mute") {
                        videoMuted.toggle()
                        controls.send(videoMuted ? .mute : .unMute)
                    }.disabled(!ready)
                }
                button("arrow.up.right.square", "Open on TikTok", openBrowser)
            }.padding(.horizontal, 12).frame(height: 38)
        }
        .buttonStyle(.plain).font(.system(size: 13, weight: .medium))
        .foregroundStyle(.white).environment(\.colorScheme, .dark)
        .background(Color(white: 0.075)).clipShape(RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(.white.opacity(0.14)))
        .onAppear { previous = id }
        .task(id: load) {
            guard route != .failed else { return }
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled && !ready { advance() }
        }
    }
}

extension SahurVideos {
    static func adjacent(_ id: String, step: Int) -> String {
        let index = ids.firstIndex(of: id) ?? 0
        return ids[(index + ids.count + step) % ids.count]
    }
}

struct SahurEmbed: NSViewRepresentable {
    enum Route {
        case embed, page, failed
        var afterFailure: Route { self == .embed ? .page : .failed }
    }

    static func allowsPage(_ url: URL) -> Bool {
        guard url.scheme == "https", let host = url.host?.lowercased(),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443 else { return false }
        return host == "tiktok.com" || host.hasSuffix(".tiktok.com")
    }

    enum Status { case ready, playing, paused, muted, audible, failed }

    @MainActor final class Controls {
        enum Command: String { case play, pause, mute, unMute }
        weak var browser: WKWebView?
        func send(_ command: Command) {
            browser?.evaluateJavaScript("sendCommand('\(command.rawValue)')", completionHandler: nil)
        }
    }
    let id: String
    let page: Bool
    let muted: Bool
    let token: UUID
    let controls: Controls
    let report: (UUID, Status) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(report: report, token: token, page: page) }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        let report: (UUID, Status) -> Void
        let token: UUID
        let page: Bool
        init(report: @escaping (UUID, Status) -> Void, token: UUID, page: Bool) {
            self.page = page
            self.report = report
            self.token = token
        }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let status = message.body as? String else { return }
            switch status {
            case "ready": report(token, .ready)
            case "playing": report(token, .playing)
            case "paused": report(token, .paused)
            case "muted": report(token, .muted)
            case "audible": report(token, .audible)
            case "failed": report(token, .failed)
            default: break
            }
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { report(token, .failed) }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if page { report(token, .ready) }
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as? URLError)?.code != .cancelled { report(token, .failed) }
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as? URLError)?.code != .cancelled { report(token, .failed) }
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let frame = action.targetFrame, let url = action.request.url else {
                decisionHandler(.cancel)
                return
            }
            if frame.isMainFrame {
                decisionHandler((page ? SahurEmbed.allowsPage(url) : url.absoluteString == "about:blank") ? .allow : .cancel)
            } else {
                decisionHandler(url.scheme == "https" || url.scheme == "about" ? .allow : .cancel)
            }
        }
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        if page {
            config.defaultWebpagePreferences.preferredContentMode = .mobile
            config.mediaTypesRequiringUserActionForPlayback = .all
        } else {
            config.mediaTypesRequiringUserActionForPlayback = []
            config.userContentController.add(context.coordinator, name: "status")
        }
        let browser = WKWebView(frame: .zero, configuration: config)
        controls.browser = browser
        browser.navigationDelegate = context.coordinator
        if page {
            browser.pageZoom = 0.66
            browser.load(URLRequest(url: SahurVideos.url(for: id)))
        } else {
            browser.loadHTMLString(Self.document(id: id, muted: muted), baseURL: nil)
        }
        return browser
    }

    func updateNSView(_ view: WKWebView, context: Context) {}

    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "status")
        view.pauseAllMediaPlayback()
        view.stopLoading()
        view.navigationDelegate = nil
        view.loadHTMLString("", baseURL: nil)
    }

    static func document(id: String, muted: Bool) -> String {
        guard SahurVideos.ids.contains(id) else { return "" }
        return """
        <!doctype html><style>html,body,iframe{width:100%;height:100%;border:0;margin:0;background:black;display:block}</style>
        <iframe title="TikTok" allow="autoplay; fullscreen" allowfullscreen></iframe>
        <script>
        const player = document.querySelector('iframe'), originURL = 'https://www.tiktok.com';
        const sendCommand = type => player.contentWindow.postMessage({'x-tiktok-player':true,type}, originURL);
        const notify = status => window.webkit.messageHandlers.status.postMessage(status);
        window.addEventListener('message', e => {
          if(e.source !== player.contentWindow || e.origin !== originURL || !e.data?.['x-tiktok-player']) return;
          const {type,value} = e.data;
          if(type === 'onPlayerReady') {
            if(\(muted)) sendCommand('mute');
            notify('ready');
          } else if(type === 'onStateChange' && value === 1) notify('playing');
          else if(type === 'onStateChange' && (value === 2 || value === 0)) notify('paused');
          else if(type === 'onMute') notify(value ? 'muted' : 'audible');
          else if(type === 'onPlayerError') notify(value?.errorCode === 3002 ? 'ready' : 'failed');
        });
        player.src = originURL + '/player/v1/\(id)?autoplay=1&controls=1&rel=0&music_info=0&description=0';
        </script>
        """
    }
}
