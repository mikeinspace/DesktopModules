import Foundation

struct DesktopFolder {
    let url: URL

    init(url: URL, desktop: URL = .desktopDirectory, allowDesktopRoot: Bool = false) throws {
        let desktop = desktop.resolvingSymlinksInPath().standardizedFileURL
        let folder = url.resolvingSymlinksInPath().standardizedFileURL
        guard url.isFileURL, allowDesktopRoot || folder.path != desktop.path,
              folder.pathComponents.starts(with: desktop.pathComponents) else {
            throw FolderError.outsideDesktop
        }
        guard try folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
            throw FolderError.unavailable
        }
        self.url = folder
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
        case outsideDesktop, unavailable, invalidFile, folderContainsDestination

        var errorDescription: String? {
            switch self {
            case .outsideDesktop: return "Choose a folder inside your Desktop."
            case .unavailable: return "The linked folder is unavailable."
            case .invalidFile: return "Finder’s file location could not be resolved."
            case .folderContainsDestination: return "This item contains the linked folder."
            }
        }
    }
}
