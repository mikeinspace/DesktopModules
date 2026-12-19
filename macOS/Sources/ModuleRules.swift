import AppKit
import UniformTypeIdentifiers

struct ModuleRules: Codable, Equatable {
    var kind = "All"
    var name = ""
    var tag = ""
    var days = 0
    static let kinds = ["All", "Images", "Documents", "Videos", "Audio", "Folders", "Opened This Week"]
    func matches(_ url: URL, values: URLResourceValues, now: Date) -> Bool {
        if !name.isEmpty && !url.lastPathComponent.localizedCaseInsensitiveContains(name) { return false }
        if !tag.isEmpty
            && !(values.tagNames ?? []).contains(where: { $0.localizedCaseInsensitiveCompare(tag) == .orderedSame }
            )
        {
            return false
        }
        if days > 0
            && (values.contentModificationDate ?? .distantPast) < now.addingTimeInterval(-Double(days) * 86400)
        {
            return false
        }
        let type: UTType
        if values.isDirectory == true {
            type = .folder
        } else {
            type = UTType(filenameExtension: url.pathExtension) ?? .data
        }
        switch kind {
        case "Opened This Week": return values.isDirectory != true && (values.contentAccessDate ?? .distantPast) >= now.addingTimeInterval(-604800)
        case "Images": return type.conforms(to: .image)
        case "Videos": return type.conforms(to: .movie)
        case "Audio": return type.conforms(to: .audio)
        case "Folders": return values.isDirectory == true
        case "Documents":
            guard values.isDirectory != true else { return false }
            return type.conforms(to: .text) || type.conforms(to: .pdf)
                || ["txt", "md", "csv", "pdf", "doc", "docx", "pages", "numbers", "xlsx", "pptx", "key", "odt", "rtf"].contains(
                    url.pathExtension.lowercased())
        default: return true
        }
    }

    func edit() -> ModuleRules? {
        let alert = NSAlert()
        alert.messageText = "Smart module"
        alert.informativeText =
            "Show items that match all rules in the current folder. Leave fields empty to match everything."
        let picker = NSPopUpButton()
        picker.addItems(withTitles: Self.kinds)
        picker.selectItem(withTitle: kind)
        let fields = [name, tag, days == 0 ? "" : String(days)].map { NSTextField(string: $0) }
        let grid = NSGridView(
            views: zip(
                ["Type", "Name contains", "Finder tag", "Modified in last (days)"], [picker] + fields as [NSView]
            ).map { [NSTextField(labelWithString: $0.0), $0.1] })
        grid.column(at: 1).width = 185
        grid.rowSpacing = 9
        grid.frame.size = grid.fittingSize
        alert.accessoryView = grid
        alert.addButton(withTitle: "Apply")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return ModuleRules(
            kind: picker.titleOfSelectedItem ?? "All", name: fields[0].stringValue, tag: fields[1].stringValue,
            days: max(0, fields[2].integerValue))
    }
}

extension DesktopModule {
    func visibleItems(_ urls: [URL], now: Date = Date()) -> [URL] {
        guard rules != nil || sortColumn != nil else { return urls }
        var keys: Set<URLResourceKey> = [
            .fileSizeKey, .isDirectoryKey, .contentModificationDateKey,
        ]
        if sortColumn == "Kind" { keys.insert(.localizedTypeDescriptionKey) }
        if sortColumn == "Last Opened" || rules?.kind == "Opened This Week" { keys.insert(.contentAccessDateKey) }
        if rules?.tag.isEmpty == false { keys.insert(.tagNamesKey) }
        var values = urls.map {
            ($0, (try? URL(fileURLWithPath: $0.path).resourceValues(forKeys: keys)) ?? URLResourceValues())
        }
        if let rules { values = values.filter { rules.matches($0.0, values: $0.1, now: now) } }
        if let sortColumn {
            values.sort { a, b in
                let reverse = descending == true
                let (left, right) = reverse ? (b, a) : (a, b)
                if sortColumn == "Last Opened", left.1.contentAccessDate != right.1.contentAccessDate {
                    return (left.1.contentAccessDate ?? .distantPast) < (right.1.contentAccessDate ?? .distantPast)
                }
                if sortColumn == "Kind" {
                    let order = (left.1.localizedTypeDescription ?? "—").localizedStandardCompare(right.1.localizedTypeDescription ?? "—")
                    if order != .orderedSame { return order == .orderedAscending }
                }
                if sortColumn == "Size", left.1.fileSize != right.1.fileSize {
                    return (left.1.fileSize ?? -1) < (right.1.fileSize ?? -1)
                }
                if sortColumn == "Modified", left.1.contentModificationDate != right.1.contentModificationDate {
                    return (left.1.contentModificationDate ?? .distantPast)
                        < (right.1.contentModificationDate ?? .distantPast)
                }
                return left.0.lastPathComponent.localizedStandardCompare(right.0.lastPathComponent)
                    == .orderedAscending
            }
        }
        return values.map { $0.0 }
    }
}

struct WorkspacePlacement: Codable {
    let id: UUID
    let frame: CGRect
    let stack: ModuleStackMembership?
    let collapsed: Bool?
    init(_ module: DesktopModule) {
        id = module.id
        frame = module.frame
        stack = module.stack
        collapsed = module.collapsed
    }
}
