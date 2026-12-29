import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI
#if canImport(Sparkle)
import Sparkle
#endif
import UniformTypeIdentifiers

extension NSMenu {
    func addDesktopModulesVersion() {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else { return }
        addItem(NSMenuItem(title: "Version \(version)", action: nil, keyEquivalent: ""))
    }
}

@MainActor
final class DesktopModulesApp: NSObject, NSApplicationDelegate, NSMenuItemValidation, NSMenuDelegate {
    private static let showInDockKey = "ShowInDock"
    private let storage = ModuleStorage()
    private var modules: [DesktopModule] = []
    private var panels: [UUID: ModulePanelController] = [:]
    private let shortcut = GlobalShortcut(id: 1, key: kVK_ANSI_I, modifiers: cmdKey | optionKey)
    private let finderShortcut = GlobalShortcut(id: 2, key: kVK_ANSI_F, modifiers: controlKey | optionKey)
    private lazy var finder = FileFinder(show: { [weak self] in self?.showInModule($0) }, open: { [weak self] in self?.openFound($0) })
    private let moduleShortcut = GlobalShortcut(id: 3, key: kVK_ANSI_M, modifiers: cmdKey | optionKey)
    /// The app that had the keyboard before ⌥⌘M moved it to a module.
    private var appBeforeModules: NSRunningApplication?
    private var settingsWindow: NSWindow?
    private let settingsNavigation = SettingsNavigation()

    func showCardSettings() {
        settingsNavigation.section = 3
        showSettings()
    }

    func hideCard(_ module: IslandDashboardModule) {
        IslandOptions.hide(module)
        island?.preferencesChanged()
    }
    #if canImport(Sparkle)
    private lazy var updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    #else
    private let previewUpdates = PreviewUpdateChecker()
    #endif

    @objc private func checkForUpdates() {
        #if canImport(Sparkle)
        updater.checkForUpdates(nil)
        #else
        previewUpdates.check(manual: true)
        #endif
    }

    @objc private func toggleAutomaticPreviewUpdates(_ sender: NSMenuItem) {
        #if !canImport(Sparkle)
        previewUpdates.automatic.toggle()
        sender.state = previewUpdates.automatic ? .on : .off
        if previewUpdates.automatic { previewUpdates.check(manual: false) }
        #endif
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            let apply: () -> Void = { [weak self] in
                self?.applyReadability()
                self?.applyDesign()
                self?.island?.preferencesChanged()
                if let options = self?.statusItem?.menu?.item(withTitle: "Dynamic Island Settings")?.submenu {
                    options.item(withTitle: "Open on Hover")?.state = IslandModuleController.opensOnHover ? .on : .off
                    let mode = IslandDisplayMode.saved()
                    options.item(withTitle: "Display Mode")?.submenu?.items.forEach {
                        $0.state = $0.title == mode.rawValue ? .on : .off
                    }
                    options.item(withTitle: "Card Rows")?.submenu?.items.forEach {
                        $0.state = $0.tag == IslandModuleController.rows() ? .on : .off
                    }
                }
            }
            #if canImport(Sparkle)
            let view = IslandSettings(navigation: settingsNavigation, clipboard: clipboard, shortcut: shortcut, finderShortcut: finderShortcut, moduleShortcut: moduleShortcut, changed: apply, updater: updater)
            #else
            let view = IslandSettings(navigation: settingsNavigation, clipboard: clipboard, shortcut: shortcut, finderShortcut: finderShortcut, moduleShortcut: moduleShortcut, changed: apply)
            #endif
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Desktop Modules Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private let clipboard = IslandClipboard()
    private var island: IslandModuleController?
    private var islandItem: NSMenuItem?
    private var statusItem: NSStatusItem?
    private let removedMenu = NSMenu()
    private var undoNotice: UndoNotice?
    private let cardPicker = CardPicker()
    private var soundWatch: AnyCancellable?
    private var visibilityItem: NSMenuItem?
    private var modulesVisible = true
    private var writeErrorReported = false
    private var folderRefreshTimer: Timer?
    private var themes: [SavedModuleTheme] = []
    private var themeFile: URL { storage.file.deletingLastPathComponent().appendingPathComponent("themes.json") }

    func applicationWillFinishLaunching(_ notification: Notification) {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Desktop Modules")
        IslandOptions.register()
        appMenu.addDesktopModulesVersion()
        appMenu.addItem(menuItem("Settings…", #selector(showSettings), ","))
        appMenu.addItem(menuItem("Check for Updates…", #selector(checkForUpdates), ""))
        appMenu.addItem(menuItem("Quit Desktop Modules", #selector(quit), "q"))
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)
        let edit = NSMenu(title: "Edit")
        let editItem = NSMenuItem()
        for (title, action, key) in [("Undo","undo:","z"), ("Redo","redo:","Z"), ("Cut","cut:","x"),
                                     ("Copy","copy:","c"), ("Paste","paste:","v"), ("Select All","selectAll:","a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        editItem.submenu = edit
        mainMenu.addItem(editItem)
        NSApp.mainMenu = mainMenu

        let preferences = UserDefaults.standard
        preferences.register(defaults: [Self.showInDockKey: true])
        let showInDock = preferences.bool(forKey: Self.showInDockKey)
        NSApp.setActivationPolicy(showInDock ? .regular : .accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        StudioSettings.migrateRetiredTheme(in: .standard)
        configureMenu()
        #if canImport(Sparkle)
        _ = updater
        #endif
        shortcut.toggle = { [weak self] in
            guard let self else { return }
            if !modulesVisible { toggleModules() }
            if island == nil { toggleIslandModule() }
            island?.toggleExpanded()
        }
        if !shortcut.enable(UserDefaults.standard.bool(forKey: "IslandShortcut")) {
            UserDefaults.standard.set(false, forKey: "IslandShortcut")
        }
        finderShortcut.toggle = { [weak self] in
            // An open alert or file dialog keeps the keyboard.
            guard let self, NSApp.modalWindow == nil else { return }
            if finder.isShown { finder.close() } else { findFile() }
        }
        if !finderShortcut.enable(UserDefaults.standard.bool(forKey: "FinderShortcut")) {
            UserDefaults.standard.set(false, forKey: "FinderShortcut")
        }
        moduleShortcut.toggle = { [weak self] in self?.focusNextModule() }
        if ModuleShortcut.isOn(), !moduleShortcut.enable(true) {
            UserDefaults.standard.set(false, forKey: ModuleShortcut.preference)
        }
        Readability.shared.onContrastChange = { [weak self] in
            for panel in self?.panels.values.map({ $0 }) ?? [] { panel.refreshReadability() }
        }
        do { themes = try JSONDecoder().decode([SavedModuleTheme].self, from: Data(contentsOf: themeFile)) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile {}
        catch { showError("Couldn’t load saved themes", error.localizedDescription) }
        var firstRun = false
        do {
            if let saved = try storage.load() {
                modules = saved
            } else {
                firstRun = true
                if let choice = FirstRunSetup.run() {
                    choice.saveTheme(in: .standard)
                    modules = choice.modules(in: NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1024, height: 768))
                } else {
                    modules = [
                        DesktopModule(name: "Projects", frame: newFrame(at: 0), color: 0, linkOnFirstDrop: true),
                        DesktopModule(name: "Reference", frame: newFrame(at: 1), color: 1, linkOnFirstDrop: true)
                    ]
                }
                save()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Desktop Modules couldn’t load your layout"
            alert.informativeText = error.localizedDescription + " You can restore a daily backup. The unreadable layout will be kept."
            alert.addButton(withTitle:"Choose Backup…")
            alert.addButton(withTitle:"Quit")
            NSApp.activate()
            guard alert.runModal() == .alertFirstButtonReturn else { NSApp.terminate(nil); return }
            let picker = NSOpenPanel()
            picker.directoryURL = storage.recoveryDirectory
            picker.allowedContentTypes = [.json]
            guard picker.runModal() == .OK, let url = picker.url else { NSApp.terminate(nil); return }
            do {
                modules = try JSONDecoder().decode(LayoutBackup.self,from:Data(contentsOf:url)).restored()
                let original = storage.file.deletingLastPathComponent().appendingPathComponent("Unreadable-\(UUID().uuidString).json")
                try FileManager.default.copyItem(at:storage.file,to:original)
                try storage.save(modules)
            } catch {
                showError("Couldn’t recover this layout",error.localizedDescription)
                NSApp.terminate(nil)
                return
            }
        }
        ModuleStacks.normalize(&modules)
        for module in modules { installPanel(module) }
        syncStackWindows()
        applyDesign()
        NotificationCenter.default.addObserver(self,selector:#selector(screensChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(frontAppChanged(_:)),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        saveDailyBackup()
        RecentlyRemoved.shared.prune()
        NotificationCenter.default.addObserver(self,selector:#selector(dayChanged),name:.NSCalendarDayChanged,object:nil)
        if firstRun {
            // The menu bar places its items after launch.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                if let button = self?.statusItem?.button { FirstRunTip.show(from: button) }
            }
        }
        folderRefreshTimer = Timer.scheduledTimer(timeInterval: 2, target: self,
                                                  selector: #selector(checkLinkedFolders), userInfo: nil, repeats: true)
        folderRefreshTimer?.tolerance = 0.35
        #if !canImport(Sparkle)
        previewUpdates.start()
        #endif
    }

    @objc private func checkLinkedFolders() {
        guard modulesVisible else { return }
        for controller in panels.values where controller.panel.isVisible { controller.checkFolder() }
    }

    private func applyReadability() {
        let readability = Readability.shared
        let before = readability.larger
        readability.reload()
        guard before != readability.larger else { return }
        for panel in panels.values { panel.refreshReadability() }
    }

    /// Moves the keyboard to a module, then to the next one in reading order each time.
    private func focusNextModule() {
        guard NSApp.modalWindow == nil else { return }
        if !modulesVisible { toggleModules() }
        let full = ModulePanelController.fullScreenModule
        let shown = panels.values.filter { $0.panel.isVisible && (full == nil || $0 === full) }
            .sorted { ModuleFocus.precedes($0.panel.frame, $1.panel.frame) }
        guard !shown.isEmpty else { return }
        let current = shown.firstIndex { $0.panel.isKeyWindow }
        if current.map({ shown[$0].panel.keyboardNavigating }) != true {
            appBeforeModules = NSWorkspace.shared.frontmostApplication
        }
        shown[current.map { ($0 + 1) % shown.count } ?? 0].beginKeyboardNavigation()
    }

    private func leaveKeyboardNavigation(_ controller: ModulePanelController?) {
        controller?.endKeyboardNavigation()
        // These panels take the keyboard without activating this app, so the other app is usually still in front.
        if let app = appBeforeModules, app != .current, !app.isTerminated,
           app != NSWorkspace.shared.frontmostApplication { app.activate() }
        appBeforeModules = nil
    }

    private func refreshLinkedFolders() {
        guard modulesVisible else { return }
        for controller in panels.values where controller.panel.isVisible { controller.refreshFolder() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if pendingSave != nil { save() }
        folderRefreshTimer?.invalidate()
        #if !canImport(Sparkle)
        previewUpdates.stop()
        #endif
        clipboard.setEnabled(false)
        island?.close()
    }

    private func configureMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.2x2.fill",
                                      accessibilityDescription: "Desktop Modules")
        item.button?.toolTip = "Desktop Modules"
        let menu = NSMenu()
        let header = NSMenuItem(title: "Desktop Modules", action: nil, keyEquivalent: "")
        menu.addItem(header)
        menu.addDesktopModulesVersion()
        menu.addItem(menuItem("Settings…", #selector(showSettings), ","))
        menu.addItem(menuItem("Check for Updates…", #selector(checkForUpdates), ""))
        #if !canImport(Sparkle)
        let autoUpdates = menuItem("Automatically Check for Updates", #selector(toggleAutomaticPreviewUpdates(_:)), "")
        autoUpdates.state = previewUpdates.automatic ? .on : .off
        menu.addItem(autoUpdates)
        #endif
        menu.addItem(.separator())
        let work = NSMenuItem(title:"Workspaces",action:nil,keyEquivalent:"")
        work.submenu = workspacesMenu
        rebuildWorkspaces()
        menu.addItem(work)
        menu.addItem(menuItem("New Module…", #selector(createModule), "n"))
        menu.addItem(menuItem("New Card Module…", #selector(chooseCards), ""))
        let islandAction = menuItem("Add Dynamic Island", #selector(toggleIslandModule), "")
        menu.addItem(islandAction)
        islandItem = islandAction
        let presentation = NSMenuItem(title: "Dynamic Island Settings", action: nil, keyEquivalent: "")
        let options = NSMenu()
        let hoverOption = menuItem("Open on Hover", #selector(toggleIslandHover(_:)), "")
        hoverOption.state = IslandModuleController.opensOnHover ? .on : .off
        options.addItem(hoverOption)
        let rowsOption = NSMenuItem(title: "Card Rows", action: nil, keyEquivalent: "")
        let rowsMenu = NSMenu()
        for (index, title) in ["One Row", "Two Rows", "Three Rows"].enumerated() {
            let option = menuItem(title, #selector(setIslandRows(_:)), "")
            option.tag = index + 1
            option.state = IslandModuleController.rows() == option.tag ? .on : .off
            rowsMenu.addItem(option)
        }
        rowsOption.submenu = rowsMenu
        options.addItem(rowsOption)
        let modeOption = NSMenuItem(title: "Display Mode", action: nil, keyEquivalent: "")
        let modeMenu = NSMenu()
        for mode in IslandDisplayMode.allCases {
            let option = menuItem(mode.rawValue, #selector(setIslandDisplayMode(_:)), "")
            option.state = mode == IslandDisplayMode.saved() ? .on : .off
            modeMenu.addItem(option)
        }
        modeOption.submenu = modeMenu
        options.addItem(modeOption)
        presentation.submenu = options
        menu.addItem(presentation)
        let quiet = menuItem("Stop Card Sounds", #selector(stopCardSound), "")
        menu.addItem(quiet)
        // Card music carries on when its card is out of sight, so there is always a way to stop it.
        let loops = SoundMixer.shared.$playing.combineLatest(RadioTuner.shared.$current, BeatBox.shared.$playing, RainSound.shared.$playing)
            .map { mixing, station, beat, rain in mixing || station != nil || beat || rain }
        soundWatch = loops.combineLatest(Metronome.shared.$playing, MusicBox.shared.$playing)
            .sink { [weak quiet] looping, ticking, tune in quiet?.isHidden = !looping && !ticking && !tune }
        menu.addItem(menuItem("Clipboard History…", #selector(showClipboardHistory), ""))
        menu.addItem(menuItem("Find a File…", #selector(findFile), "f"))
        let visibility = menuItem("Hide Modules", #selector(toggleModules), "")
        menu.addItem(visibility)
        visibilityItem = visibility
        let showInDock = menuItem("Show in Dock", #selector(toggleShowInDock(_:)), "")
        showInDock.state = NSApp.activationPolicy() == .regular ? .on : .off
        menu.addItem(showInDock)
        menu.addItem(.separator())
        menu.addItem(menuItem("Undo Last File Move", #selector(undoFileMove), ""))
        let removed = NSMenuItem(title: "Recently Removed", action: nil, keyEquivalent: "")
        removedMenu.delegate = self
        removed.submenu = removedMenu
        menu.addItem(removed)
        menu.addItem(menuItem("Export Layout…", #selector(exportLayout), ""))
        menu.addItem(menuItem("Restore Daily Backup…", #selector(recoverLayout), ""))
        menu.addItem(menuItem("Import Layout…", #selector(importLayout), ""))
        menu.addItem(.separator())
        menu.addItem(menuItem("Quit Desktop Modules", #selector(quit), "q"))
        item.menu = menu
        statusItem = item
    }

    private func menuItem(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func stopCardSound() {
        CardSound.stopAll()
    }

    @objc private func toggleShowInDock(_ sender: NSMenuItem) {
        let show = NSApp.activationPolicy() != .regular
        guard NSApp.setActivationPolicy(show ? .regular : .accessory) else { return }
        UserDefaults.standard.set(show, forKey: Self.showInDockKey)
        sender.state = show ? .on : .off
        if show { NSApp.activate() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !modulesVisible { toggleModules() }
        return false
    }

    private func newFrame(at index: Int) -> CGRect {
        let bounds = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1024, height: 768)
        let step = CGFloat(index % 6)
        return CGRect(x: bounds.minX + 30 + step * 24,
                      y: bounds.maxY - 250 - CGFloat(index % 3) * 224 - CGFloat(index / 3 % 4) * 22,
                      width: 290, height: 210)
    }

    private func adjustedFrame(_ frame: CGRect) -> CGRect {
        let screens = NSScreen.screens
        // Keep a saved position if its header is still reachable on any connected display.
        let header = CGRect(x: frame.minX + 8, y: frame.maxY - 40, width: 150, height: 32)
        if screens.contains(where: { $0.visibleFrame.contains(header) }) { return frame }
        guard let bounds = NSScreen.main?.visibleFrame else { return frame }
        let width = min(max(frame.width, 224), bounds.width)
        let height = min(max(frame.height, 160), bounds.height)
        return CGRect(x: min(max(frame.minX, bounds.minX), bounds.maxX - width),
                      y: min(max(frame.minY, bounds.minY), bounds.maxY - height),
                      width: width, height: height)
    }

    private func installPanel(_ saved: DesktopModule) {
        if saved.kind == .dynamicIsland {
            guard island == nil else { return }
            let controller = IslandModuleController(module: saved, clipboard: clipboard)
            controller.onChange = { [weak self] in self?.update($0) }
            controller.onDisplayChanged = { [weak self] display in self?.settingsNavigation.display = display }
            island = controller
            islandItem?.title = "Remove Dynamic Island"
            return
        }
        var module = saved
        module.frame = adjustedFrame(saved.frame)
        if let frame = saved.stack?.frame { module.stack?.frame = adjustedFrame(frame) }
        let controller = ModulePanelController(module: module)
        controller.onChange = { [weak self] in self?.update($0) }
        controller.onRename = { [weak controller, weak self] in
            guard let controller, let name = self?.askName(existingName: controller.name) else { return }
            controller.setName(name)
        }
        let id = module.id
        controller.onAddCards = { [weak self] in self?.chooseMoreCards(for: id) }
        controller.onUndoDrop = { [weak self] batch in self?.undoMoveBatch(batch) }
        controller.onDelete = { [weak self] in self?.deleteModule(id) }
        controller.onBringBack = { [weak self] in self?.bringBack($0) }
        controller.onLeaveKeyboard = { [weak self, weak controller] in self?.leaveKeyboardNavigation(controller) }
        controller.transferMenu = { [weak self] urls in self?.transferMenu(urls, from: id) }
        controller.savedThemesMenu = { [weak self] in self?.savedThemesMenu(for: id) }
        controller.onSaveTheme = { [weak self] background, noteColor in
            self?.saveTheme(background: background, noteColor: noteColor)
        }
        controller.addToStackMenu = { [weak self] in self?.stackMenu(for: id) }
        controller.onMoveTab = { [weak self] id, target in
            guard let self, ModuleStacks.move(id, to: target, in: &self.modules) else { return }
            self.syncStackWindows()
            self.save()
        }
        controller.onCollapseGroup = { [weak self] collapsed in
            guard let self, let group = modules.first(where: { $0.id == id })?.stack?.id else { return }
            for index in ModuleStacks.members(group,in:modules) {
                modules[index].collapsed = collapsed
                panels[modules[index].id]?.restorePlacement(modules[index])
            }
            syncStackWindows()
            save()
        }
        controller.onFullScreenChange = { [weak self] in self?.updateIslandVisibility() }
        controller.onSelectTab = { [weak self] in self?.selectStackTab($0) }
        controller.onDetachTab = { [weak self] in self?.detachStackTab(id) }
        controller.panel.onCycleStack = { [weak self] offset in
            guard let self, let target = ModuleStacks.adjacent(to: id, offset: offset, in: self.modules) else { return false }
            self.selectStackTab(target)
            return true
        }
        panels[id] = controller
    }

    private func update(_ updated: DesktopModule) {
        guard let index = modules.firstIndex(where: { $0.id == updated.id }) else { return }
        let previous = modules[index]
        var module = updated
        if previous.stack?.selected == false { module.stack = previous.stack }
        modules[index] = module
        if let group = module.stack {
            for member in ModuleStacks.members(group.id, in: modules) where member != index {
                modules[member].stack?.frame = group.frame
                modules[member].stack?.locked = group.locked
            }
        }
        let tabAppearanceChanged = module.stack != nil &&
            (module.background?.color != previous.background?.color || module.background?.theme != previous.background?.theme)
        if module.tabImage != previous.tabImage || module.tabSymbol != previous.tabSymbol || module.name != previous.name || module.stack?.locked != previous.stack?.locked || tabAppearanceChanged {
            syncStackWindows()
        }
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline:.now()+0.2,execute:work)
    }

    /// The Island gives way to a full-screen module as it does to a full-screen app.
    private func updateIslandVisibility() {
        guard let island else { return }
        let full = ModulePanelController.fullScreenModule?.panel.screen
        let covered = full != nil && full == island.screen && UserDefaults.standard.bool(forKey: "HideInFullscreen")
        island.setVisible(modulesVisible && !covered)
    }

    /// Brings the desktop's modules into view before adding or finding one.
    private func revealModules() {
        ModulePanelController.fullScreenModule?.leaveFullScreen(animated: false)
        if !modulesVisible { toggleModules() }
    }

    private func syncStackWindows() {
        updateIslandVisibility()
        for module in modules where !modulesVisible || module.stack?.selected == false {
            guard let controller = panels[module.id], controller.panel.isVisible else { continue }
            controller.closeAppearanceEditor()
            controller.panel.dismissQuickLook()
            controller.leaveFullScreen(animated: false)
            controller.suspendCards()
            controller.panel.orderOut(nil)
        }
        for module in modules {
            guard let controller = panels[module.id] else { continue }
            var stack = module.stack
            if let frame = stack?.frame { stack?.frame = adjustedFrame(frame) }
            let tabs = stack.map { stackTabs($0.id) } ?? []
            controller.configureStack(stack, tabs: tabs, soloFrame: adjustedFrame(module.frame))
            if modulesVisible, stack?.selected != false, !controller.panel.isVisible {
                controller.panel.orderFrontRegardless()
                controller.refreshCardVisibility()
            }
        }
    }

    private struct StackChoice { let host: UUID; let guest: UUID }

    private func stackMenu(for host: UUID) -> NSMenu {
        let menu = NSMenu()
        for guest in modules where guest.id != host && guest.stack == nil && guest.kind == nil {
            let item = menuItem(guest.name, #selector(attachStackTab(_:)), "")
            item.representedObject = StackChoice(host: host, guest: guest.id)
            menu.addItem(item)
        }
        return menu
    }

    @objc private func attachStackTab(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? StackChoice,
              ModuleStacks.attach(choice.guest, to: choice.host, in: &modules) else { return }
        syncStackWindows()
        panels[choice.guest]?.panel.makeKey()
        save()
    }

    private func stackTabs(_ id: UUID) -> [ModuleStackTab] {
        ModuleStacks.members(id, in: modules).map { index in
            let tab = modules[index]
            return ModuleStackTab(id: tab.id, name: tab.name, selected: tab.stack?.selected == true,
                                  color: tab.background?.color, theme: tab.background?.theme, symbol: tab.tabSymbol, image:tab.tabImage)
        }
    }

    private func selectStackTab(_ id: UUID) {
        guard let next = modules.firstIndex(where: { $0.id == id }),
              let group = modules[next].stack?.id,
              let current = modules.firstIndex(where: { $0.stack?.id == group && $0.stack?.selected == true }),
              ModuleStacks.select(id, in: &modules) else { return }
        if modulesVisible, let outgoing = panels[modules[current].id], outgoing.panel.isVisible,
           let incoming = panels[id] {
            // Reuse the on-screen frame, including placements at the edge of a display.
            var membership = modules[next].stack
            if modules[current].collapsed != true, !outgoing.isFullScreen { membership?.frame = outgoing.panel.frame }
            let tabs = stackTabs(group)
            incoming.configureStack(membership, tabs: tabs, soloFrame: adjustedFrame(modules[next].frame))
            if outgoing.isFullScreen { incoming.enterFullScreen(on: outgoing.panel.screen, replacing: outgoing) }
            incoming.presentTab(replacing: outgoing)
            outgoing.leaveFullScreen(animated: false)
            outgoing.configureStack(modules[current].stack, tabs: tabs, soloFrame: adjustedFrame(modules[current].frame))
        } else {
            syncStackWindows()
            panels[id]?.panel.makeKey()
        }
        save()
    }

    private func detachStackTab(_ id: UUID) {
        guard ModuleStacks.detach(id, in: &modules) else { return }
        syncStackWindows()
        panels[id]?.panel.makeKey()
        save()
    }

    private var pendingSave: DispatchWorkItem?
    private var lastCheckpoint = -1
    private var reopening = false
    private var displayKey = ""
    private var themeSync = ThemeSync()
    private var remembered: Bool { UserDefaults.standard.bool(forKey:"RememberDisplays") }
    private var displaySignature: String {
        let displays = NSScreen.screens.map { screen -> String in
            let r = screen.frame
            let device = screen.localizedName
            return "\(device)-\(Int(r.minX))-\(Int(r.minY))-\(Int(r.width))x\(Int(r.height))"
        }
        return "DisplayLayout." + displays.sorted().joined(separator:"|")
    }

    private func applyDesign() {
        let d = UserDefaults.standard
        let shared = d.bool(forKey:"SyncAppearance") ? ModuleTheme(rawValue:d.string(forKey:IslandTheme.key) ?? "") : nil
        let next = themeSync.update(shared)
        if let next { d.set(next.rawValue, forKey:"NewTheme") }
        for panel in panels.values { panel.refreshDesign(sync:next) }
        if remembered && displayKey.isEmpty { screensChanged(); save() }
        if !remembered { displayKey = "" }
    }

    @objc private func screensChanged() {
        guard remembered, !modules.isEmpty else { return }
        let key = displaySignature
        guard key != displayKey else { return }
        displayKey = key
        if let data = UserDefaults.standard.data(forKey:key),
           let saved = try? JSONDecoder().decode([WorkspacePlacement].self,from:data) {
            applyWorkspace(saved, reveal:false)
        } else {
            syncStackWindows()
        }
    }

    private var appRules: [String:String] {
        get { UserDefaults.standard.dictionary(forKey:"WorkspaceApplications") as? [String:String] ?? [:] }
        set { UserDefaults.standard.set(newValue,forKey:"WorkspaceApplications") }
    }

    @objc private func bindWorkspace(_ sender:NSMenuItem) {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.application]
        picker.directoryURL = URL(fileURLWithPath:"/Applications")
        picker.prompt = "Assign Workspace"
        guard picker.runModal() == .OK, let url = picker.url,
              let id = Bundle(url:url)?.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return }
        appRules[id] = sender.title
        rebuildWorkspaces()
    }

    @objc private func unbindWorkspace(_ sender:NSMenuItem) {
        if let id = sender.representedObject as? String { appRules.removeValue(forKey:id) }
        rebuildWorkspaces()
    }

    @objc private func frontAppChanged(_ notification:Notification) {
        guard modulesVisible, NSApp.modalWindow == nil, !FileMoveHistory.shared.isMoving,
              let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let id = app.bundleIdentifier, let name = appRules[id], let layout = workspaces[name] else { return }
        applyWorkspace(layout,reveal:false)
    }

    @objc private func recoverLayout() {
        let picker = NSOpenPanel()
        picker.directoryURL = storage.recoveryDirectory
        picker.allowedContentTypes = [.json]
        picker.prompt = "Review Backup"
        guard picker.runModal() == .OK, let url = picker.url else { return }
        importLayoutFile(url)
    }

    private let workspacesMenu = NSMenu()
    private var workspaces: [String:[WorkspacePlacement]] {
        get {
            guard let data = UserDefaults.standard.data(forKey:"WorkspaceLayouts") else { return [:] }
            return (try? JSONDecoder().decode([String:[WorkspacePlacement]].self,from:data)) ?? [:]
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { UserDefaults.standard.set(data,forKey:"WorkspaceLayouts") }
            rebuildWorkspaces()
        }
    }
    private func rebuildWorkspaces() {
        workspacesMenu.removeAllItems()
        workspacesMenu.addItem(menuItem("Save Current Layout…",#selector(saveWorkspace),""))
        let remove = NSMenu()
        let assign = NSMenu()
        for name in workspaces.keys.sorted() {
            workspacesMenu.addItem(menuItem(name,#selector(loadWorkspace(_:)),""))
            assign.addItem(menuItem(name,#selector(bindWorkspace(_:)),""))
            remove.addItem(menuItem(name,#selector(removeWorkspace(_:)),""))
        }
        if !remove.items.isEmpty {
            let link = NSMenuItem(title:"Assign Workspace to App…",action:nil,keyEquivalent:"")
            link.submenu = assign
            workspacesMenu.addItem(link)
            for (id,name) in appRules.sorted(by:{ $0.key < $1.key }) {
                let unlink = menuItem("Unlink " + id + " · " + name,#selector(unbindWorkspace(_:)),"")
                unlink.representedObject = id
                workspacesMenu.addItem(unlink)
            }
            let item = NSMenuItem(title:"Delete Workspace",action:nil,keyEquivalent:"")
            item.submenu = remove
            workspacesMenu.addItem(item)
        }
    }
    @objc private func saveWorkspace() {
        guard let name = askName(title:"Save Workspace",placeholder:"Workspace name") else { return }
        if workspaces[name] != nil && !confirmWorkspace("Replace “\(name)”?") { return }
        workspaces[name] = modules.filter { $0.kind == nil }.map(WorkspacePlacement.init)
    }
    private func confirmWorkspace(_ title:String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle:"Cancel")
        alert.addButton(withTitle:"Continue")
        return alert.runModal() == .alertSecondButtonReturn
    }
    @objc private func removeWorkspace(_ item:NSMenuItem) {
        if confirmWorkspace("Delete layout “\(item.title)”?") { appRules = appRules.filter { $0.value != item.title }; workspaces.removeValue(forKey:item.title) }
    }
    @objc private func loadWorkspace(_ item:NSMenuItem) {
        guard let saved = workspaces[item.title], !FileMoveHistory.shared.isMoving else { return }
        applyWorkspace(saved,reveal:true)
    }
    private func applyWorkspace(_ saved:[WorkspacePlacement],reveal:Bool) {
        for i in modules.indices {
            guard let place = saved.first(where:{ $0.id == modules[i].id }) else { continue }
            modules[i].frame = adjustedFrame(place.frame)
            modules[i].stack = place.stack
            modules[i].collapsed = place.collapsed
        }
        ModuleStacks.normalize(&modules)
        for module in modules { panels[module.id]?.restorePlacement(module) }
        if reveal && !modulesVisible { toggleModules() } else { syncStackWindows() }
        save()
    }

    // Settings change without a layout save, so the backup can't wait for one.
    @objc nonisolated private func dayChanged() {
        Task { @MainActor [weak self] in
            self?.saveDailyBackup()
            RecentlyRemoved.shared.prune()
        }
    }

    private func saveDailyBackup() {
        let today = Int(Date().timeIntervalSince1970 / 86400)
        guard today != lastCheckpoint else { return }
        do {
            try storage.checkpoint(settings: BackupSettings().capture(), themes: themes)
            lastCheckpoint = today
        } catch { NSLog("Could not save daily layout backup: %@",error.localizedDescription) }
    }

    private func save() {
        pendingSave?.cancel()
        pendingSave = nil
        // An imported layout is waiting on disk for the app to reopen.
        guard !reopening else { return }
        saveDailyBackup()
        if remembered, !displayKey.isEmpty, displayKey == displaySignature,
           let data = try? JSONEncoder().encode(modules.filter { $0.kind == nil }.map(WorkspacePlacement.init)) {
            UserDefaults.standard.set(data,forKey:displayKey)
        }
        do {
            try storage.save(modules)
            writeErrorReported = false
        } catch {
            guard !writeErrorReported else { return }
            writeErrorReported = true
            DispatchQueue.main.async {
                let alert = NSAlert(error: error)
                alert.messageText = "Desktop Modules couldn’t save your layout"
                NSApp.activate()
                alert.runModal()
            }
        }
    }

    private func askName(existingName: String? = nil, title: String? = nil, placeholder: String = "Module name") -> String? {
        let alert = NSAlert()
        alert.messageText = title ?? (existingName == nil ? "New Desktop Module" : "Rename Module")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = existingName ?? ""
        field.placeholderString = placeholder
        alert.accessoryView = field
        alert.addButton(withTitle: title == nil ? (existingName == nil ? "Create" : "Rename") : "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    @objc private func createModule() {
        guard let name = askName() else { return }
        revealModules()
        let count = panels.count
        let defaults = UserDefaults.standard
        let module = DesktopModule(name: name, frame: newFrame(at: count), color: count % moduleColors.count,
                                   linkOnFirstDrop: !defaults.bool(forKey: "NewShortcuts"),
                                   usesListView: defaults.bool(forKey: "NewList"),
                                   positionLocked: defaults.bool(forKey: "NewLocked"))
        createPanel(module, defaults: defaults)
    }

    @objc private func chooseCards() {
        cardPicker.show(.create) { [weak self] choice in
            switch choice {
            case .cards(let cards): self?.createCardModule(name: cards.count == 1 ? cards[0].rawValue : "Cards", cards: cards)
            case .set(let set): self?.add(set)
            case .empty:
                if let name = self?.askName(title: "New Card Module") { self?.createCardModule(name: name, cards: []) }
            }
        }
    }

    private func chooseMoreCards(for id: UUID) {
        guard let module = modules.first(where: { $0.id == id }) else { return }
        cardPicker.show(.add(to: module.name, has: module.cardSidebar?.cards ?? [])) { [weak self] choice in
            if case .cards(let cards) = choice { self?.panels[id]?.addCards(cards) }
        }
    }

    private func createCardModule(name: String, cards: [ModuleCard]) {
        revealModules()
        let defaults = UserDefaults.standard
        let count = panels.count
        var module = DesktopModule.cardPanel(name: name, frame: freeFrame(for: ModulePlacement.size(cards: cards.count, scale: Readability.shared.cardScale)),
                                             color: count % moduleColors.count)
        cards.forEach { module.cardSidebar?.insert($0) }
        module.positionLocked = defaults.bool(forKey: "NewLocked")
        createPanel(module, defaults: defaults)
    }

    private func add(_ set: CardSet) {
        revealModules()
        let defaults = UserDefaults.standard
        // A stack is taller by its row of tabs, so leave room for it.
        var size = set.size(scale: Readability.shared.cardScale)
        let tabs: CGFloat = set.tabs.count > 1 ? ModuleStacks.tabHeight : 0
        size.height += tabs
        var frame = freeFrame(for: size)
        frame.size.height -= tabs
        let made = set.modules(in: frame, color: panels.count % moduleColors.count, locked: defaults.bool(forKey: "NewLocked"))
        createPanels(made, defaults: defaults)
        guard let panel = panels[made[0].id]?.panel else { return }
        let ids = made.map(\.id)
        // Below the new module, or over its lower edge at the bottom of the display.
        let floor: CGFloat = panel.screen?.visibleFrame.minY ?? panel.frame.minY
        let strip = CGRect(x: panel.frame.minX, y: max(floor + 6, panel.frame.minY - 52), width: panel.frame.width, height: 44)
        undoNotice?.close()
        undoNotice = UndoNotice(message: "\(set.name) added. Nothing else moved.", maxWidth: 360, frame: strip,
                                level: panel.level, behavior: panel.collectionBehavior,
                                undo: { [weak self] in self?.takeBack(ids) },
                                closed: { [weak self] in self?.undoNotice = nil })
    }

    /// Room that no module covers, starting with the main display.
    private func freeFrame(for size: CGSize) -> CGRect {
        let main = NSScreen.main
        let screens = [main].compactMap { $0 } + NSScreen.screens.filter { $0 != main }
        var taken: [CGRect] = modules.filter { $0.kind == nil }.map { $0.stack?.frame ?? $0.frame }
        // A module may be on show somewhere other than its saved place, for example after a display is unplugged.
        taken += panels.values.filter(\.panel.isVisible).map(\.panel.frame)
        // The Island rests just below the menu bar.
        return ModulePlacement.frame(for: size, in: screens.map(\.visibleFrame), top: island == nil ? 30 : 60, avoiding: taken)
            ?? newFrame(at: panels.count)
    }

    private func createPanel(_ saved: DesktopModule, defaults: UserDefaults) { createPanels([saved], defaults: defaults) }

    private func createPanels(_ saved: [DesktopModule], defaults: UserDefaults) {
        let theme = ModuleTheme(rawValue: defaults.string(forKey: "NewTheme") ?? "")
        for var module in saved {
            if let theme {
                var background = ModuleBackground()
                background.applyTheme(theme)
                module.background = background
            }
            modules.append(module)
            installPanel(module)
        }
        syncStackWindows()
        save()
    }

    /// Undoes adding modules a moment ago.
    private func takeBack(_ ids: [UUID]) {
        for id in ids { closePanel(id) }
        ModuleStacks.normalize(&modules)
        syncStackWindows()
        save()
    }

    private func closePanel(_ id: UUID) {
        guard let controller = panels.removeValue(forKey: id) else { return }
        controller.closeAppearanceEditor()
        controller.closeNotes()
        controller.panel.close()
        modules.removeAll { $0.id == id }
    }

    @objc private func toggleIslandHover(_ sender: NSMenuItem) {
        let enabled = sender.state != .on
        UserDefaults.standard.set(enabled, forKey: IslandModuleController.hoverPreference)
        sender.state = enabled ? .on : .off
        island?.hoverPreferenceChanged()
    }

    @objc private func setIslandRows(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.tag, forKey: IslandModuleController.rowPreference)
        for item in sender.menu?.items ?? [] { item.state = item == sender ? .on : .off }
        island?.rowPreferenceChanged()
    }

    @objc private func setIslandDisplayMode(_ sender: NSMenuItem) {
        guard let mode = IslandDisplayMode(rawValue: sender.title) else { return }
        UserDefaults.standard.set(mode.rawValue, forKey: IslandDisplayMode.key)
        for item in sender.menu?.items ?? [] { item.state = item == sender ? .on : .off }
        island?.appearancePreferenceChanged()
    }

    @objc private func showClipboardHistory() {
        if island == nil { toggleIslandModule() }
        if !modulesVisible { toggleModules() }
        island?.showClipboard()
    }

    @objc private func toggleIslandModule() {
        if let island {
            island.close()
            clipboard.setEnabled(false)
            self.island = nil
            modules.removeAll { $0.kind == .dynamicIsland }
            islandItem?.title = "Add Dynamic Island"
        } else {
            if !modulesVisible { toggleModules() }
            let module = DesktopModule.dynamicIsland()
            modules.append(module)
            installPanel(module)
            island?.setVisible(true)
        }
        save()
    }

    @objc private func toggleModules() {
        undoNotice?.close()
        modulesVisible.toggle()
        visibilityItem?.title = modulesVisible ? "Hide Modules" : "Show Modules"
        refreshLinkedFolders()
        syncStackWindows()
    }

    private func deleteModule(_ id: UUID) {
        guard let controller = panels[id] else { return }
        let alert = NSAlert()
        alert.messageText = "Remove “\(controller.name)”?"
        let pad = modules.first { $0.id == id }?.scratchpad
        alert.informativeText = (pad?.note.text.isEmpty == false || pad?.otherNotes?.isEmpty == false
            ? "This also removes all notes in the module’s scratchpad."
            : "This removes the module from the desktop.")
            + " For 30 days, you can bring it back from Recently Removed in the menu bar."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Remove")
        alert.buttons[1].hasDestructiveAction = true
        NSApp.activate()
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        // Closing its editors may save a last change, so do that before keeping a copy.
        controller.closeAppearanceEditor()
        controller.closeNotes()
        let panel = controller.panel
        if let module = modules.first(where: { $0.id == id }) {
            let mates = module.stack.map { stack in modules.filter { $0.stack?.id == stack.id && $0.id != id }.map(\.id) }
            let item = RemovedItem(removed: Date(), module: module, stackmates: mates)
            RecentlyRemoved.shared.add(item)
            undoNotice?.close()
            undoNotice = UndoNotice(item: item.id, message: "Removed “\(module.name)”", frame: panel.frame, level: panel.level, behavior: panel.collectionBehavior,
                                    undo: { [weak self] in self?.bringBack(item.id) },
                                    closed: { [weak self] in self?.undoNotice = nil })
        }
        takeBack([id])
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === removedMenu else { return }
        RecentlyRemoved.shared.prune()
        menu.removeAllItems()
        for removed in RecentlyRemoved.shared.items {
            let item = menuItem(removed.title, #selector(bringBackItem(_:)), "")
            if #available(macOS 14.4, *) { item.subtitle = removed.detail } else { item.toolTip = removed.detail }
            item.representedObject = removed.id
            menu.addItem(item)
        }
        if menu.items.isEmpty {
            menu.addItem(NSMenuItem(title: "Nothing to bring back", action: nil, keyEquivalent: ""))
        } else {
            menu.addItem(.separator())
            menu.addItem(menuItem("Clear List", #selector(clearRemoved), ""))
        }
    }

    @objc private func bringBackItem(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { bringBack(id) }
    }

    @objc private func clearRemoved() {
        undoNotice?.close()
        RecentlyRemoved.shared.clear()
    }

    private func bringBack(_ id: UUID) {
        guard let item = RecentlyRemoved.shared.take(id) else { return }
        if undoNotice?.item == id { undoNotice?.close() }
        if let note = item.islandNote { IslandNotes.bringBack(note); return }
        revealModules()
        if let note = item.moduleNote, let owner = panels[note.owner] {
            selectStackTab(note.owner)
            owner.bringBackNote(note.note)
            return
        }
        var module: DesktopModule
        if let removed = item.module {
            module = removed
            // An imported layout may already hold this module.
            if modules.contains(where: { $0.id == module.id }) { module.id = UUID() }
        } else if let note = item.moduleNote {
            // Its module has gone, so the note gets one of its own.
            var pad = ModuleScratchpad()
            pad.isOpen = true
            pad.note = note.note
            module = DesktopModule(name: note.ownerName, frame: newFrame(at: panels.count), color: panels.count % moduleColors.count,
                                   linkOnFirstDrop: true, scratchpad: pad)
        } else { return }
        ModuleStacks.bringBack(module, stackmates: item.stackmates ?? [], in: &modules)
        guard let placed = modules.last else { return }
        installPanel(placed)
        syncStackWindows()
        save()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(importLayout) { return !FileMoveHistory.shared.isMoving }
        return menuItem.action != #selector(undoFileMove) || FileMoveHistory.shared.canUndo
    }

    private struct Transfer {
        let from: UUID
        let to: UUID
        let urls: [URL]
    }

    private func transferMenu(_ urls: [URL], from id: UUID) -> NSMenu {
        let menu = NSMenu()
        let sourceFolder = modules.first { $0.id == id }?.linkedFolder?.url
        for target in modules where target.id != id && target.acceptsFileContent {
            if let sourceFolder, target.linkedFolder?.url == sourceFolder { continue }
            let title = target.linkedFolder == nil
                ? (sourceFolder == nil ? "Move shortcuts to \(target.name)" : "Add shortcuts to \(target.name)")
                : "Move files to \(target.name)"
            let item = menuItem(title, #selector(transferFiles(_:)), "")
            item.representedObject = Transfer(from: id, to: target.id, urls: urls)
            menu.addItem(item)
        }
        return menu
    }

    @objc private func transferFiles(_ sender: NSMenuItem) {
        guard let transfer = sender.representedObject as? Transfer, !FileMoveHistory.shared.isMoving,
              let source = modules.first(where: { $0.id == transfer.from }),
              let target = modules.first(where: { $0.id == transfer.to }),
              source.acceptsFileContent, target.acceptsFileContent else { return }
        let shortcuts = source.shortcutPaths()
        if let folder = target.linkedFolder {
            FileMoveHistory.shared.move(transfer.urls, into: folder) { [weak self] error, failures, moved, batch in
                self?.panels[target.id]?.showMoveNotice(count: moved.count, destination: folder.url, batch: batch)
                self?.removeTransferredShortcuts(moved, from: source.id, recorded: shortcuts)
                self?.refreshLinkedFolders()
                let details = ([error].compactMap { $0 } + failures).joined(separator: "\n")
                if !details.isEmpty { self?.showError("Some items couldn’t be moved", details) }
            }
        } else {
            panels[target.id]?.receiveShortcuts(transfer.urls)
            removeTransferredShortcuts(transfer.urls, from: source.id, recorded: shortcuts)
        }
    }

    private func removeTransferredShortcuts(_ urls: [URL], from id: UUID, recorded: [UUID: String]) {
        guard !urls.isEmpty, let source = modules.first(where: { $0.id == id }), source.linkedFolder == nil else { return }
        panels[id]?.replaceShortcuts(source.files(removing: urls, recorded: recorded))
    }

    private func saveTheme(background: ModuleBackground?, noteColor: ModuleBackground.Color?) {
        guard let name = askName(title: "Save as Theme", placeholder: "Theme name") else { return }
        guard !themes.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            showError("That theme name is already in use", "Choose another name.")
            return
        }
        let updated = themes + [SavedModuleTheme(name: name, background: background, noteColor: noteColor)]
        do { try storeThemes(updated) }
        catch { showError("Couldn’t save theme", error.localizedDescription) }
    }

    private func storeThemes(_ updated: [SavedModuleTheme]) throws {
        try FileManager.default.createDirectory(at: themeFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(updated).write(to: themeFile, options: .atomic)
        themes = updated
    }

    private struct ThemeChoice {
        let module: UUID
        let theme: SavedModuleTheme
    }

    private func savedThemesMenu(for id: UUID) -> NSMenu {
        let menu = NSMenu()
        for theme in themes.sorted(by: { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) {
            let item = menuItem(theme.name, #selector(applySavedTheme(_:)), "")
            item.representedObject = ThemeChoice(module: id, theme: theme)
            menu.addItem(item)
        }
        return menu
    }

    @objc private func applySavedTheme(_ sender: NSMenuItem) {
        if let choice = sender.representedObject as? ThemeChoice {
            panels[choice.module]?.applySavedTheme(choice.theme)
        }
    }

    @objc private func findFile() {
        let sources = modules.filter(\.acceptsFileContent).map {
            ModuleSearch.Source(moduleID: $0.id, module: $0.name, folder: $0.linkedFolder?.url,
                                shortcuts: $0.linkedFolder == nil ? $0.files.map(\.url) : [],
                                tint: $0.background?.selectionAccent ?? .secondaryLabelColor)
        }
        finder.present(sources)
    }

    private func openFound(_ result: ModuleSearch.Result) {
        if !NSWorkspace.shared.open(result.url) {
            showError("Couldn’t open “\(result.url.lastPathComponent)”", result.url.path)
        }
    }

    private func showInModule(_ result: ModuleSearch.Result) {
        revealModules()
        selectStackTab(result.moduleID)
        panels[result.moduleID]?.showSearchResult(result)
    }

    @objc private func exportLayout() {
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.json]
        picker.nameFieldStringValue = "Desktop Modules Layout.json"
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do { try writeBackup(to: url) }
        catch { showError("Couldn’t export layout", error.localizedDescription) }
    }

    private func writeBackup(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let backup = try LayoutBackup(modules: modules, settings: BackupSettings().capture(), themes: themes)
        try encoder.encode(backup).write(to: url, options: .atomic)
    }

    @objc private func importLayout() {
        guard !FileMoveHistory.shared.isMoving else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        importLayoutFile(url)
    }

    private func importLayoutFile(_ url:URL) {
        guard !FileMoveHistory.shared.isMoving else { return }
        do {
            let backup = try JSONDecoder().decode(LayoutBackup.self, from: Data(contentsOf: url))
            var restored = try backup.restored()
            let settings: [String: Any]? = try backup.restoredSettings()
            ModuleStacks.normalize(&restored)
            let alert = NSAlert()
            alert.messageText = "Replace the current layout?"
            alert.informativeText = settings == nil
                ? "Desktop Modules will save a recovery copy of the current modules and scratchpads before importing."
                : "This also replaces your workspaces, Island and card settings, radio stations, rubber stamps, Island notes and saved themes. Desktop Modules will save a recovery copy of everything first, then reopen."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Import Layout")
            guard alert.runModal() == .alertSecondButtonReturn, !FileMoveHistory.shared.isMoving else { return }
            try FileManager.default.createDirectory(at: storage.file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try writeBackup(to: storage.file.deletingLastPathComponent().appendingPathComponent("Layout before import \(UUID().uuidString).json"))
            if let saved = backup.themes { try storeThemes(saved) }
            try storage.save(restored)
            if let settings {
                BackupSettings().restore(settings)
                reopen()
                return
            }
            let oldPanels = Array(panels.values)
            panels.removeAll()
            for panel in oldPanels {
                panel.onChange = nil
                panel.closeAppearanceEditor()
                panel.closeNotes()
                panel.panel.close()
            }
            island?.close()
            island = nil
            islandItem?.title = "Add Dynamic Island"
            modules = restored
            for module in modules { installPanel(module) }
            syncStackWindows()
        } catch { showError("Couldn’t import this layout", error.localizedDescription) }
    }

    /// Starts again, because cards read their settings once and would save the old ones over an import.
    private func reopen() {
        reopening = true
        let opener = Process()
        opener.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Waits for this copy to quit, so two never share the layout or the Island's shortcut.
        opener.arguments = ["-c", "while kill -0 \"$0\" 2>/dev/null; do sleep 0.1; done; exec /usr/bin/open \"$1\"",
                            String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        do { try opener.run() }
        catch { showError("Your layout was imported", "Open Desktop Modules again to finish.") }
        NSApp.terminate(nil)
    }

    private func showError(_ message: String, _ details: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = details
        NSApp.activate()
        alert.runModal()
    }

    @objc private func undoFileMove() { undoMoveBatch(nil) }

    private func undoMoveBatch(_ batch: UUID?) {
        FileMoveHistory.shared.undo(batch: batch) { [weak self] failures in
            self?.refreshLinkedFolders()
            guard !failures.isEmpty else { return }
            let alert = NSAlert()
            alert.messageText = "Some items couldn’t be returned"
            alert.informativeText = failures.joined(separator: "\n")
            NSApp.activate()
            alert.runModal()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

try MainActor.assumeIsolated {
    if CommandLine.arguments.contains("--self-test") {
        try runSelfTest()
    } else if CommandLine.arguments.contains("--card-panel-ui-test") {
        _ = NSApplication.shared
        // The checks measure the usual text size, whatever is chosen in Settings.
        Readability.shared.preview(larger: false, strong: false)
        let module = DesktopModule.cardPanel(name: "Test Cards", frame: CGRect(x: 100, y: 100, width: 244, height: 210),
                                             color: 0, initialCard: .calculator)
        let controller = ModulePanelController(module: module)
        controller.checkStandaloneCardLayout()
        controller.checkShortCardList()
        PhotoHoverArea.TrackingView.checkHiddenWindow()
        ModuleCardsHost.checkCassetteHover()
        ModuleCardsHost.checkBrowserSize()
        GlimmerBayCard.checkPointerLeaves()
        controller.checkFullScreen()
        controller.checkReadability()
        controller.panel.close()
        let files = ModulePanelController(module: DesktopModule(name: "Test Files", frame: CGRect(x: 100, y: 100, width: 720, height: 360),
                                                                color: 0, files: []))
        files.checkScratchpadSnap()
        files.checkFullScreen()
        try files.checkLinkedFolderReading()
        files.checkSearchReveal()
        files.checkReadability()
        files.panel.close()
        try FileFinder.check()
        PreviewUpdateChecker.checkQuitDuringNotice()
        print("Passed standalone card panel layout, visibility, sidebar width, full-screen, linked folder, file finder, text size, keyboard and update notice checks.")
    } else {
        let application = NSApplication.shared
        let delegate = DesktopModulesApp()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}
