import Foundation

/// What a list row or thumbnail shows about one file.
struct FileDetails: Equatable {
    let name: String
    let isDirectory: Bool?
    let bytes: Int?
    let modified: Date?
    let kind: String?

    init(_ url: URL) {
        // A fresh URL doesn't carry values that an earlier read cached.
        let values = try? URL(fileURLWithPath: url.path).resourceValues(forKeys: [
            .isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .localizedTypeDescriptionKey
        ])
        name = FileManager.default.displayName(atPath: url.path)
        isDirectory = values?.isDirectory
        bytes = values?.fileSize
        modified = values?.contentModificationDate
        kind = values?.localizedTypeDescription
    }
}

/// The settings that decide which items a module lists and in what order.
private struct ItemArrangement: Equatable {
    let folder: URL?
    let shortcuts: [URL]
    let order: [String]?
    let rules: ModuleRules?
    let sortColumn: String?
    let descending: Bool?

    init(_ module: DesktopModule, trail: [String]) {
        folder = module.linkedFolder?.url
        shortcuts = folder == nil ? module.files.map(\.url) : []
        order = module.itemOrder(in: trail.joined(separator: "/"))
        rules = module.rules
        sortColumn = module.sortColumn
        descending = module.descending
    }
}

/// One look at a module's items. It touches the disk, so it belongs off the main thread.
struct FolderReading {
    /// Identifies a full read, so the next check can tell whether another one is needed.
    struct Stamp {
        fileprivate let folder: URL?
        fileprivate let modified: Date?
        fileprivate let arrangement: ItemArrangement
        fileprivate let readAt: Date
        fileprivate let duration: TimeInterval

        /// A folder's date misses some changes, such as hiding a file or editing one that the module sorts by,
        /// so it is still read in full now and then. A slow folder is read less often.
        private var lifetime: TimeInterval { max(10, duration * 10) }

        fileprivate func isCurrent(folder: URL?, modified: Date?, arrangement: ItemArrangement, now: Date) -> Bool {
            guard self.folder == folder, self.modified == modified, self.arrangement == arrangement,
                  now.timeIntervalSince(readAt) < lifetime else { return false }
            guard folder != nil else { return true }
            // Some drives keep dates to the nearest two seconds, so a newer change could share this one's date.
            guard let modified else { return false }
            return abs(readAt.timeIntervalSince(modified)) > 3
        }
    }

    /// The subfolders that could still be opened.
    let trail: [String]
    let isAvailable: Bool
    /// Nil when nothing has changed since the last full read.
    let items: [URL]?
    let details: [URL: FileDetails]
    let stamp: Stamp?

    static func read(_ module: DesktopModule, trail: [String] = [], visible: [URL] = [],
                     since last: Stamp? = nil, now: Date = Date()) -> FolderReading {
        let started = ProcessInfo.processInfo.systemUptime
        func finish(trail: [String], isAvailable: Bool, items: [URL]?, stamp: Stamp?) -> FolderReading {
            let shown = items.map { Set($0) }
            let wanted = visible.filter { shown?.contains($0) ?? true }
            let details = Dictionary(wanted.map { ($0, FileDetails($0)) }, uniquingKeysWith: { first, _ in first })
            return FolderReading(trail: trail, isAvailable: isAvailable, items: items, details: details, stamp: stamp)
        }
        func fullRead(_ urls: [URL], in folder: URL?, modified: Date?, trail: [String]) -> FolderReading {
            let items = module.visibleItems(urls, now: now)
            let stamp = Stamp(folder: folder, modified: modified, arrangement: ItemArrangement(module, trail: trail),
                              readAt: now, duration: ProcessInfo.processInfo.systemUptime - started)
            return finish(trail: trail, isAvailable: true, items: items, stamp: stamp)
        }

        guard module.linkedFolder != nil else {
            if let last, last.isCurrent(folder: nil, modified: nil, arrangement: ItemArrangement(module, trail: []), now: now) {
                return finish(trail: [], isAvailable: true, items: nil, stamp: last)
            }
            return fullRead(module.files.map(\.url), in: nil, modified: nil, trail: [])
        }
        var trail = trail
        while true {
            if let folder = LinkedFolder.browsing(module.linkedFolder, trail: trail) {
                // The date comes first, so a change made during the read is caught by the next check.
                let modified = try? URL(fileURLWithPath: folder.url.path)
                    .resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                if let last, last.isCurrent(folder: folder.url, modified: modified,
                                            arrangement: ItemArrangement(module, trail: trail), now: now) {
                    return finish(trail: trail, isAvailable: true, items: nil, stamp: last)
                }
                if let contents = try? folder.contents() {
                    let ordered = module.orderedFolderItems(contents, subfolder: trail.joined(separator: "/"))
                    return fullRead(ordered, in: folder.url, modified: modified, trail: trail)
                }
            }
            if trail.isEmpty { return finish(trail: [], isAvailable: false, items: [], stamp: nil) }
            trail.removeLast()
        }
    }

    /// Whether the module still lists items the way it did when this reading began.
    func matches(_ module: DesktopModule) -> Bool {
        stamp.map { $0.arrangement == ItemArrangement(module, trail: trail) } ?? true
    }
}

/// Runs one module's readings in the background and delivers them on the main thread.
/// Only one waits at a time, so a drive that stops responding can't collect a queue of them.
final class FolderReader {
    private let module: () -> DesktopModule
    private let visible: () -> [URL]
    private let show: (FolderReading) -> Void
    private var generation = 0
    private var isReading = false
    private var readAgain = false
    private var trail: [String] = []
    private var last: FolderReading.Stamp?
    private var waiting: [() -> Void] = []

    init(module: @escaping () -> DesktopModule, visible: @escaping () -> [URL], show: @escaping (FolderReading) -> Void) {
        self.module = module
        self.visible = visible
        self.show = show
    }

    /// True until a reading has been delivered since the last reset.
    private(set) var isNew = true

    /// A light check: the folder is read in full only if it appears to have changed.
    func check() {
        if !isReading { start(since: last, qos: .utility) }
    }

    /// Reads the folder in full, then calls `then` once the result is showing.
    /// A new trail replaces any reading of the old one.
    func read(trail newTrail: [String]? = nil, then: (() -> Void)? = nil) {
        if let newTrail, newTrail != trail {
            cancel()
            trail = newTrail
        }
        if let then { waiting.append(then) }
        if isReading { readAgain = true } else { start(since: nil, qos: .userInitiated) }
    }

    /// Forgets the folder and any reading of it, for when the module lists something else.
    func reset() {
        cancel()
        trail = []
        last = nil
        isNew = true
    }

    private func cancel() {
        generation += 1
        isReading = false
        readAgain = false
        waiting = []
    }

    private func start(since stamp: FolderReading.Stamp?, qos: DispatchQoS.QoSClass) {
        isReading = true
        let (module, trail, visible, current) = (self.module(), self.trail, self.visible(), generation)
        DispatchQueue.global(qos: qos).async { [weak self] in
            let reading = FolderReading.read(module, trail: trail, visible: visible, since: stamp)
            DispatchQueue.main.async { self?.finish(reading, generation: current) }
        }
    }

    private func finish(_ reading: FolderReading, generation: Int) {
        guard generation == self.generation else { return }
        isReading = false
        let matches = reading.matches(module())
        if matches {
            trail = reading.trail
            last = reading.stamp
            isNew = false
            show(reading)
        }
        // Showing a reading can ask for another one.
        guard generation == self.generation, !isReading else { return }
        if readAgain || !matches {
            readAgain = false
            start(since: nil, qos: .userInitiated)
            return
        }
        let callbacks = waiting
        waiting = []
        callbacks.forEach { $0() }
    }
}
