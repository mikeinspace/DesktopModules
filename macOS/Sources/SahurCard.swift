import AppKit
import AVFoundation
import Accelerate
import SwiftUI
import UniformTypeIdentifiers

enum SahurVideos {
    static let profile = URL(string: "https://www.tiktok.com/@creativestorydiy")!
    static let ids = [
        "7706022875345603853", "7705492301996379406", "7704542329033592077", "7704428887551315213",
        "7704370179089632525", "7704164886883912974", "7704163561395735822", "7703812177404202254",
        "7703446572603837709", "7703407321136876814", "7702191946877455629", "7700784712284917006",
        "7700783347257134349", "7699305029714382093", "7698246550564228366", "7698217359525367054",
        "7696735475758877966", "7695037134163414286", "7694449866197519629", "7693763755955506446",
        "7691418363083427085", "7690042043011288334", "7689148497324428557", "7688535486717086990",
        "7688139385459445005"
    ]

    static func url(for id: String) -> URL {
        profile.appendingPathComponent("video").appendingPathComponent(id)
    }

    static func next(after previous: String) -> String {
        ids.filter { $0 != previous }.randomElement() ?? ids[0]
    }

}

struct SahurCard: View {
    var presented = true
    var interaction: (Bool) -> Void = { _ in }
    let playVideo: (String) -> Void
    @AppStorage("SahurTaps") private var taps = 0
    @AppStorage("SahurMuted") private var muted = false
    @AppStorage("SahurLastVideo") private var previous = ""
    @AppStorage("SahurMusicPath") private var musicPath = ""
    @State private var music: AVAudioPlayer?
    @State private var issue: String?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("IslandMotion") private var motion = true

    // Filter the source once per backing resolution, before SwiftUI clips the scene.
    static func renderScene(scale: Int) -> CGImage? {
        guard let url = Bundle.main.url(forResource: "Sahur", withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let color = CGColorSpace(name: CGColorSpace.sRGB),
              let format = vImage_CGImageFormat(bitsPerComponent: 8, bitsPerPixel: 32,
                  colorSpace: color, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)),
              var input = try? vImage_Buffer(cgImage: image, format: format) else { return nil }
        defer { input.free() }
        guard var output = try? vImage_Buffer(width: 330 * scale, height: 110 * scale, bitsPerPixel: 32)
            else { return nil }
        defer { output.free() }
        guard vImageScale_ARGB8888(&input, &output, nil, vImage_Flags(kvImageHighQualityResampling)) == kvImageNoError
            else { return nil }
        return try? output.createCGImage(format: format)
    }
    static let scene = renderScene(scale: 1)
    static let retinaScene = renderScene(scale: 2)
    static let night = Bundle.main.url(forResource: "SahurNight", withExtension: "wav")
    private static let knock = NSSound(named: "Sahur")

    private func tap() {
        taps += 1
        guard !muted, let sound = Self.knock else { return }
        sound.stop()
        sound.currentTime = 0
        sound.play()
    }

    private func stopMusic() {
        music?.stop()
        music = nil
    }

    private func startMusic(path: String) {
        let url = path.isEmpty ? Self.night : URL(fileURLWithPath: path)
        guard let url, let player = try? AVAudioPlayer(contentsOf: url) else {
            issue = "Couldn’t load the music. Choose another file or use the built-in loop."
            return
        }
        player.numberOfLoops = -1
        player.volume = 0.32
        stopMusic()
        guard player.play() else { issue = "Couldn’t start audio playback."; return }
        musicPath = path
        muted = false
        music = player
    }

    private func chooseMusic() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.prompt = "Use as background music"
        interaction(true)
        defer { interaction(false) }
        if panel.runModal() == .OK, let url = panel.url, presented { startMusic(path: url.path) }
    }

    private func openTikTok(_ id: String? = nil) {
        let url = id.map(SahurVideos.url(for:)) ?? SahurVideos.profile
        guard NSWorkspace.shared.open(url) else { issue = "Couldn’t open TikTok in your browser."; return }
        stopMusic()
        if let id { previous = id }
    }

    private func control(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 28, height: 24)
                .background(.black.opacity(0.66), in: Capsule())
                .contentShape(Rectangle())
        }
        .help(title).accessibilityLabel(title)
        .padding(7)
    }

    private var artwork: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let wide = size.width > size.height * 3
            ZStack {
                if let scene = displayScale > 1 ? Self.retinaScene : Self.scene {
                    if wide {
                        Image(decorative: scene, scale: displayScale).resizable().interpolation(.high).scaledToFill()
                            .frame(width: size.width, height: size.height).blur(radius: 8)
                    }
                    Image(decorative: scene, scale: displayScale).resizable().interpolation(.high)
                        .frame(width: size.height * 3, height: size.height)
                        .mask {
                            if wide {
                                LinearGradient(colors: [.clear, .white, .white, .white, .white, .white, .white, .white, .clear],
                                               startPoint: .leading, endPoint: .trailing)
                            } else { Color.white }
                        }
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped().contentShape(Rectangle())
        }
    }

    var body: some View {
        Button(action: tap) {
            artwork.overlay(alignment: .bottomLeading) {
                Label(taps.formatted(), systemImage: "hand.tap")
                    .monospacedDigit().lineLimit(1)
                    .contentTransition(.numericText(value: Double(taps)))
                    .animation(reduced || !motion ? nil : .easeOut(duration: 0.14), value: taps)
                    .padding(.horizontal, 8).frame(height: 24)
                    .background(.black.opacity(0.66), in: Capsule()).padding(7)
            }
        }
        .accessibilityLabel("Tap Tung Tung Tung Sahur")
        .accessibilityValue("\(taps) taps")
        .overlay(alignment: .topLeading) {
            control("play.fill", "Watch a random @creativestorydiy video") {
                stopMusic()
                playVideo(SahurVideos.next(after: previous))
            }
            .contextMenu {
                Button("Play in Browser") { openTikTok(SahurVideos.next(after: previous)) }
                Button("Open @creativestorydiy on TikTok") { openTikTok() }
            }
        }
        .overlay(alignment: .topTrailing) {
            control(music == nil ? "music.note" : "pause.fill",
                    music == nil ? "Play background music • Right-click for tracks" : "Stop background music") {
                if music == nil { startMusic(path: musicPath) } else { stopMusic() }
            }
            .contextMenu {
                Button("Choose Audio File…") { chooseMusic() }
                Button("Play Built-in Night Loop") { startMusic(path: "") }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            control(muted ? "speaker.slash.fill" : "speaker.wave.2.fill", muted ? "Unmute Sahur" : "Mute Sahur") {
                muted.toggle()
                if muted { Self.knock?.stop(); stopMusic() }
            }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .foregroundStyle(.white)
        .onChange(of: presented) { if !presented { stopMusic() } }
        .onDisappear { stopMusic() }
        .alert("Sahur", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("OK") { issue = nil }
        } message: { Text(issue ?? "") }
    }
}
