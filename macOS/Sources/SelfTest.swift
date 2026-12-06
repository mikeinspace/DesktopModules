import AppKit

func runSelfTest() throws {
    let fixture = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: fixture) }
    let folder = fixture.appendingPathComponent("Work", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent("Notes.txt")
    try Data("Desktop Modules".utf8).write(to: file)
    let storage = ModuleStorage(file: fixture.appendingPathComponent("config/layout.json"))
    precondition(try! storage.load() == nil)

    let frame = CGRect(x: 100, y: 200, width: 300, height: 250)
    var module = DesktopModule(name: "Notes", frame: frame, color: 0)
    module.add([folder, file, file, URL(string: "https://example.com")!])
    precondition(module.files.count == 2)
    try storage.save([module])

    let restored = try storage.load()!
    precondition(restored.count == 1)
    precondition(restored[0].id == module.id)
    precondition(restored[0].linkedFolder == nil)
    precondition(restored[0].background == nil)
    precondition(restored[0].iconSize == .standard)
    precondition(restored[0].scratchpad == nil)
    precondition(restored[0].name == "Notes" && restored[0].frame == frame)
    precondition(restored[0].files.map { $0.url.resolvingSymlinksInPath().path } == [folder.path, file.path])

    let moved = folder.appendingPathComponent("Renamed.txt")
    try FileManager.default.moveItem(at: file, to: moved)
    precondition(restored[0].files[1].url.resolvingSymlinksInPath().path == moved.path)
    module.files.removeAll()
    try storage.save([module])
    precondition(FileManager.default.fileExists(atPath: moved.path))
    precondition(try! storage.load()!.first?.files.isEmpty == true)
    try testLinkedFolder(in: fixture, storage: storage, module: restored[0])
    try testItemControls(in: fixture, storage: storage, module: restored[0])
    try testScratchpad(in: fixture, storage: storage, module: restored[0])
    try testMoveUndo(in: fixture)
    try testModuleStacks(in: fixture)
    print("Passed layout, appearance, file actions, scratchpad storage, and move undo checks.")
}

private func testModuleStacks(in fixture: URL) throws {
    let frame = CGRect(x: 50, y: 30, width: 340, height: 215)
    let studio = DesktopModule(name: "Studio", frame: frame, color: 0, positionLocked: true)
    let reference = DesktopModule(name: "Reference", frame: frame.offsetBy(dx: 300, dy: 30), color: 1)
    let archive = DesktopModule(name: "Archive", frame: frame.offsetBy(dx: 300, dy: -40), color: 2)
    var modules = [studio, reference, archive]
    precondition(ModuleStacks.attach(reference.id, to: studio.id, in: &modules))
    precondition(ModuleStacks.attach(archive.id, to: reference.id, in: &modules))
    precondition(!ModuleStacks.attach(reference.id, to: archive.id, in: &modules))
    let stack = modules[2].stack!
    precondition(stack.frame.height == frame.height + ModuleStacks.tabHeight && stack.locked && stack.selected)
    precondition(ModuleStacks.adjacent(to: archive.id, offset: 1, in: modules) == studio.id)
    precondition(ModuleStacks.select(reference.id, in: &modules))
    let backup = LayoutBackup(modules: modules, home: fixture, desktop: fixture.appendingPathComponent("Desktop"))
    let decoded = try JSONDecoder().decode(LayoutBackup.self, from: JSONEncoder().encode(backup))
    var restored = try decoded.restored(home: fixture, desktop: fixture.appendingPathComponent("Desktop"))
    ModuleStacks.normalize(&restored)
    precondition(restored.filter { $0.stack?.selected == true }.map(\.id) == [reference.id])
    precondition(ModuleStacks.detach(reference.id, in: &restored) && restored[1].frame == reference.frame)
    precondition(ModuleStacks.detach(archive.id, in: &restored) && restored[2].frame == archive.frame)
    precondition(restored.allSatisfy { $0.stack == nil } && restored[0].frame == studio.frame)
}
private func testLinkedFolder(in fixture: URL, storage: ModuleStorage, module: DesktopModule) throws {
    let manager = FileManager.default
    let desktop = fixture.appendingPathComponent("Desktop", isDirectory: true)
    let destination = desktop.appendingPathComponent("Projects", isDirectory: true)
    try manager.createDirectory(at: destination, withIntermediateDirectories: true)

    var linkedModule = module
    linkedModule.linkedFolder = FileLink(url: destination)
    try storage.save([linkedModule])
    let reloaded = try storage.load()![0]
    precondition(reloaded.files.count == module.files.count)
    let folder = try LinkedFolder(url: reloaded.linkedFolder!.url)

    let notes = desktop.appendingPathComponent("Notes.txt")
    let content = Data("Original notes".utf8)
    try content.write(to: notes)
    let moved = try folder.moveHere(notes)
    precondition(moved.path == destination.appendingPathComponent("Notes.txt").path)
    precondition(!manager.fileExists(atPath: notes.path))
    precondition(try! Data(contentsOf: moved) == content)

    let photos = desktop.appendingPathComponent("Photos", isDirectory: true)
    try manager.createDirectory(at: photos, withIntermediateDirectories: false)
    try content.write(to: photos.appendingPathComponent("captions.txt"))
    let movedPhotos = try folder.moveHere(photos)
    precondition(LinkedFolder.browsingChild(named: "Photos", in: destination)?.path == movedPhotos.path)
    precondition(LinkedFolder.browsingChild(named: "..", in: destination) == nil)
    precondition(LinkedFolder.browsingChild(named: "Notes.txt", in: destination) == nil)
    let source = ModuleSearch.Source(moduleID: module.id, module: module.name, folder: destination, shortcuts: [])
    let results = ModuleSearch.find(in: [source], matching: "captions")
    precondition(results.count == 1 && results[0].folderTrail == ["Photos"])
    precondition(results[0].url.lastPathComponent == "captions.txt")
    precondition(ModuleSearch.find(in: [source], matching: "").allSatisfy { $0.folderTrail.isEmpty })
    precondition(ModuleSearch.find(in: [source], matching: "captions", cancelled: { true }).isEmpty)
    var ordering = linkedModule
    ordering.setItemOrder(["Notes.txt"], in: "")
    ordering.setItemOrder(["captions.txt"], in: "Photos")
    precondition(ordering.itemOrder(in: "") == ["Notes.txt"])
    precondition(ordering.linkedIconKey(name: "Notes.txt", subfolder: "") !=
        ordering.linkedIconKey(name: "Notes.txt", subfolder: "Photos"))
    precondition(!manager.fileExists(atPath: photos.path))
    precondition(manager.fileExists(atPath: movedPhotos.appendingPathComponent("captions.txt").path))
    precondition(try! folder.contents().map(\.lastPathComponent) == ["Notes.txt", "Photos"])

    let conflictingContent = Data("Different notes".utf8)
    try conflictingContent.write(to: notes)
    precondition((try? folder.moveHere(notes)) == nil)
    precondition(try! Data(contentsOf: notes) == conflictingContent)
    precondition(try! Data(contentsOf: moved) == content)
    precondition((try? folder.moveHere(destination)) == nil)
    precondition(try! folder.moveHere(moved).path == moved.path)

    let otherFolder = fixture.appendingPathComponent("Downloads", isDirectory: true)
    try manager.createDirectory(at: otherFolder, withIntermediateDirectories: false)
    let video = otherFolder.appendingPathComponent("Demo Clip.mp4")
    try content.write(to: video)
    let movedVideo = try folder.moveHere(video)
    precondition(!manager.fileExists(atPath: video.path))
    precondition(try! Data(contentsOf: movedVideo) == content)

    let link = desktop.appendingPathComponent("Clip shortcut.mp4")
    try manager.createSymbolicLink(at: link, withDestinationURL: movedVideo)
    let movedLink = try folder.moveHere(link)
    precondition(!manager.fileExists(atPath: link.path))
    precondition(try! manager.destinationOfSymbolicLink(atPath: movedLink.path) == movedVideo.path)
    precondition(try! Data(contentsOf: movedVideo) == content)
    let folderDrop = try LinkedFolder.forDrop([destination])
    let desktopFile = desktop.appendingPathComponent("From Desktop.txt")
    try content.write(to: desktopFile)
    let fileDrop = try LinkedFolder.forDrop([desktopFile])
    let multiFileDrop = try LinkedFolder.forDrop([moved, movedVideo])
    let outsideDrop = try LinkedFolder.forDrop([otherFolder])
    precondition(folderDrop.url.path == destination.path)
    precondition(fileDrop.url.path == desktop.path && manager.fileExists(atPath: desktopFile.path))
    precondition(multiFileDrop.url.path == destination.path)
    precondition(outsideDrop.url.path == otherFolder.path)
    precondition((try? LinkedFolder.forDrop([desktopFile, moved])) == nil)
    precondition((try? LinkedFolder.forDrop([desktop.appendingPathComponent("missing")])) == nil)

    var pending = module
    pending.linkOnFirstDrop = true
    try storage.save([pending])
    precondition(try! storage.load()!.first?.linkOnFirstDrop == true)
    precondition(module.linkOnFirstDrop == nil)
    var external = module
    external.linkedFolder = FileLink(url: otherFolder)
    let backup = LayoutBackup(modules: [external], home: fixture, desktop: desktop)
    let imported = try backup.restored(home: fixture, desktop: desktop)
    precondition(imported[0].linkedFolder?.path == otherFolder.path)

    linkedModule.linkedFolder = nil
    try storage.save([linkedModule])
    let unlinked = try storage.load()![0]
    precondition(unlinked.linkedFolder == nil && unlinked.files.count == module.files.count)
    precondition(manager.fileExists(atPath: moved.path))
}

private func testItemControls(in fixture: URL, storage: ModuleStorage, module: DesktopModule) throws {
    let manager = FileManager.default
    let directory = fixture.appendingPathComponent("Item Controls", isDirectory: true)
    try manager.createDirectory(at: directory, withIntermediateDirectories: false)
    let first = directory.appendingPathComponent("First.txt")
    let second = directory.appendingPathComponent("Second.txt")
    try Data("first".utf8).write(to: first)
    try Data("second".utf8).write(to: second)
    precondition((try? FileItemOperations.rename(first, to: second.lastPathComponent)) == nil)
    precondition((try? FileItemOperations.rename(first, to: "../Moved.txt")) == nil)
    let renamed = try FileItemOperations.rename(first, to: "first.txt")
    precondition(try! Data(contentsOf: renamed) == Data("first".utf8))

    var shortcuts = module
    shortcuts.files = [FileLink(url: renamed), FileLink(url: second)]
    precondition(shortcuts.reorderItems(shortcuts.files.map(\.url), from: 0, before: 2) == 1)
    precondition(shortcuts.files.map { $0.url.lastPathComponent } == ["Second.txt", "first.txt"])
    var linked = module
    linked.linkedFolder = FileLink(url: directory)
    precondition(linked.usesListView == nil)
    linked.usesListView = true
    let legacyBackground = try JSONDecoder().decode(ModuleBackground.self, from: Data("{\"transparency\":37}".utf8))
    precondition(legacyBackground.resolvedStyle == .solid && legacyBackground.opacity == 0.63 && legacyBackground.strength == 24)
    linked.background = ModuleBackground(color: ModuleBackground.Color(.systemBlue), transparency: 37,
                                         style: .image, gradientStrength: 78, imageData: Data([1, 2, 3]))
    linked.scratchpad = ModuleScratchpad(color: ModuleBackground.Color(.systemPurple))
    linked.iconSizePercent = 145
    precondition(linked.reorderItems([renamed, second], from: 1, before: 0) == 0)

    try storage.save([linked, shortcuts])
    let restored = try storage.load()!
    precondition(restored[0].usesListView == true)
    precondition(restored[0].background == linked.background)
    precondition(restored[0].background?.opacity == 0.63)
    precondition(restored[0].scratchpad?.color == linked.scratchpad?.color)
    var themed = linked
    var background = themed.background!
    background.applyTheme(.vaporwave)
    themed.background = background
    try storage.save([themed])
    let savedTheme = try storage.load()!.first!
    precondition(savedTheme.background?.theme == .vaporwave && savedTheme.background?.strength == 100)
    precondition(savedTheme.background?.opacity == 0.63 && savedTheme.background?.imageData == linked.background?.imageData)
    precondition(savedTheme.scratchpad?.color == linked.scratchpad?.color && savedTheme.iconSize == linked.iconSize)
    precondition(restored[1].background == nil)
    precondition(restored[0].iconSize.percentage == 145 && restored[1].iconSize == .standard)
    precondition(ModuleIconSize(1).percentage == 60 && ModuleIconSize(1000).percentage == 160)
    precondition(ModuleIconSize(60).thumbnailSize.width < ModuleIconSize.standard.thumbnailSize.width)
    precondition(ModuleIconSize(160).listRowHeight > ModuleIconSize.standard.listRowHeight)
    let later = directory.appendingPathComponent("Third.txt")
    precondition(restored[0].orderedFolderItems([renamed, second, later]) == [second, renamed, later])
    precondition(restored[1].files.map(\.id) == shortcuts.files.map(\.id))

    let targetDesktop = fixture.appendingPathComponent("New Desktop")
    var portable = linked
    portable.positionLocked = true
    portable.scratchpad?.note.text = "Notes from the original computer"
    portable.scratchpad?.note.references = [.init(location: 0, length: 5, file: FileLink(url: renamed))]
    shortcuts.id = UUID()
    let backup = LayoutBackup(modules: [portable, shortcuts], home: fixture, desktop: directory.deletingLastPathComponent())
    let decoded = try JSONDecoder().decode(LayoutBackup.self, from: JSONEncoder().encode(backup))
    let imported = try decoded.restored(home: fixture, desktop: targetDesktop)
    let mappedFolder = targetDesktop.appendingPathComponent(directory.lastPathComponent)
    precondition(imported[0].positionLocked == true && imported[0].frame == portable.frame)
    precondition(imported[0].linkedFolder?.path == mappedFolder.path)
    precondition(imported[0].scratchpad?.note.text == portable.scratchpad?.note.text)
    precondition(imported[0].scratchpad?.note.references.first?.file.path == mappedFolder.appendingPathComponent(renamed.lastPathComponent).path)
    precondition(imported[1].files.first?.path == mappedFolder.appendingPathComponent(second.lastPathComponent).path)
    let duplicate = LayoutBackup(modules: [portable, portable], home: fixture, desktop: directory.deletingLastPathComponent())
    precondition((try? duplicate.restored(home: fixture, desktop: targetDesktop)) == nil)
}

private func testScratchpad(in fixture: URL, storage: ModuleStorage, module: DesktopModule) throws {
    let file = fixture.appendingPathComponent("Scratchpad reference.txt")
    try Data("note reference".utf8).write(to: file)
    let prefix = "🎬 Notes\n☐ "
    let note = NSMutableAttributedString(string: prefix)
    let name = file.lastPathComponent
    note.append(NSAttributedString(string: name, attributes: ScratchpadNote.attributes(for: FileLink(url: file))))
    var owner = module
    owner.freePlacement = true
    owner.setIconPosition(CGPoint(x: 72.5, y: 138), for: "test-icon")
    owner.scratchpad = ModuleScratchpad(isOpen: true, width: 249, height: 117, note: ScratchpadNote(note))
    try storage.save([owner])
    let reopenedModule = try storage.load()![0]
    precondition(reopenedModule.freePlacement == true && reopenedModule.iconPositions?["test-icon"] == CGPoint(x: 72.5, y: 138))
    let restored = reopenedModule.scratchpad!
    precondition(restored.isOpen && restored.width == 249 && restored.height == 117)
    precondition(restored.note.text == prefix + name)
    precondition(restored.note.references.count == 1)
    let reference = restored.note.references[0]
    precondition(reference.location == (prefix as NSString).length)
    precondition(reference.length == (name as NSString).length)
    precondition(reference.file.url.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path)
    let reopened = ScratchpadNote(restored.note.attributedText(using: [:]))
    precondition(reopened.text == restored.note.text && reopened.references.first?.file.url.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path)
}

private func testMoveUndo(in fixture: URL) throws {
    let manager = FileManager.default
    let original = fixture.appendingPathComponent("Undo Original", isDirectory: true)
    let destination = fixture.appendingPathComponent("Undo Target", isDirectory: true)
    try manager.createDirectory(at: original, withIntermediateDirectories: false)
    try manager.createDirectory(at: destination, withIntermediateDirectories: false)
    let source = original.appendingPathComponent("Plan.txt")
    let moved = destination.appendingPathComponent("Plan.txt")
    let contents = Data("original plan".utf8)
    try contents.write(to: source)
    try FileItemOperations.move(source, to: moved)
    let receipt = FileMoveReceipt(source: source, destination: moved)!
    let replacement = Data("replacement".utf8)
    try replacement.write(to: source)
    precondition((try? receipt.restore()) == nil)
    precondition(try! Data(contentsOf: source) == replacement)
    precondition(try! Data(contentsOf: moved) == contents)
    try manager.removeItem(at: source)
    try receipt.restore()
    precondition(try! Data(contentsOf: source) == contents)
    precondition(!manager.fileExists(atPath: moved.path))

    try FileItemOperations.move(source, to: moved)
    let changed = FileMoveReceipt(source: source, destination: moved)!
    try manager.moveItem(at: moved, to: destination.appendingPathComponent("Renamed.txt"))
    try replacement.write(to: moved)
    precondition((try? changed.restore()) == nil)
    precondition(!manager.fileExists(atPath: source.path))
    precondition(try! Data(contentsOf: moved) == replacement)
}
