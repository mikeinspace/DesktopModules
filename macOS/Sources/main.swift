import AppKit
import UniformTypeIdentifiers

final class DesktopModulesApp: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private static let showInDockKey = "ShowInDock"
    private let storage = ModuleStorage()
    private var modules: [DesktopModule] = []
    private var panels: [UUID: ModulePanelController] = [:]
    private var statusItem: NSStatusItem?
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
        appMenu.addItem(menuItem("Quit Desktop Modules", #selector(quit), "q"))
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)
        NSApp.mainMenu = mainMenu

        let preferences = UserDefaults.standard
        preferences.register(defaults: [Self.showInDockKey: true])
        let showInDock = preferences.bool(forKey: Self.showInDockKey)
        NSApp.setActivationPolicy(showInDock ? .regular : .accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()
        do { themes = try JSONDecoder().decode([SavedModuleTheme].self, from: Data(contentsOf: themeFile)) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile {}
        catch { showError("Couldn’t load saved themes", error.localizedDescription) }
        do {
            if let saved = try storage.load() {
                modules = saved
            } else {
                modules = [
                    DesktopModule(name: "Projects", frame: newFrame(at: 0), color: 0, linkOnFirstDrop: true),
                    DesktopModule(name: "Reference", frame: newFrame(at: 1), color: 1, linkOnFirstDrop: true)
                ]
                save()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Desktop Modules couldn’t load your layout"
            NSApp.activate()
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        ModuleStacks.normalize(&modules)
        for module in modules { installPanel(module) }
        syncStackWindows()
        folderRefreshTimer = Timer.scheduledTimer(timeInterval: 2, target: self,
                                                  selector: #selector(refreshLinkedFolders), userInfo: nil, repeats: true)
    }

    @objc private func refreshLinkedFolders() {
        guard modulesVisible else { return }
        for controller in panels.values { controller.refreshFolder() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        folderRefreshTimer?.invalidate()
    }

    private func configureMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.2x2.fill",
                                      accessibilityDescription: "Desktop Modules")
        item.button?.toolTip = "Desktop Modules"
        let menu = NSMenu()
        let header = NSMenuItem(title: "Desktop Modules", action: nil, keyEquivalent: "")
        menu.addItem(header)
        menu.addItem(.separator())
        menu.addItem(menuItem("New Module…", #selector(createModule), "n"))
        menu.addItem(menuItem("Find a File…", #selector(findFile), "f"))
        let visibility = menuItem("Hide Modules", #selector(toggleModules), "")
        menu.addItem(visibility)
        visibilityItem = visibility
        let showInDock = menuItem("Show in Dock", #selector(toggleShowInDock(_:)), "")
        showInDock.state = NSApp.activationPolicy() == .regular ? .on : .off
        menu.addItem(showInDock)
        menu.addItem(.separator())
        menu.addItem(menuItem("Undo Last File Move", #selector(undoFileMove), ""))
        menu.addItem(menuItem("Export Layout…", #selector(exportLayout), ""))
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
        controller.onUndoDrop = { [weak self] batch in self?.undoMoveBatch(batch) }
        controller.onDelete = { [weak self] in self?.deleteModule(id) }
        controller.transferMenu = { [weak self] urls in self?.transferMenu(urls, from: id) }
        controller.savedThemesMenu = { [weak self] in self?.savedThemesMenu(for: id) }
        controller.onSaveTheme = { [weak self] background, noteColor in
            self?.saveTheme(background: background, noteColor: noteColor)
        }
        controller.addToStackMenu = { [weak self] in self?.stackMenu(for: id) }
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
        if module.name != previous.name || module.stack?.locked != previous.stack?.locked || tabAppearanceChanged {
            syncStackWindows()
        }
        save()
    }

    private func syncStackWindows() {
        for module in modules where !modulesVisible || module.stack?.selected == false {
            guard let controller = panels[module.id], controller.panel.isVisible else { continue }
            controller.closeAppearanceEditor()
            controller.panel.dismissQuickLook()
            controller.panel.orderOut(nil)
        }
        for module in modules {
            guard let controller = panels[module.id] else { continue }
            var stack = module.stack
            if let frame = stack?.frame { stack?.frame = adjustedFrame(frame) }
            let tabs: [ModuleStackTab] = stack.map { membership in
                ModuleStacks.members(membership.id, in: modules).map { index in
                    let tab = modules[index]
                    return ModuleStackTab(id: tab.id, name: tab.name, selected: tab.stack?.selected == true,
                                          color: tab.background?.color, theme: tab.background?.theme)
                }
            } ?? []
            controller.configureStack(stack, tabs: tabs, soloFrame: adjustedFrame(module.frame))
            if modulesVisible, stack?.selected != false, !controller.panel.isVisible {
                controller.panel.orderFrontRegardless()
            }
        }
    }

    private struct StackChoice { let host: UUID; let guest: UUID }

    private func stackMenu(for host: UUID) -> NSMenu {
        let menu = NSMenu()
        for guest in modules where guest.id != host && guest.stack == nil {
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

    private func selectStackTab(_ id: UUID) {
        guard ModuleStacks.select(id, in: &modules) else { return }
        syncStackWindows()
        panels[id]?.panel.makeKey()
        save()
    }

    private func detachStackTab(_ id: UUID) {
        guard ModuleStacks.detach(id, in: &modules) else { return }
        syncStackWindows()
        panels[id]?.panel.makeKey()
        save()
    }

    private func save() {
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
        if !modulesVisible { toggleModules() }
        let module = DesktopModule(name: name, frame: newFrame(at: modules.count),
                                   color: modules.count % moduleColors.count, linkOnFirstDrop: true)
        modules.append(module)
        installPanel(module)
        syncStackWindows()
        save()
    }

    @objc private func toggleModules() {
        modulesVisible.toggle()
        visibilityItem?.title = modulesVisible ? "Hide Modules" : "Show Modules"
        refreshLinkedFolders()
        syncStackWindows()
    }

    private func deleteModule(_ id: UUID) {
        guard let controller = panels[id] else { return }
        let alert = NSAlert()
        alert.messageText = "Remove “\(controller.name)”?"
        let note = modules.first { $0.id == id }?.scratchpad?.note.text
        alert.informativeText = note?.isEmpty == false
            ? "This also removes the module’s scratchpad."
            : "This removes the module from the desktop."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Remove")
        alert.buttons[1].hasDestructiveAction = true
        NSApp.activate()
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        controller.closeAppearanceEditor()
        controller.panel.close()
        panels.removeValue(forKey: id)
        modules.removeAll { $0.id == id }
        ModuleStacks.normalize(&modules)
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
        for target in modules where target.id != id {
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
              let target = modules.first(where: { $0.id == transfer.to }) else { return }
        if let folder = target.linkedFolder {
            FileMoveHistory.shared.move(transfer.urls, into: folder) { [weak self] error, failures, moved, batch in
                self?.panels[target.id]?.showMoveNotice(count: moved.count, destination: folder.url, batch: batch)
                self?.removeTransferredShortcuts(moved, from: source.id)
                self?.refreshLinkedFolders()
                let details = ([error].compactMap { $0 } + failures).joined(separator: "\n")
                if !details.isEmpty { self?.showError("Some items couldn’t be moved", details) }
            }
        } else {
            panels[target.id]?.receiveShortcuts(transfer.urls)
            removeTransferredShortcuts(transfer.urls, from: source.id)
        }
    }

    private func removeTransferredShortcuts(_ urls: [URL], from id: UUID) {
        guard !urls.isEmpty, let source = modules.first(where: { $0.id == id }), source.linkedFolder == nil else { return }
        let paths = Set(urls.map(\.path))
        panels[id]?.replaceShortcuts(source.files.filter { !paths.contains($0.path) && !paths.contains($0.url.path) })
    }

    private func saveTheme(background: ModuleBackground?, noteColor: ModuleBackground.Color?) {
        guard let name = askName(title: "Save as Theme", placeholder: "Theme name") else { return }
        guard !themes.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            showError("That theme name is already in use", "Choose another name.")
            return
        }
        let updated = themes + [SavedModuleTheme(name: name, background: background, noteColor: noteColor)]
        do {
            try FileManager.default.createDirectory(at: themeFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(updated).write(to: themeFile, options: .atomic)
            themes = updated
        } catch { showError("Couldn’t save theme", error.localizedDescription) }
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
        let sources = modules.map {
            ModuleSearch.Source(moduleID: $0.id, module: $0.name, folder: $0.linkedFolder?.url,
                                shortcuts: $0.linkedFolder == nil ? $0.files.map(\.url) : [])
        }
        guard let result = ModuleSearch(sources: sources).pick() else { return }
        if !modulesVisible { toggleModules() }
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
        try encoder.encode(LayoutBackup(modules: modules)).write(to: url, options: .atomic)
    }

    @objc private func importLayout() {
        guard !FileMoveHistory.shared.isMoving else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.json]
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let backup = try JSONDecoder().decode(LayoutBackup.self, from: Data(contentsOf: url))
            var restored = try backup.restored()
            ModuleStacks.normalize(&restored)
            let alert = NSAlert()
            alert.messageText = "Replace the current layout?"
            alert.informativeText = "Desktop Modules will save a recovery copy of the current modules and scratchpads before importing."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Import Layout")
            guard alert.runModal() == .alertSecondButtonReturn, !FileMoveHistory.shared.isMoving else { return }
            try FileManager.default.createDirectory(at: storage.file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try writeBackup(to: storage.file.deletingLastPathComponent().appendingPathComponent("Layout before import \(UUID().uuidString).json"))
            try storage.save(restored)
            let oldPanels = Array(panels.values)
            panels.removeAll()
            for panel in oldPanels {
                panel.onChange = nil
                panel.closeAppearanceEditor()
                panel.panel.close()
            }
            modules = restored
            for module in modules { installPanel(module) }
            syncStackWindows()
        } catch { showError("Couldn’t import this layout", error.localizedDescription) }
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

if CommandLine.arguments.contains("--self-test") {
    try runSelfTest()
} else {
    let application = NSApplication.shared
    let delegate = DesktopModulesApp()
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
}
