import Foundation

struct LinkedFolder {
    let url: URL

    init(url: URL) throws {
        guard url.isFileURL else { throw FolderError.invalidFile }
        let folder = url.resolvingSymlinksInPath().standardizedFileURL
        guard try folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
            throw FolderError.unavailable
        }
        self.url = folder
    }

    static func browsingChild(named name: String, in parent: URL) -> URL? {
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else { return nil }
        let child = parent.appendingPathComponent(name, isDirectory: true)
        guard let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]),
              values.isDirectory == true, values.isSymbolicLink != true, values.isPackage != true else { return nil }
        return child
    }

    /// Follows a module's breadcrumb trail from its linked folder.
    static func browsing(_ link: FileLink?, trail: [String]) -> LinkedFolder? {
        guard let link, let root = try? LinkedFolder(url: link.url) else { return nil }
        var url = root.url
        for name in trail {
            guard let child = browsingChild(named: name, in: url) else { return nil }
            url = child
        }
        return trail.isEmpty ? root : try? LinkedFolder(url: url)
    }

    static func forDrop(_ items: [URL], validateContents: Bool = true) throws -> LinkedFolder {
        var destination: LinkedFolder?
        for item in items {
            let source = try sourceLocation(for: item)
            let properties = try source.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            let target = properties.isDirectory == true && properties.isPackage != true
                ? source : source.deletingLastPathComponent()
            let folder = try LinkedFolder(url: target)
            if let destination, folder.url.path != destination.url.path { throw FolderError.multipleFolders }
            destination = folder
        }
        guard let destination else { throw FolderError.invalidFile }
        if validateContents { _ = try destination.contents() }
        return destination
    }

    func contents() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil,
                                                    options: [.skipsHiddenFiles])
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func sourceLocation(for item: URL) throws -> URL {
        guard let pathURL = (item as NSURL).filePathURL, pathURL.isFileURL else {
            throw FolderError.invalidFile
        }
        let parent = pathURL.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
        return parent.appendingPathComponent(pathURL.lastPathComponent).standardizedFileURL
    }

    @discardableResult
    func moveHere(_ item: URL) throws -> URL {
        let source = try Self.sourceLocation(for: item)
        guard !url.pathComponents.starts(with: source.pathComponents) else {
            throw FolderError.folderContainsDestination
        }
        let destination = url.appendingPathComponent(source.lastPathComponent)
        if source.path == destination.path { return destination }

        try FileItemOperations.move(source, to: destination)
        return destination
    }

    private enum FolderError: LocalizedError {
        case multipleFolders, unavailable, invalidFile, folderContainsDestination

        var errorDescription: String? {
            switch self {
            case .multipleFolders: return "Drop one folder, or drop files from the same folder."
            case .unavailable: return "The linked folder is unavailable."
            case .invalidFile: return "Finder’s file location could not be resolved."
            case .folderContainsDestination: return "This item contains the linked folder."
            }
        }
    }
}
