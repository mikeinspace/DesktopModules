import AppKit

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

    func applicationWillFinishLaunching(_ notification: Notification) {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Desktop Modules")
        appMenu.addItem(menuItem("Quit Desktop Modules", #selector(quit), "q"))
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)
        NSApp.mainMenu = mainMenu

        let showInDock = UserDefaults.standard.bool(forKey: Self.showInDockKey)
        NSApp.setActivationPolicy(showInDock ? .regular : .accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenu()
        do {
            if let saved = try storage.load() {
                modules = saved
            } else {
                modules = [
                    DesktopModule(name: "Projects", frame: newFrame(at: 0), color: 0),
                    DesktopModule(name: "Reference", frame: newFrame(at: 1), color: 1)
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
        for module in modules { installPanel(module) }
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
        let visibility = menuItem("Hide Modules", #selector(toggleModules), "")
        menu.addItem(visibility)
        visibilityItem = visibility
        let showInDock = menuItem("Show in Dock", #selector(toggleShowInDock(_:)), "")
        showInDock.state = NSApp.activationPolicy() == .regular ? .on : .off
        menu.addItem(showInDock)
        menu.addItem(.separator())
        menu.addItem(menuItem("Undo Last File Move", #selector(undoFileMove), ""))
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
        let controller = ModulePanelController(module: module)
        controller.onChange = { [weak self] in self?.update($0) }
        controller.onRename = { [weak controller, weak self] in
            guard let controller, let name = self?.askName(existingName: controller.name) else { return }
            controller.setName(name)
        }
        let id = module.id
        controller.onDelete = { [weak self] in self?.deleteModule(id) }
        panels[id] = controller
        if modulesVisible { controller.panel.orderFrontRegardless() }
    }

    private func update(_ module: DesktopModule) {
        guard let index = modules.firstIndex(where: { $0.id == module.id }) else { return }
        modules[index] = module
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

    private func askName(existingName: String? = nil) -> String? {
        let alert = NSAlert()
        alert.messageText = existingName == nil ? "New Desktop Module" : "Rename Module"
        alert.informativeText = "Enter a name for this module."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = existingName ?? ""
        field.placeholderString = "Module name"
        alert.accessoryView = field
        alert.addButton(withTitle: existingName == nil ? "Create" : "Rename")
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
                                   color: modules.count % moduleColors.count)
        modules.append(module)
        installPanel(module)
        save()
    }

    @objc private func toggleModules() {
        modulesVisible.toggle()
        visibilityItem?.title = modulesVisible ? "Hide Modules" : "Show Modules"
        refreshLinkedFolders()
        for controller in panels.values {
            if modulesVisible { controller.panel.orderFrontRegardless() }
            else {
                controller.closeAppearanceEditor()
                controller.panel.dismissQuickLook()
                controller.panel.orderOut(nil)
            }
        }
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
        save()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action != #selector(undoFileMove) || FileMoveHistory.shared.canUndo
    }

    @objc private func undoFileMove() {
        FileMoveHistory.shared.undo { [weak self] failures in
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
