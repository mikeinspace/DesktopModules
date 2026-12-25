import AppKit

/// A small form for cards whose text doesn't fit in the card itself.
@MainActor
enum CardPrompt {
    struct Field {
        let label: String
        var value = ""
        var lines = 1
    }

    /// Hands over the trimmed answers in order. `accept` returns what to say when they won't do, and the form
    /// opens again with them filled in. `ended` runs once the form has closed, also after Cancel.
    static func ask(_ title: String, note: String = "", confirm: String = "Save", fields: [Field],
                    ended: () -> Void = {}, accept: ([String]) -> String?) {
        defer { ended() }
        var note = note
        var fields = fields
        while let answers = answers(title, note: note, confirm: confirm, fields: fields) {
            guard let problem = accept(answers) else { return }
            note = problem
            for index in fields.indices { fields[index].value = answers[index] }
        }
    }

    private static func answers(_ title: String, note: String, confirm: String, fields: [Field]) -> [String]? {
        let width: CGFloat = 280
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        var readers: [() -> String] = []
        var first: NSView?
        var height: CGFloat = 0
        for field in fields {
            let label = NSTextField(labelWithString: field.label)
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
            let input: NSView
            let inputHeight: CGFloat
            if field.lines > 1 {
                let scroll = NSTextView.scrollableTextView()
                scroll.borderType = .bezelBorder
                if let text = scroll.documentView as? NSTextView {
                    text.isRichText = false
                    text.font = .systemFont(ofSize: NSFont.systemFontSize)
                    text.string = field.value
                    readers.append { text.string }
                }
                input = scroll
                inputHeight = CGFloat(field.lines) * 17 + 8
            } else {
                let text = NSTextField(string: field.value)
                readers.append { text.stringValue }
                input = text
                inputHeight = 24
            }
            input.setAccessibilityLabel(field.label)
            input.translatesAutoresizingMaskIntoConstraints = false
            input.widthAnchor.constraint(equalToConstant: width).isActive = true
            input.heightAnchor.constraint(equalToConstant: inputHeight).isActive = true
            stack.addArrangedSubview(label)
            stack.addArrangedSubview(input)
            stack.setCustomSpacing(10, after: input)
            height += 16 + 5 + inputHeight + 10
            if first == nil { first = input }
        }
        stack.frame = CGRect(x: 0, y: 0, width: width, height: height)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = note
        alert.accessoryView = stack
        alert.addButton(withTitle: confirm)
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = first
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return readers.map { $0().trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}
