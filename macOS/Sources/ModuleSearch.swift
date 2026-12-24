import AppKit

/// Finds files by name in the folders and shortcuts that modules show.
enum ModuleSearch {
    static let limit = 150

    struct Source {
        let moduleID: UUID
        let module: String
        let folder: URL?
        let shortcuts: [URL]
        var tint: NSColor = .secondaryLabelColor
    }

    struct Result {
        let moduleID: UUID
        let module: String
        let url: URL
        let folderTrail: [String]
        var tint: NSColor = .secondaryLabelColor
        var place: String { ([module] + folderTrail).joined(separator: " › ") }
    }

    static func find(in sources: [Source], matching query: String, cancelled: () -> Bool = { false }) -> [Result] {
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
                            found.append(Result(moduleID: source.moduleID, module: source.module, url: item, folderTrail: trail, tint: source.tint))
                            if found.count == limit { break }
                        }
                        if !query.isEmpty, let child = LinkedFolder.browsingChild(named: item.lastPathComponent, in: directory) {
                            pending.append((child, trail + [item.lastPathComponent]))
                        }
                    }
                }
            } else if source.folder == nil {
                found = source.shortcuts.lazy.filter(matchesName).prefix(limit).map {
                    Result(moduleID: source.moduleID, module: source.module, url: $0, folderTrail: [], tint: source.tint)
                }
            }
            matches += found
        }
        let ordered = matches.sorted {
            let names = $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent)
            if names == .orderedSame {
                return $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending
            }
            return names == .orderedAscending
        }
        // Names that start with the query come first.
        let starts: (Result) -> Bool = {
            $0.url.lastPathComponent.range(of: query, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil
        }
        return Array((ordered.filter(starts) + ordered.filter { !starts($0) }).prefix(limit))
    }
}
