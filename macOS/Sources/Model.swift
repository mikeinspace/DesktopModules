import AppKit

struct FileLink: Codable, Identifiable {
    let id: UUID
    private(set) var path: String
    private(set) var bookmark: Data?

    enum CodingKeys: String, CodingKey { case id, path, bookmark }

    init(url: URL, id: UUID = UUID()) {
        self.id = id
        path = url.standardizedFileURL.path
        bookmark = try? url.bookmarkData(options: [.minimalBookmark])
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

struct DesktopModule: Codable, Identifiable {
    var id = UUID()
    var name: String
    var frame: CGRect
    var color: Int
    var files: [FileLink] = []
    var linkedFolder: FileLink? = nil
    var usesListView: Bool? = nil
    var folderItemOrder: [String]? = nil
    var background: ModuleBackground? = nil
    var iconSizePercent: Int? = nil
    var scratchpad: ModuleScratchpad? = nil
    var freePlacement: Bool? = nil
    var iconPositions: [String: CGPoint]? = nil

    func iconKey(at index: Int, url: URL) -> String {
        if let folder = linkedFolder { return "\(folder.id.uuidString)/\(url.lastPathComponent)" }
        return files[index].id.uuidString
    }

    mutating func setIconPosition(_ point: CGPoint, for key: String) {
        if iconPositions == nil { iconPositions = [:] }
        iconPositions?[key] = point
    }

    var iconSize: ModuleIconSize { iconSizePercent.map(ModuleIconSize.init) ?? .standard }

    func orderedFolderItems(_ urls: [URL]) -> [URL] {
        guard let folderItemOrder else { return urls }
        var remaining = Dictionary(uniqueKeysWithValues: urls.map { ($0.lastPathComponent, $0) })
        let ordered = folderItemOrder.compactMap { remaining.removeValue(forKey: $0) }
        return ordered + urls.filter { remaining[$0.lastPathComponent] != nil }
    }

    mutating func reorderItems(_ urls: [URL], from source: Int, before target: Int) -> Int? {
        guard urls.indices.contains(source), (0...urls.count).contains(target) else { return nil }
        let index = target > source ? target - 1 : target
        if linkedFolder != nil {
            var names = urls.map(\.lastPathComponent)
            let name = names.remove(at: source)
            names.insert(name, at: index)
            folderItemOrder = names
        } else {
            let file = files.remove(at: source)
            files.insert(file, at: index)
        }
        return index
    }

    mutating func add(_ urls: [URL]) {
        var known = Set(files.map { $0.url.resolvingSymlinksInPath().path })
        for url in urls where url.isFileURL {
            let standardized = url.standardizedFileURL
            if known.insert(standardized.resolvingSymlinksInPath().path).inserted {
                files.append(FileLink(url: standardized))
            }
        }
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

    func save(_ modules: [DesktopModule]) throws {
        let data = try JSONEncoder().encode(modules)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
