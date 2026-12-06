import AppKit

final class ModuleSearch: NSObject, NSSearchFieldDelegate {
    struct Source {
        let moduleID: UUID
        let module: String
        let folder: URL?
        let shortcuts: [URL]
    }

    struct Result {
        let moduleID: UUID
        let module: String
        let url: URL
        let folderTrail: [String]
    }

    private let sources: [Source]
    private let queue = OperationQueue()
    private var search: BlockOperation?
    private let field = NSSearchField()
    private let choices = NSPopUpButton(frame: .zero, pullsDown: false)
    private var shown: [Result] = []
    private weak var showButton: NSButton?

    init(sources: [Source]) {
        self.sources = sources
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInitiated
    }

    func pick() -> Result? {
        let alert = NSAlert()
        alert.messageText = "Find a File"
        let open = alert.addButton(withTitle: "Show in Module")
        showButton = open
        alert.addButton(withTitle: "Cancel")
        let content = NSView(frame: CGRect(x: 0, y: 0, width: 490, height: 64))
        field.frame = CGRect(x: 0, y: 39, width: 490, height: 23)
        field.placeholderString = "File or folder name"
        field.delegate = self
        choices.frame = CGRect(x: 0, y: 4, width: 490, height: 26)
        choices.setAccessibilityLabel("Matching files")
        content.addSubview(field)
        content.addSubview(choices)
        alert.accessoryView = content
        alert.window.initialFirstResponder = field
        update()
        defer { search?.cancel() }
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn, shown.indices.contains(choices.indexOfSelectedItem) else { return nil }
        return shown[choices.indexOfSelectedItem]
    }

    func controlTextDidChange(_ notification: Notification) { update() }

    private func update() {
        search?.cancel()
        shown = []
        showButton?.isEnabled = false
        choices.removeAllItems()
        choices.addItem(withTitle: "Searching…")
        choices.isEnabled = false
        let query = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let sources = sources
        let job = BlockOperation()
        job.addExecutionBlock { [weak self, weak job] in
            guard let job else { return }
            let results = Self.find(in: sources, matching: query) { job.isCancelled }
            RunLoop.main.perform(inModes: [.common, .modalPanel]) { [weak self, weak job] in
                guard let self, let job, self.search === job, !job.isCancelled else { return }
                self.present(results)
            }
        }
        search = job
        queue.addOperation(job)
    }

    static func find(in sources: [Source], matching query: String, cancelled: () -> Bool = { false }) -> [Result] {
        let limit = 150
        var matches: [Result] = []
        for source in sources {
            if cancelled() { return [] }
            let matchesName: (URL) -> Bool = { query.isEmpty || $0.lastPathComponent.localizedStandardContains(query) }
            var found: [Result] = []
            if let root = source.folder, let linked = try? LinkedFolder(url: root) {
                var pending: [(URL, [String])] = [(linked.url, [])]
                while let (directory, trail) = pending.popLast(), found.count < limit {
                    if cancelled() { return [] }
                    guard let items = try? LinkedFolder(url: directory).contents() else { continue }
                    for item in items {
                        if cancelled() { return [] }
                        if matchesName(item) {
                            found.append(Result(moduleID: source.moduleID, module: source.module, url: item, folderTrail: trail))
                            if found.count == limit { break }
                        }
                        if !query.isEmpty, let child = LinkedFolder.browsingChild(named: item.lastPathComponent, in: directory) {
                            pending.append((child, trail + [item.lastPathComponent]))
                        }
                    }
                }
            } else if source.folder == nil {
                found = source.shortcuts.lazy.filter(matchesName).prefix(limit).map {
                    Result(moduleID: source.moduleID, module: source.module, url: $0, folderTrail: [])
                }
            }
            matches += found
        }
        return Array(matches.sorted {
            let names = $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent)
            if names == .orderedSame {
                return $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending
            }
            return names == .orderedAscending
        }.prefix(limit))
    }

    private func present(_ results: [Result]) {
        shown = results
        showButton?.isEnabled = !shown.isEmpty
        choices.removeAllItems()
        choices.isEnabled = !shown.isEmpty
        if shown.isEmpty { choices.addItem(withTitle: "No matching files"); return }
        for result in shown {
            let parent = (result.url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
            let item = NSMenuItem(title: "\(result.url.lastPathComponent) — \(result.module) · \(parent)", action: nil, keyEquivalent: "")
            item.toolTip = result.url.path
            choices.menu?.addItem(item)
        }
        choices.selectItem(at: 0)
    }
}
