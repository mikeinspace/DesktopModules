import AppKit

final class ModuleSearch: NSObject, NSSearchFieldDelegate {
    struct Result {
        let moduleID: UUID
        let module: String
        let url: URL
    }

    private let results: [Result]
    private let field = NSSearchField()
    private let choices = NSPopUpButton(frame: .zero, pullsDown: false)
    private var shown: [Result] = []

    init(results: [Result]) {
        self.results = results.sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
    }

    func pick() -> Result? {
        let alert = NSAlert()
        alert.messageText = "Find a File"
        let open = alert.addButton(withTitle: "Show in Module")
        alert.addButton(withTitle: "Cancel")
        let content = NSView(frame: CGRect(x: 0, y: 0, width: 335, height: 64))
        field.frame = CGRect(x: 0, y: 39, width: 335, height: 23)
        field.placeholderString = "File or folder name"
        field.delegate = self
        choices.frame = CGRect(x: 0, y: 4, width: 335, height: 26)
        choices.setAccessibilityLabel("Matching files")
        content.addSubview(field)
        content.addSubview(choices)
        alert.accessoryView = content
        alert.window.initialFirstResponder = field
        update()
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn, open.isEnabled, shown.indices.contains(choices.indexOfSelectedItem) else { return nil }
        return shown[choices.indexOfSelectedItem]
    }

    func controlTextDidChange(_ notification: Notification) { update() }

    private func update() {
        let query = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        shown = Array(results.lazy.filter { query.isEmpty || $0.url.lastPathComponent.localizedStandardContains(query) }.prefix(150))
        choices.removeAllItems()
        choices.isEnabled = !shown.isEmpty
        if shown.isEmpty { choices.addItem(withTitle: "No matching files"); return }
        for result in shown {
            let item = NSMenuItem(title: "\(result.url.lastPathComponent)    —    \(result.module)", action: nil, keyEquivalent: "")
            item.toolTip = result.url.path
            choices.menu?.addItem(item)
        }
        choices.selectItem(at: 0)
    }
}
