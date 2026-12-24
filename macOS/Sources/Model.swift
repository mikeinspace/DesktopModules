import AppKit

struct FileLink: Codable, Identifiable {
    let id: UUID
    private(set) var path: String
    private(set) var bookmark: Data?

    enum CodingKeys: String, CodingKey { case id, path, bookmark }

    init(url: URL, id: UUID = UUID(), captureBookmark: Bool = true) {
        self.id = id
        path = url.standardizedFileURL.path
        bookmark = captureBookmark ? try? url.bookmarkData(options: [.minimalBookmark]) : nil
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        path = try values.decode(String.self, forKey: .path)
        bookmark = try values.decodeIfPresent(Data.self, forKey: .bookmark)
    }

    var url: URL {
        guard let bookmark else { return URL(fileURLWithPath: path) }
        var stale = false
        return (try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                         relativeTo: nil, bookmarkDataIsStale: &stale)) ?? URL(fileURLWithPath: path)
    }
}

enum DesktopModuleKind: String, Codable {
    case dynamicIsland
}

struct DesktopModule: Codable, Identifiable {
    var id = UUID()
    var name: String
    var frame: CGRect
    var color: Int
    var files: [FileLink] = []
    var linkedFolder: FileLink? = nil
    var linkOnFirstDrop: Bool? = nil
    var usesListView: Bool? = nil
    var folderItemOrder: [String]? = nil
    var subfolderItemOrder: [String: [String]]? = nil
    var background: ModuleBackground? = nil
    var iconSizePercent: Int? = nil
    var scratchpad: ModuleScratchpad? = nil
    var cardSidebar: ModuleCardSidebar? = nil
    // Optional so older layouts still decode, and older builds can show the
    // saved cards in a regular module sidebar instead of rejecting a new kind.
    var cardOnly: Bool? = nil
    var isCardOnly: Bool { cardOnly == true && kind == nil }
    var acceptsFileContent: Bool { kind == nil && !isCardOnly }
    var freePlacement: Bool? = true
    var usesFreePlacement: Bool { freePlacement ?? true }
    var usesFreePlacementLayout: Bool { usesFreePlacement && sortColumn == nil }
    /// Whether icons can go anywhere right now. Lists and sorted files have a fixed order.
    var placesIconsFreely: Bool { usesFreePlacementLayout && usesListView != true }
    var iconPositions: [String: CGPoint]? = nil
    /// Where icons sit in full screen, apart from their places at the module's own size.
    var fullScreenIconPositions: [String: CGPoint]? = nil
    var positionLocked: Bool? = nil
    var stack: ModuleStackMembership? = nil
    var kind: DesktopModuleKind? = nil
    var tabSymbol: String?
    var tabImage: Data?
    var collapsed: Bool?
    var rules: ModuleRules?
    var sortColumn: String?
    var descending: Bool?

    static let dynamicIslandFrame = CGRect(x: 0, y: 0, width: 210, height: 40)

    static func dynamicIsland() -> DesktopModule {
        DesktopModule(name: "Dynamic Island", frame: dynamicIslandFrame,
                      color: 0, kind: .dynamicIsland)
    }

    static func cardPanel(name: String, frame: CGRect, color: Int, initialCard: ModuleCard? = nil) -> DesktopModule {
        var shelf = ModuleCardSidebar()
        shelf.showsCards = true
        if let initialCard { shelf.insert(initialCard) }
        var notes = ModuleScratchpad()
        notes.isOpen = true
        return DesktopModule(name: name, frame: frame, color: color, scratchpad: notes,
                             cardSidebar: shelf, cardOnly: true)
    }

    func iconKey(at index: Int, url: URL, subfolder: String = "") -> String {
        linkedIconKey(name: url.lastPathComponent, subfolder: subfolder) ?? files.first(where: { $0.url.path == url.path })?.id.uuidString ?? url.path
    }

    func linkedIconKey(name: String, subfolder: String) -> String? {
        guard let folder = linkedFolder else { return nil }
        return [folder.id.uuidString, subfolder, name].filter { !$0.isEmpty }.joined(separator: "/")
    }

    func itemOrder(in subfolder: String) -> [String]? {
        subfolder.isEmpty ? folderItemOrder : subfolderItemOrder?[subfolder]
    }

    mutating func toggleFreePlacement() {
        let on = !placesIconsFreely
        freePlacement = on
        usesListView = false
        if on {
            sortColumn = nil
            descending = nil
        }
    }

    mutating func setItemOrder(_ order: [String]?, in subfolder: String) {
        if subfolder.isEmpty {
            folderItemOrder = order
        } else {
            if subfolderItemOrder == nil { subfolderItemOrder = [:] }
            subfolderItemOrder?[subfolder] = order
        }
    }

    func iconPosition(for key: String, fullScreen: Bool = false) -> CGPoint? {
        fullScreen ? fullScreenIconPositions?[key] : iconPositions?[key]
    }

    mutating func setIconPosition(_ point: CGPoint, for key: String, fullScreen: Bool = false) {
        if fullScreen {
            fullScreenIconPositions = (fullScreenIconPositions ?? [:]).merging([key: point]) { $1 }
        } else {
            iconPositions = (iconPositions ?? [:]).merging([key: point]) { $1 }
        }
    }

    mutating func moveIconPositions(from previous: String, to next: String) {
        if let point = iconPositions?.removeValue(forKey: previous) { iconPositions?[next] = point }
        if let point = fullScreenIconPositions?.removeValue(forKey: previous) { fullScreenIconPositions?[next] = point }
    }

    mutating func removeIconPositions(for key: String) {
        iconPositions?.removeValue(forKey: key)
        fullScreenIconPositions?.removeValue(forKey: key)
    }

    var iconSize: ModuleIconSize { iconSizePercent.map(ModuleIconSize.init) ?? .standard }

    func remappingFileLinks(_ transform: (FileLink) -> FileLink) -> DesktopModule {
        var copy = self
        copy.linkedFolder = linkedFolder.map(transform)
        copy.files = files.map(transform)
        if var state = scratchpad {
            state.note.references = state.note.references.map {
                ScratchpadNote.Reference(location: $0.location, length: $0.length, file: transform($0.file))
            }
            state.otherNotes = state.otherNotes?.map { source in
                var note = source
                note.references = source.references.map { .init(location:$0.location,length:$0.length,file:transform($0.file)) }
                return note
            }
            copy.scratchpad = state
        }
        return copy
    }

    func orderedFolderItems(_ urls: [URL], subfolder: String = "") -> [URL] {
        guard let folderItemOrder = itemOrder(in: subfolder) else { return urls }
        // Some volumes hold two names that Swift treats as equal, such as composed and decomposed accents.
        var remaining = Dictionary(grouping: urls, by: \.lastPathComponent)
        let ordered = folderItemOrder.flatMap { remaining.removeValue(forKey: $0) ?? [] }
        return ordered + urls.filter { remaining[$0.lastPathComponent] != nil }
    }

    /// Where each shortcut's original is now. Read it before a move, because a shortcut can't be matched by path afterwards.
    func shortcutPaths() -> [UUID: String] {
        guard linkedFolder == nil else { return [:] }
        return Dictionary(files.map { ($0.id, Self.location($0.url)) }, uniquingKeysWith: { first, _ in first })
    }

    /// The path a move reports, with any symbolic link in its folder resolved.
    private static func location(_ url: URL) -> String {
        ((try? LinkedFolder.sourceLocation(for: url)) ?? url.standardizedFileURL).path
    }

    func files(removing moved: [URL], recorded: [UUID: String]) -> [FileLink] {
        let paths = Set(moved.map(Self.location))
        return files.filter { file in recorded[file.id].map { !paths.contains($0) } ?? true }
    }

    mutating func reorderItems(_ urls: [URL], from source: Int, before target: Int, subfolder: String = "") -> Int? {
        guard urls.indices.contains(source), (0...urls.count).contains(target) else { return nil }
        let index = target > source ? target - 1 : target
        if linkedFolder != nil {
            var names = urls.map(\.lastPathComponent)
            let name = names.remove(at: source)
            names.insert(name, at: index)
            setItemOrder(names, in: subfolder)
        } else {
            let file = files.remove(at: source)
            files.insert(file, at: index)
        }
        return index
    }

    mutating func add(_ urls: [URL]) {
        // The Island still stores tray references in this same model.
        guard !isCardOnly else { return }
        var known = Set(files.map { $0.url.resolvingSymlinksInPath().path })
        for url in urls where url.isFileURL {
            let standardized = url.standardizedFileURL
            if known.insert(standardized.resolvingSymlinksInPath().path).inserted {
                files.append(FileLink(url: standardized))
            }
        }
    }
}

struct SavedModuleTheme: Codable {
    let name: String
    let background: ModuleBackground?
    let noteColor: ModuleBackground.Color?
}

struct LayoutBackup: Codable {
    let version: Int
    let platform: String
    let home: String
    let desktop: String
    let modules: [DesktopModule]
    // Optional so backups from earlier versions still import, and those versions can import these.
    let settings: Data?
    let themes: [SavedModuleTheme]?

    init(modules: [DesktopModule], settings: Data? = nil, themes: [SavedModuleTheme]? = nil,
         home: URL = .homeDirectory, desktop: URL = .desktopDirectory) {
        version = 1
        platform = "macOS"
        self.home = home.resolvingSymlinksInPath().path
        self.desktop = desktop.resolvingSymlinksInPath().path
        self.settings = settings
        self.themes = themes
        self.modules = modules.map { module in
            module.remappingFileLinks { link in
                let url = link.url
                let path = url.deletingLastPathComponent().resolvingSymlinksInPath().appendingPathComponent(url.lastPathComponent)
                return FileLink(url: path, id: link.id, captureBookmark: false)
            }
        }
    }

    func restored(home targetHome: URL = .homeDirectory, desktop targetDesktop: URL = .desktopDirectory) throws -> [DesktopModule] {
        guard version == 1, platform == "macOS", home.hasPrefix("/"), desktop.hasPrefix("/"),
              Set(modules.map(\.id)).count == modules.count,
              modules.allSatisfy({ $0.color >= 0 && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  && $0.frame.width > 0 && $0.frame.height > 0
                  && [$0.frame.minX, $0.frame.minY, $0.frame.width, $0.frame.height].allSatisfy(\.isFinite)
                  && ($0.stack.map { stack in
                      stack.frame.width > 0 && stack.frame.height > 0 &&
                      [stack.frame.minX, stack.frame.minY, stack.frame.width, stack.frame.height].allSatisfy(\.isFinite)
                  } ?? true) }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard modules.allSatisfy({ $0.linkedFolder?.path.hasPrefix("/") ?? true }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return modules.map { $0.remappingFileLinks { remap($0, home: targetHome, desktop: targetDesktop) } }
    }

    /// The preferences saved with the layout, or nil for a backup from an earlier version.
    func restoredSettings(home targetHome: URL = .homeDirectory, desktop targetDesktop: URL = .desktopDirectory) throws -> [String: Any]? {
        guard let settings else { return nil }
        let values = try BackupSettings.read(settings)
        // On the same Mac, keep each link's bookmark so files that have moved are still found.
        if home == targetHome.resolvingSymlinksInPath().path, desktop == targetDesktop.resolvingSymlinksInPath().path { return values }
        return BackupSettings.remapping(values) { remap($0, home: targetHome, desktop: targetDesktop) }
    }

    private func remap(_ link: FileLink, home targetHome: URL, desktop targetDesktop: URL) -> FileLink {
        var newURL = URL(fileURLWithPath: link.path)
        for (source, target) in [(desktop, targetDesktop), (home, targetHome)] {
            let prefix = URL(fileURLWithPath: source).standardizedFileURL.pathComponents
            let parts = newURL.standardizedFileURL.pathComponents
            if parts.starts(with: prefix) {
                newURL = parts.dropFirst(prefix.count).reduce(target) { $0.appendingPathComponent($1) }
                break
            }
        }
        return FileLink(url: newURL, id: link.id)
    }
}

struct ModuleStorage {
    let file: URL

    init(file: URL = URL.applicationSupportDirectory
        .appendingPathComponent("Desktop Modules", isDirectory: true)
        .appendingPathComponent("layout.json")) {
        self.file = file
    }

    func load() throws -> [DesktopModule]? {
        do {
            return try JSONDecoder().decode([DesktopModule].self, from: Data(contentsOf: file))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }

    var recoveryDirectory: URL { file.deletingLastPathComponent().appendingPathComponent("Recovery", isDirectory:true) }

    // Save the previous valid layout once per day, before the first change.
    func checkpoint(settings:Data? = nil, themes:[SavedModuleTheme]? = nil, at now:Date = Date()) throws {
        let manager = FileManager.default
        let stamp = Int(now.timeIntervalSince1970 / 86400)
        let slot = recoveryDirectory.appendingPathComponent("Layout-\(stamp % 7).json")
        if let date = try? slot.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
           Int(date.timeIntervalSince1970 / 86400) == stamp { return }
        guard let current = try load() else { return }
        try manager.createDirectory(at: recoveryDirectory, withIntermediateDirectories:true)
        try JSONEncoder().encode(LayoutBackup(modules:current,settings:settings,themes:themes)).write(to:slot,options:.atomic)
    }

    func save(_ modules: [DesktopModule]) throws {
        let data = try JSONEncoder().encode(modules)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
