import SwiftUI
import ServiceManagement
import Carbon.HIToolbox
#if canImport(Sparkle)
import Sparkle
#endif

@MainActor
enum IslandOptions {
    static func register() {
        UserDefaults.standard.register(defaults: [
            "HoverOpen": 320, "HoverClose": 450, "IslandMotion": true, "IslandOpacity": 1.0,
            "ClipLimit": 50, "IslandAccent": "Orange", "HideInFullscreen": true
        ])
    }

    nonisolated static func color(_ name: String) -> Color {
        switch name {
        case "Mint": .mint
        case "Blue": .blue
        case "Pink": .pink
        case "Purple": .purple
        default: .orange
        }
    }
    nonisolated static var accent: Color { color(UserDefaults.standard.string(forKey: "IslandAccent") ?? "") }
    static var order: [IslandDashboardModule] {
        IslandDashboardModule.slots(from: UserDefaults.standard.stringArray(forKey: IslandDashboardModule.preference),
                                    count: IslandDashboardModule.available.count)
    }
    static var cards: [IslandDashboardModule] { visibleCards(in: .standard) }

    static func visibleCards(in defaults: UserDefaults) -> [IslandDashboardModule] {
        let ordered = IslandDashboardModule.slots(from: defaults.stringArray(forKey: IslandDashboardModule.preference),
                                                   count: IslandDashboardModule.available.count)
        let hidden = defaults.stringArray(forKey: "HiddenCards") ?? []
        let visible = ordered.filter { !hidden.contains($0.rawValue) }
        return visible.isEmpty ? Array(ordered.prefix(1)) : visible
    }

    static func hide(_ module: IslandDashboardModule, in defaults: UserDefaults = .standard) {
        let current = visibleCards(in: defaults)
        guard current.count > 1, current.contains(module) else { return }
        let hidden = defaults.stringArray(forKey: "HiddenCards") ?? []
        defaults.set(hidden + [module.rawValue], forKey: "HiddenCards")
    }
    static var initialGroup: Int {
        max(0, min(UserDefaults.standard.integer(forKey: "IslandGroup"), CardLayout.pages(cards,rows:IslandModuleController.rows(),wide:CardLayout.savedWide,doubled:CardLayout.savedDoubled).count - 1))
    }
}

@MainActor
final class GlobalShortcut {
    private let id: UInt32
    private let key: Int
    private let modifiers: Int
    private var hotkey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var toggle: () -> Void = {}
    init(id: UInt32, key: Int, modifiers: Int) {
        self.id = id
        self.key = key
        self.modifiers = modifiers
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard id.signature == 0x444D4953 else { return OSStatus(eventNotHandledErr) }
            let pressed = id.id
            return MainActor.assumeIsolated {
                let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
                guard shortcut.id == pressed else { return OSStatus(eventNotHandledErr) }
                shortcut.toggle()
                return noErr
            }
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
    func enable(_ enabled: Bool) -> Bool {
        if let hotkey { UnregisterEventHotKey(hotkey); self.hotkey = nil }
        guard enabled else { return true }
        return handler != nil && RegisterEventHotKey(UInt32(key), UInt32(modifiers),
            EventHotKeyID(signature: 0x444D4953, id: id), GetApplicationEventTarget(), 0, &hotkey) == noErr
    }
    deinit {
        if let hotkey { UnregisterEventHotKey(hotkey) }
        if let handler { RemoveEventHandler(handler) }
    }
}

enum ModuleShortcut {
    static let preference = "ModuleShortcut"
    static func isOn(in defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: preference) as? Bool ?? true }
}

@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var section = 0
    @Published var display = NSScreen.screens.first.map { IslandDisplay($0) }
}

@MainActor
struct IslandSettings: View {
    @ObservedObject var navigation: SettingsNavigation
    @ObservedObject var clipboard: IslandClipboard
    let shortcut: GlobalShortcut
    let finderShortcut: GlobalShortcut
    let moduleShortcut: GlobalShortcut
    let changed: () -> Void
    #if canImport(Sparkle)
    let updater: SPUStandardUpdaterController
    #endif
    @AppStorage("IslandOpenOnHover") var hover = true
    @AppStorage(IslandWidth.Mode.collapsed.rawValue) var collapsedWidth = IslandWidth.saved(.collapsed)
    @AppStorage(IslandDisplayMode.key) var displayMode = IslandDisplayMode.saved()
    private var notch: Bool {
        navigation.display.map { displayMode.usesNotch(on: $0) } ?? (displayMode == .notch)
    }
    @AppStorage("IslandCardRows") var rows = IslandModuleController.rows()
    @AppStorage("IslandRememberTab") var rememberTab = false
    @AppStorage("HoverOpen") var open = 320
    @AppStorage("HoverClose") var close = 450
    @AppStorage("FollowPointer") var follow = false
    @AppStorage("HideInFullscreen") var hide = true
    @AppStorage(IslandTheme.key) var islandTheme = IslandTheme.standard
    @AppStorage("IslandAccent") var accent = "Orange"
    @AppStorage("IslandMotion") var motion = true
    @AppStorage("IslandOpacity") var opacity = 1.0
    @AppStorage("IslandShortcut") var hotkey = false
    @AppStorage("FinderShortcut") var finderHotkey = false
    @AppStorage(ModuleShortcut.preference) var moduleHotkey = true
    @AppStorage(Readability.largerKey) var largerText = false
    @AppStorage("RotateNews") var rotate = false
    @AppStorage("SelfieDelay") var delay = false
    @AppStorage("ClipLimit") var limit = 50
    @AppStorage("ClipExcluded") var excluded = ""
    @AppStorage("ClipImages") var images = false
    @AppStorage("DisableSnapping") var disableSnapping = false
    @AppStorage("PanelRadius") var panelRadius = 22
    @AppStorage("SyncAppearance") var syncAppearance = false
    @AppStorage("RememberDisplays") var rememberDisplays = false
    @AppStorage("SortCompleted") var sortCompleted = false
    @AppStorage("NewTheme") var theme = ""
    @AppStorage("NewList") var list = false
    @AppStorage("NewLocked") var locked = false
    @AppStorage("NewShortcuts") var shortcuts = false
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var issue = ""
    @State private var order = IslandOptions.order
    @State private var visible = Set(IslandOptions.cards)

    private var section: Int { navigation.section }
    private let pages = [("General","gearshape"), ("Appearance","paintbrush"), ("Island","capsule"),
                         ("Cards","square.grid.3x3"), ("Clipboard","list.clipboard"), ("Modules","macwindow"),
                         ("About","info.circle")]

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(pages.indices, id: \.self) { index in
                    Button { navigation.section = index } label: {
                        HStack(spacing: 8) {
                            Image(systemName: pages[index].1).frame(width: 18).foregroundStyle(IslandOptions.color(accent))
                            Text(pages[index].0)
                        }.padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                        .background(section == index ? Color.primary.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(section == index ? .isSelected : [])
                }
                Spacer()
            }.padding(12).frame(width: 166).background(.thinMaterial)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(pages[section].0).font(.title2.weight(.semibold)).padding(.leading, 20).padding(.top, 20)
                Group {
                    switch section {
                    case 1: appearance
                    case 2: island
                    case 3: cards
                    case 4: history
                    case 5: modules
                    case 6: about
                    default: general
                    }
                }.formStyle(.grouped)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }.frame(width: 700, height: 515).background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: [collapsedWidth.rawValue, String(rows), displayMode.rawValue, String(hover), String(follow), String(hide), accent, islandTheme.rawValue, String(motion)]) { changed() }
    }

    private var general: some View {
        Form {
            Toggle("Launch at login", isOn: $login).onChange(of: login) { _, enabled in
                let service = SMAppService.mainApp
                guard enabled != (service.status == .enabled) else { return }
                do {
                    if enabled { try service.register() } else { try service.unregister() }
                    issue = service.status == .requiresApproval ? "Allow Desktop Modules in Login Items in System Settings." : ""
                } catch { issue = error.localizedDescription }
                login = service.status == .enabled
            }
            Toggle("Toggle the Island with ⌥⌘I", isOn: $hotkey).onChange(of: hotkey) {
                if !shortcut.enable(hotkey) { hotkey = false; issue = "This shortcut is unavailable." }
            }
            Toggle("Find a file from any app with ⌃⌥F", isOn: $finderHotkey).onChange(of: finderHotkey) {
                if !finderShortcut.enable(finderHotkey) { finderHotkey = false; issue = "This shortcut is unavailable." }
            }
            Toggle("Jump to modules with ⌥⌘M", isOn: $moduleHotkey).onChange(of: moduleHotkey) {
                if !moduleShortcut.enable(moduleHotkey) { moduleHotkey = false; issue = "This shortcut is unavailable." }
            }
            if moduleHotkey {
                Text("While this is on, ⌥⌘M no longer minimizes every window in other apps.").foregroundStyle(.secondary)
            }
            if !issue.isEmpty { Text(issue).foregroundStyle(.secondary) }
            Section("When a module has keyboard focus") {
                LabeledContent("Next module", value: "⌥⌘M")
                LabeledContent("Next or previous control", value: "Tab   ⇧Tab")
                LabeledContent("Turn a dial or move a level", value: "←   →")
                LabeledContent("Open a file or press a button", value: "Return")
                LabeledContent("Menu for a file or card", value: "⌃Return")
                LabeledContent("Go back to the previous app", value: "Esc")
            }
            Section("When the Island has keyboard focus") {
                LabeledContent("Home, Tray, Clipboard, Camera", value: "⌘1 – ⌘4")
                LabeledContent("Previous or next card page", value: "←   →")
                LabeledContent("Preview selected Tray item", value: "Space")
                LabeledContent("Collapse", value: "Esc")
            }
            updates
        }
    }

    @ViewBuilder private var updates: some View {
        #if canImport(Sparkle)
        Toggle("Automatically check for updates", isOn: Binding(get: { updater.updater.automaticallyChecksForUpdates },
            set: { updater.updater.automaticallyChecksForUpdates = $0 }))
        Button("Check for Updates…") { updater.checkForUpdates(nil) }
        #else
        Text("Previews can check for updates daily. Turn this on or off in the menu bar menu.").foregroundStyle(.secondary)
        #endif
    }

    private var appearance: some View {
        Form {
            Picker("Island theme", selection: $islandTheme) {
                ForEach(IslandTheme.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            IslandThemePreview(theme: StudioSettings.effective(islandTheme,at:Date()), notch: notch, style: .calendar)
            if islandTheme == .standard {
                Picker("Island accent", selection: $accent) {
                    ForEach(["Orange","Mint","Blue","Pink","Purple"], id: \.self) { Text($0) }
                }
            } else if islandTheme.isMac {
                Text(islandTheme == .macOSDark ? "Always dark with silver accents." :
                        "Uses slate in light mode and silver in dark mode.").foregroundStyle(.secondary)
            }
            Section("Reading") {
                Toggle("Larger text in modules", isOn: $largerText).onChange(of: largerText) { changed() }
                Text("Text grows by about a fifth and cards by about a seventh. The Island keeps its size. For stronger outlines and text, turn on Increase Contrast in System Settings → Accessibility → Display.").foregroundStyle(.secondary)
            }
            StudioAppearance(changed:changed)
            Slider(value: $opacity, in: 0.8...1) { Text("Island opacity") }
            Toggle("Animate the Island", isOn: $motion)
            Text("System Reduce Motion and Reduce Transparency take priority.").foregroundStyle(.secondary)
        }
    }

    private var island: some View {
        Form {
            Picker("Collapsed width", selection: $collapsedWidth) {
                ForEach(IslandWidth.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            IslandRestPicker(notch: notch)
            StudioNotchSettings()
            Section {
                Picker("Display mode", selection: $displayMode) {
                    ForEach(IslandDisplayMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }.pickerStyle(.segmented)
            } footer: {
                Text("Automatic attaches to a fixed notch and floats on other displays, including Macs with Dynamic Island.")
            }
            Toggle("Follow the pointer between displays when collapsed", isOn: $follow)
            Toggle("Hide in full-screen spaces", isOn: $hide)
            Picker("Card rows", selection: $rows) {
                ForEach(1...3, id: \.self) { Text(String($0)) }
            }.pickerStyle(.segmented)
            Toggle("Remember the last Island tab", isOn: $rememberTab)
                .onChange(of: rememberTab) {
                    if !rememberTab { UserDefaults.standard.removeObject(forKey: "IslandLastTab") }
                }
            Toggle("Open on hover", isOn: $hover)
            if hover {
                Stepper("Open after \(open) ms", value: $open, in: 100...1500, step: 50)
                Stepper("Close after \(close) ms", value: $close, in: 100...2000, step: 50)
            }
        }
    }

    private func storeCards() {
        let previous = IslandDashboardModule.restored(from: UserDefaults.standard.stringArray(forKey: IslandDashboardModule.preference))
        let updated = IslandDashboardModule.storedOrder(order, previous: previous)
        let hidden = UserDefaults.standard.stringArray(forKey: "HiddenCards") ?? []
        let paused = IslandDashboardModule.paused.map(\.rawValue).filter(hidden.contains)
        UserDefaults.standard.set(order.filter { !visible.contains($0) }.map(\.rawValue) + paused, forKey: "HiddenCards")
        UserDefaults.standard.set(updated.map(\.rawValue), forKey: IslandDashboardModule.preference)
        changed()
    }

    private var cards: some View {
        Form {
            Section("Home • visibility and order") {
                Text("Turn off a card to remove it from Home and the card picker. Keep at least one card on.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                ForEach(order) { item in
                    HStack {
                        Toggle(item.rawValue, isOn: Binding(get: { visible.contains(item) }, set: { value in
                            if value { visible.insert(item) } else { visible.remove(item) }
                            storeCards()
                        })).toggleStyle(.checkbox).disabled(visible.count == 1 && visible.contains(item))
                        Spacer()
                        CardOptions(card:item,changed:changed)
                        ForEach([-1,1], id: \.self) { direction in
                            Button {
                                if let i = order.firstIndex(of: item), order.indices.contains(i+direction) {
                                    order.swapAt(i, i+direction)
                                    storeCards()
                                }
                            } label: { Image(systemName: direction < 0 ? "chevron.up" : "chevron.down") }
                            .disabled(item == (direction < 0 ? order.first : order.last))
                            .accessibilityLabel("Move \(item.rawValue) " + (direction < 0 ? "up" : "down"))
                        }
                    }
                }
            }
            Toggle("Rotate headlines every 15 seconds", isOn: $rotate)
            Toggle("Use a three-second selfie timer", isOn: $delay)
            ForEach(0..<3) { index in ZoneSetting(index: index) }
        }
        .onAppear { syncCards() }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            syncCards()
        }
    }

    private func syncCards() {
        if order != IslandOptions.order { order = IslandOptions.order }
        let current = Set(IslandOptions.cards)
        if visible != current { visible = current }
    }

    private var history: some View {
        Form {
            Toggle("Capture clipboard this session", isOn: Binding(get: { clipboard.enabled }, set: { clipboard.setEnabled($0) }))
            Toggle("Include copied images and screenshots", isOn: $images)
            Stepper("Keep \(limit) recent clips", value: $limit, in: 10...200, step: 10).onChange(of: limit) { clipboard.trim() }
            TextField("Excluded apps", text: $excluded, prompt: Text("Mail, Safari, com.example.app"))
            Text("Images up to 16 MB each, 64 MB total. Pins count toward the limit.").font(.system(size: 11)).foregroundStyle(.secondary)
            Text("Separate app names or bundle identifiers with commas. Exclusions use the active app at capture time. History and pinned clips stay in memory until cleared or you quit.").foregroundStyle(.secondary)
            Button("Clear All Clips", role: .destructive) { clipboard.clear() }
        }
    }

    private var modules: some View {
        Form {
            Section("Window layout") {
                Toggle("Snap to panels and screen edges", isOn: Binding(get:{ !disableSnapping },set:{ disableSnapping = !$0 }))
                Text("Hold Option while moving or resizing to bypass snapping.").font(.system(size: 11))
                Stepper("Corner radius · \(panelRadius) pt",value:$panelRadius,in:0...32).onChange(of:panelRadius) { changed() }
                Toggle("Remember positions for each display setup",isOn:$rememberDisplays).onChange(of:rememberDisplays) { changed() }
                Toggle("Move completed tasks to the bottom",isOn:$sortCompleted)
            }
            Section("Theme gallery") {
                Toggle("Sync all panels to the Island theme",isOn:$syncAppearance).onChange(of:syncAppearance) { changed() }
                Text("Sync replaces individual panel themes when you choose a shared palette. Custom paper colours are kept.").font(.system(size: 11))
                LazyVGrid(columns:[GridItem(.adaptive(minimum:106))],spacing:12) {
                    ForEach(ModuleTheme.allCases,id:\.rawValue) { palette in
                        Button {
                            theme = palette.rawValue
                            if syncAppearance, let shared = IslandTheme(rawValue:theme) { islandTheme = shared }
                        } label: {
                            VStack(spacing:4) {
                                HStack {
                                    Image(systemName:"folder.fill")
                                    Spacer()
                                    Image(systemName:theme == palette.rawValue ? "checkmark.circle.fill" : "square.grid.2x2")
                                }.padding(10).foregroundStyle(Color(nsColor:palette.accent))
                                .background(LinearGradient(colors:([palette.color]+palette.gradientStops).map{Color(nsColor:$0.appKitColor)},startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:9))
                                Text(palette.rawValue).font(.system(size: 11))
                            }
                        }.buttonStyle(.plain).disabled(syncAppearance && IslandTheme(rawValue:palette.rawValue) == nil)
                    }
                }
                Button("Use Default for New Panels") { theme = "" }.disabled(syncAppearance)
            }
            Section("New desktop modules") {
                Picker("View", selection: $list) {
                    Label("List", systemImage: "list.bullet").tag(true)
                    Label("Thumbnails", systemImage: "square.grid.2x2").tag(false)
                }.pickerStyle(.segmented)
                Toggle("Collect shortcuts on first drop", isOn: $shortcuts)
                Toggle("Lock position", isOn: $locked)
            }
        }
    }

    private var about: some View {
        Form {
            LabeledContent("Desktop Modules", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            Section("What’s new") {
                Text("Snap panels into place, assign workspaces to apps and browse theme previews. Scratchpad now supports multiple notes, Markdown, inline images and floating windows.")
            }
            updates
        }
    }
}

private struct ZoneSetting: View {
    let index: Int
    @AppStorage private var zone: String
    init(index: Int) {
        self.index = index
        _zone = AppStorage(wrappedValue: ["America/Toronto","Europe/London","Asia/Tokyo"][index], "WorldZone\(index)")
    }
    var body: some View {
        Picker("Clock \(index+1)", selection: $zone) {
            ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { Text($0.replacingOccurrences(of: "_", with: " ")).tag($0) }
        }
    }
}
