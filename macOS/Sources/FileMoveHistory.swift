import Foundation

private struct FileIdentity: Equatable {
    let device: dev_t
    let inode: ino_t
    let birthSeconds: Int
    let birthNanoseconds: Int

    init?(_ url: URL) {
        var information = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in lstat(path, &information) }
        guard result == 0 else { return nil }
        device = information.st_dev
        inode = information.st_ino
        birthSeconds = information.st_birthtimespec.tv_sec
        birthNanoseconds = information.st_birthtimespec.tv_nsec
    }
}

struct FileMoveReceipt {
    let source: URL
    let destination: URL
    private let itemIdentity: FileIdentity
    private let originalParent: FileIdentity

    init?(source: URL, destination: URL) {
        guard source.path != destination.path,
              let identity = FileIdentity(destination),
              let parent = FileIdentity(source.deletingLastPathComponent()) else { return nil }
        self.source = source
        self.destination = destination
        itemIdentity = identity
        originalParent = parent
    }

    func restore() throws {
        guard FileIdentity(destination) == itemIdentity else { throw RestoreError.itemChanged }
        guard FileIdentity(source.deletingLastPathComponent()) == originalParent else { throw RestoreError.parentChanged }
        try FileItemOperations.move(destination, to: source)
    }

    private enum RestoreError: LocalizedError {
        case itemChanged, parentChanged

        var errorDescription: String? {
            switch self {
            case .itemChanged: return "The moved item has been renamed, removed, or replaced."
            case .parentChanged: return "Its original folder is no longer available at the same location."
            }
        }
    }
}

final class FileMoveHistory: NSObject {
    static let shared = FileMoveHistory()

    private func notify() {
        NotificationCenter.default.post(name: Self.changed, object: self)
    }
    private let queue = DispatchQueue(label: "local.desktopmodules.file-moves")
    private var lastBatch: [FileMoveReceipt] = []
    private var pending = 0
    static let changed = Notification.Name("File move history changed")
    private(set) var undoBatch: UUID?

    var canUndo: Bool { undoBatch != nil && pending == 0 }
    var isMoving: Bool { pending > 0 }

    func move(_ urls: [URL], into link: FileLink, completion: @escaping (String?, [String]) -> Void) {
        move(urls, into: link) { folderError, failures, _, _ in
            completion(folderError, failures)
        }
    }

    func move(_ urls: [URL], into link: FileLink,
              completion: @escaping (String?, [String], [URL], UUID?) -> Void) {
        pending += 1
        Task { @MainActor in IslandLive.shared.transfer(0.02) }
        notify()
        queue.async {
            var folderError: String?
            var failures: [String] = []
            var moved: [FileMoveReceipt] = []
            var successful: [URL] = []
            do {
                let folder = try LinkedFolder(url: link.url)
                var seen = Set<URL>()
                for (index,url) in urls.enumerated() {
                    defer {
                        if index % max(1,urls.count/100)==0 {
                            DispatchQueue.main.async { IslandLive.shared.transfer(Double(index+1)/Double(urls.count)) }
                        }
                    }
                    do {
                        let source = try LinkedFolder.sourceLocation(for: url)
                        guard seen.insert(source).inserted else { continue }
                        let destination = try folder.moveHere(source)
                        if source.path != destination.path { successful.append(source) }
                        if let receipt = FileMoveReceipt(source: source, destination: destination) {
                            moved.append(receipt)
                        }
                    } catch {
                        failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                    }
                }
            } catch {
                folderError = error.localizedDescription
            }
            if !moved.isEmpty { self.lastBatch = moved }
            let batch = moved.isEmpty ? nil : UUID()
            let reportedFolderError = folderError
            let reportedFailures = failures
            let movedSources = successful
            DispatchQueue.main.async {
                self.pending -= 1
                if self.pending==0 { IslandLive.shared.transfer(nil) }
                if let batch { self.undoBatch = batch }
                self.notify()
                completion(reportedFolderError, reportedFailures, movedSources, batch)
            }
        }
    }

    func undo(batch: UUID? = nil, completion: @escaping ([String]) -> Void) {
        guard canUndo, batch == nil || batch == undoBatch else { return }
        pending += 1
        notify()
        queue.async {
            var failures: [String] = []
            var remaining: [FileMoveReceipt] = []
            for receipt in self.lastBatch.reversed() {
                do {
                    try receipt.restore()
                } catch {
                    failures.append("\(receipt.destination.lastPathComponent): \(error.localizedDescription)")
                    remaining.append(receipt)
                }
            }
            self.lastBatch = Array(remaining.reversed())
            let available = !remaining.isEmpty
            let reportedFailures = failures
            DispatchQueue.main.async {
                self.pending -= 1
                if !available { self.undoBatch = nil }
                self.notify()
                completion(reportedFailures)
            }
        }
    }
}
