import Foundation

/// The preferences that travel in a backup with the layout: workspaces, Island and card settings,
/// radio stations, rubber stamps and anything else a card saves. New cards are covered without a list to update.
struct BackupSettings {
    let defaults: UserDefaults
    let domain: String

    init(defaults: UserDefaults = .standard, domain: String = Bundle.main.bundleIdentifier ?? "local.desktopmodules.app") {
        self.defaults = defaults
        self.domain = domain
    }

    /// Leaves out what macOS and Sparkle keep in the same place, downloaded readings, the update check's own record
    /// and the pages open in the Web Browser card.
    static func belongs(_ key: String) -> Bool {
        let passing = ["NS", "Apple", "com.apple.", "SU", "IslandWeatherLast", "IslandBitcoinLast-", "PreviewLast", "BrowserTab"]
        return !passing.contains { key.hasPrefix($0) }
    }

    private var saved: [String: Any] { defaults.persistentDomain(forName: domain) ?? [:] }

    func capture() throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: saved.filter { Self.belongs($0.key) }, format: .binary, options: 0)
    }

    static func read(_ data: Data) throws -> [String: Any] {
        guard let values = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return values.filter { belongs($0.key) }
    }

    /// Returns to the backup's settings. One it doesn't hold was at its default, so it goes back to that.
    func restore(_ values: [String: Any]) {
        let kept = saved.filter { !Self.belongs($0.key) }
        defaults.setPersistentDomain(kept.merging(values.filter { Self.belongs($0.key) }) { $1 }, forName: domain)
    }

    /// Points saved file locations at this Mac's folders, as modules do.
    static func remapping(_ values: [String: Any], _ transform: (FileLink) -> FileLink) -> [String: Any] {
        func moved(_ path: String) -> String {
            path.hasPrefix("/") ? transform(FileLink(url: URL(fileURLWithPath: path), captureBookmark: false)).path : path
        }
        var result = values
        for key in ["SahurMusicPath", "StackReaderPath"] {
            if let path = values[key] as? String { result[key] = moved(path) }
        }
        if let paths = values["StackReaderRecents"] as? [String] { result["StackReaderRecents"] = paths.map(moved) }
        for key in ["ShelfLaunch", "ShelfPhotos"] {
            if let data = values[key] as? Data, let links = try? JSONDecoder().decode([FileLink].self, from: data),
               let updated = try? JSONEncoder().encode(links.map(transform)) { result[key] = updated }
        }
        return result
    }
}
