import AppKit
import SwiftUI

/// What a new user picks on the setup page. Nothing is created until they finish.
struct FirstRunChoice {
    enum Desktop: String, CaseIterable, Identifiable {
        case files = "Files"
        case filesAndIsland = "Files and the Island"
        case everything = "Files, Island and cards"

        var id: String { rawValue }
        var hasIsland: Bool { self != .files }
        var hasCards: Bool { self == .everything }
    }

    /// Themes that both modules and the Island can wear.
    static let themes: [ModuleTheme] = [.macOS, .macOSDark, .deepOcean, .vaporwave, .pine,
                                        .merlot, .honey, .wisteria, .walnut, .leather]
    static let cards: [ModuleCard] = [.worldClock, .notepad]
    static let filesSize = CGSize(width: 424, height: 262)
    /// Wide enough for two cards side by side at the Island's card width.
    static let cardsSize = CGSize(width: ModulePlacement.width(columns: 2), height: 216)

    var desktop = Desktop.filesAndIsland
    var folder: URL
    var theme = ModuleTheme.deepOcean

    /// Modules stacked down the left edge, below the Island's row.
    func modules(in area: CGRect) -> [DesktopModule] {
        let left = area.minX + 30
        let top = area.maxY - 60
        let filesFrame = CGRect(x: left, y: top - Self.filesSize.height,
                                width: Self.filesSize.width, height: Self.filesSize.height)
        var background = ModuleBackground()
        background.applyTheme(theme)
        var made = [DesktopModule(name: FileManager.default.displayName(atPath: folder.path), frame: filesFrame,
                                  color: 0, linkedFolder: FileLink(url: folder), background: background)]
        if desktop.hasCards {
            let cardsFrame = CGRect(x: left, y: filesFrame.minY - 24 - Self.cardsSize.height,
                                    width: Self.cardsSize.width, height: Self.cardsSize.height)
            var panel = DesktopModule.cardPanel(name: "Cards", frame: cardsFrame, color: 1)
            Self.cards.forEach { panel.cardSidebar?.insert($0) }
            panel.background = background
            made.append(panel)
        }
        if desktop.hasIsland { made.append(.dynamicIsland()) }
        return made
    }

    /// The Island and later modules start with the same theme.
    func saveTheme(in defaults: UserDefaults) {
        defaults.set(theme.rawValue, forKey: "NewTheme")
        defaults.set(theme.rawValue, forKey: IslandTheme.key)
    }
}

/// Shown once, when there is no saved layout. It blocks the rest of the launch, so nothing is saved before an answer.
@MainActor
final class FirstRunSetup: NSObject, NSWindowDelegate {
    private var result: FirstRunChoice?

    /// Returns nil when the user skips or closes the page.
    static func run() -> FirstRunChoice? {
        let setup = FirstRunSetup()
        let window = setup.makeWindow()
        NSApp.activate()
        NSApp.runModal(for: window)
        window.delegate = nil
        window.close()
        return setup.result
    }

    func makeWindow() -> NSWindow {
        let view = FirstRunView(choice: FirstRunChoice(folder: .documentsDirectory)) { [weak self] choice in
            self?.result = choice
            NSApp.stopModal()
        }
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Desktop Modules"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        NSApp.stopModal()
        return false
    }

    static func chooseFolder() -> URL? {
        let picker = NSOpenPanel()
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.canCreateDirectories = true
        picker.prompt = "Choose"
        return picker.runModal() == .OK ? picker.url : nil
    }
}

struct FirstRunView: View {
    private static let folders: [(name: String, url: URL)] = [
        ("Desktop", .desktopDirectory), ("Documents", .documentsDirectory), ("Downloads", .downloadsDirectory)
    ]

    @State var choice: FirstRunChoice
    let finish: (FirstRunChoice?) -> Void

    private var customFolder: Bool { !Self.folders.contains { $0.url.path == choice.folder.path } }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Set up your desktop").font(.system(size: 24, weight: .bold))
            desktops
            folderRow
            themeRow
            HStack {
                Button("Skip Setup") { finish(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
                Spacer()
                Button("Set Up My Desktop") { finish(choice) }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 30).padding(.top, 22).padding(.bottom, 20)
        .frame(width: 840)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var desktops: some View {
        HStack(spacing: 12) {
            ForEach(FirstRunChoice.Desktop.allCases) { desktop in
                desktopButton(desktop)
            }
        }
    }

    private func desktopButton(_ desktop: FirstRunChoice.Desktop) -> some View {
        let selected: Bool = choice.desktop == desktop
        let outline = RoundedRectangle(cornerRadius: 11)
        return Button { choice.desktop = desktop } label: {
            VStack(alignment: .leading, spacing: 9) {
                FirstRunPreview(desktop: desktop, folder: folderName, theme: choice.theme)
                    .clipShape(outline)
                    .overlay(outline.stroke(selected ? Color.accentColor : Color.primary.opacity(0.2),
                                            lineWidth: selected ? 3 : 1))
                Text(desktop.rawValue).fontWeight(.semibold)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(desktop.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var folderName: String { FileManager.default.displayName(atPath: choice.folder.path) }

    private var folderRow: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Folder to show").font(.headline)
            HStack(spacing: 8) {
                ForEach(Self.folders, id: \.name) { folder in
                    folderButton(folder.name, selected: choice.folder.path == folder.url.path) { choice.folder = folder.url }
                }
                folderButton(customFolder ? folderName : "Choose…", selected: customFolder) {
                    if let url = FirstRunSetup.chooseFolder() { choice.folder = url }
                }
            }
            Text("Nothing moves now. Files you drop in later will move into this folder. macOS may ask to allow access.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private func folderButton(_ name: String, selected: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        return Button(action: action) {
            Label(name, systemImage: "folder").fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .background(selected ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor), in: shape)
                .overlay(shape.strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.2)))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var themeRow: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Theme").font(.headline)
            HStack(alignment: .top, spacing: 8) {
                ForEach(FirstRunChoice.themes, id: \.rawValue) { theme in themeButton(theme) }
            }
        }
    }

    private func themeButton(_ theme: ModuleTheme) -> some View {
        let selected: Bool = choice.theme == theme
        let shape = RoundedRectangle(cornerRadius: 9)
        return Button { choice.theme = theme } label: {
            VStack(alignment: .leading, spacing: 7) {
                FirstRunSurface(theme: theme).frame(height: 38).clipShape(shape)
                    .overlay(shape.strokeBorder(Color.primary.opacity(0.18)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? Color.accentColor : .clear, lineWidth: 2.5)
                        .padding(-3))
                Text(theme.rawValue).font(.system(size: 11, weight: .semibold)).lineLimit(1).fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A theme's material as it looks on a module, without live window effects.
private struct FirstRunSurface: View {
    let theme: ModuleTheme
    @Environment(\.colorScheme) private var scheme

    /// The macOS theme follows the system between light and dark.
    static func shown(_ theme: ModuleTheme, in scheme: ColorScheme) -> ModuleTheme {
        theme == .macOS && scheme == .dark ? .macOSDark : theme
    }

    var body: some View {
        let shown: ModuleTheme = Self.shown(theme, in: scheme)
        if shown.isMac {
            Color(nsColor: shown.color.appKitColor)
        } else if let surface = IslandTheme(rawValue: shown.rawValue) {
            IslandSurface(theme: surface, notch: false, expanded: true)
        }
    }
}

/// A small drawing of the finished desktop. Its file names are examples, so no folder is read before the user finishes.
private struct FirstRunPreview: View {
    private static let desktopSize = CGSize(width: 840, height: 600)
    private static let scale: CGFloat = 0.3
    private static let files: [(symbol: String, name: String)] = [
        ("folder.fill", "Letters"), ("folder.fill", "Photos"), ("doc.text.fill", "Budget"), ("doc.text.fill", "Notes")
    ]

    let desktop: FirstRunChoice.Desktop
    let folder: String
    let theme: ModuleTheme
    @Environment(\.colorScheme) private var scheme

    private var ink: Color {
        let shown: ModuleTheme = FirstRunSurface.shown(theme, in: scheme)
        return Color(nsColor: shown.textColor ?? (shown.color.prefersLightText ? .white : .black))
    }

    /// White pages disappear on the pale themes.
    private var page: Color {
        let shown: ModuleTheme = FirstRunSurface.shown(theme, in: scheme)
        return shown.color.prefersLightText ? .white : Color(red: 0.45, green: 0.50, blue: 0.56)
    }

    var body: some View {
        let size = CGSize(width: Self.desktopSize.width * Self.scale, height: Self.desktopSize.height * Self.scale)
        ZStack(alignment: .topLeading) {
            wallpaper
            if desktop.hasIsland { island.offset(x: 495, y: 34) }
            files.offset(x: 44, y: 60)
            if desktop.hasCards { cards.offset(x: 44, y: 346) }
        }
        .frame(width: Self.desktopSize.width, height: Self.desktopSize.height, alignment: .topLeading)
        .scaleEffect(Self.scale, anchor: .topLeading)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .accessibilityHidden(true)
    }

    @ViewBuilder private var wallpaper: some View {
        if let image = BackgroundSample.ridgeline.image {
            Image(decorative: image, scale: 1).resizable().aspectRatio(contentMode: .fill)
                .frame(width: Self.desktopSize.width, height: Self.desktopSize.height).clipped()
        } else {
            Color(nsColor: BackgroundSample.ridgeline.color.appKitColor)
        }
    }

    private var island: some View {
        Text("10:00").font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
            .frame(width: 210, height: 40)
            .background { FirstRunSurface(theme: theme) }
            .clipShape(Capsule())
    }

    private var files: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(folder, systemImage: "folder").font(.system(size: 21, weight: .bold)).lineLimit(1)
            HStack(spacing: 8) {
                ForEach(Self.files, id: \.name) { file in
                    VStack(spacing: 8) {
                        Image(systemName: file.symbol).font(.system(size: 46))
                            .foregroundStyle(file.symbol == "folder.fill" ? Color(red: 0.47, green: 0.73, blue: 0.92) : page)
                            .shadow(color: .black.opacity(0.25), radius: 1)
                            .frame(height: 56)
                        Text(file.name).font(.system(size: 16))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .modifier(FirstRunPanel(theme: theme, ink: ink, size: FirstRunChoice.filesSize))
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cards").font(.system(size: 21, weight: .bold))
            HStack(spacing: 12) {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: "clock").font(.system(size: 46)).foregroundStyle(index == 1 ? Color.yellow : .white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.11, green: 0.13, blue: 0.25), in: RoundedRectangle(cornerRadius: 15))
                Image(systemName: "list.bullet").font(.system(size: 46)).foregroundStyle(Color(red: 0.24, green: 0.19, blue: 0.06))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.97, green: 0.87, blue: 0.47), in: RoundedRectangle(cornerRadius: 15))
            }
        }
        .modifier(FirstRunPanel(theme: theme, ink: ink, size: FirstRunChoice.cardsSize))
    }
}

private struct FirstRunPanel: ViewModifier {
    let theme: ModuleTheme
    let ink: Color
    let size: CGSize

    func body(content: Content) -> some View {
        content.padding(16).foregroundStyle(ink)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background { FirstRunSurface(theme: theme) }
            .clipShape(RoundedRectangle(cornerRadius: 22))
    }
}

/// Points out the menu bar item once, after setup.
@MainActor
enum FirstRunTip {
    static func show(from button: NSStatusBarButton) {
        guard button.window != nil else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        let tip = VStack(alignment: .trailing, spacing: 10) {
            Text("This menu adds more modules and cards, and opens Settings for themes.")
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Got It") { [weak popover] in popover?.close() }.keyboardShortcut(.defaultAction)
        }
        .padding(14).frame(width: 250)
        popover.contentViewController = NSHostingController(rootView: tip)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
}
