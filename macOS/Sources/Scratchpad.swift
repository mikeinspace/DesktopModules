import AppKit

private extension NSAttributedString.Key {
    static let scratchpadReference = NSAttributedString.Key("DesktopModulesScratchpadFile")
}

struct ScratchpadNote: Codable {
    struct Reference: Codable {
        let location: Int
        let length: Int
        let file: FileLink
    }

    var text = ""
    var references: [Reference] = []

    init() {}

    init(_ content: NSAttributedString) {
        text = content.string
        content.enumerateAttribute(.scratchpadReference, in: NSRange(location: 0, length: content.length)) { value, range, _ in
            if let data = value as? Data, let file = try? JSONDecoder().decode(FileLink.self, from: data) {
                references.append(Reference(location: range.location, length: range.length, file: file))
            }
        }
    }

    func attributedText(using attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let content = NSMutableAttributedString(string: text, attributes: attributes)
        for reference in references {
            guard reference.location >= 0, reference.location <= content.length, reference.length > 0,
                  reference.length <= content.length - reference.location,
                  let linkAttributes = Self.attributes(for: reference.file) else { continue }
            content.addAttributes(linkAttributes, range: NSRange(location: reference.location, length: reference.length))
        }
        return content
    }

    static func attributes(for file: FileLink) -> [NSAttributedString.Key: Any]? {
        guard let data = try? JSONEncoder().encode(file) else { return nil }
        return [.link: URL(fileURLWithPath: file.path), .scratchpadReference: data]
    }
}

struct ModuleScratchpad: Codable {
    var isOpen = false
    var width: CGFloat = 226
    var height: CGFloat = 128
    var note = ScratchpadNote()
    var color: ModuleBackground.Color?
}

private enum ScratchpadDrop {
    static func operation(for info: NSDraggingInfo) -> NSDragOperation {
        guard info.draggingPasteboard.availableType(from: [.fileURL]) != nil else { return [] }
        return [.link, .copy, .generic].first(where: { info.draggingSourceOperationMask.contains($0) }) ?? []
    }

    static func files(in info: NSDraggingInfo) -> [URL] {
        info.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                           options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }
}

private func scratchpadMarker(in text: NSString, at location: Int) -> String? {
    guard location >= 0, location < text.length else { return nil }
    let character = text.substring(with: NSRange(location: location, length: 1))
    return character == "☐" || character == "☑" ? character : nil
}

final class ScratchpadTextView: NSTextView {
    var onDropHighlight: ((Bool) -> Void)?
    var onDropFiles: (([URL], Int) -> Bool)?
    var onClickMarker: ((Int) -> Bool)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var needsPanelToBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .shift, .control, .option])
        let key = event.charactersIgnoringModifiers?.lowercased()
        if key == "z", modifiers == .command || modifiers == [.command, .shift] {
            breakUndoCoalescing()
            if modifiers.contains(.shift) { undoManager?.redo() }
            else { undoManager?.undo() }
            return true
        }
        if modifiers == .command {
            switch key {
            case "a": selectAll(nil)
            case "c": copy(nil)
            case "x": cut(nil)
            case "v": paste(nil)
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func paste(_ sender: Any?) {
        breakUndoCoalescing()
        pasteAsPlainText(sender)
        breakUndoCoalescing()
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        for rect in checkboxCursorRects() {
            addCursorRect(rect, cursor: .arrow)
        }
    }

    func checkboxCursorRects() -> [NSRect] {
        let text = string as NSString
        let viewport = visibleRect
        guard text.length > 0, !viewport.isEmpty, let layoutManager, let textContainer else { return [] }
        let origin = textContainerOrigin
        let visibleGlyphs = layoutManager.glyphRange(forBoundingRect: viewport.offsetBy(dx: -origin.x, dy: -origin.y),
                                                     in: textContainer)
        let visibleCharacters = layoutManager.characterRange(forGlyphRange: visibleGlyphs, actualGlyphRange: nil)
        guard visibleCharacters.length > 0, visibleCharacters.location < text.length else { return [] }
        var line = text.lineRange(for: NSRange(location: visibleCharacters.location, length: 0))
        var rectangles: [NSRect] = []
        while line.length > 0, line.location < NSMaxRange(visibleCharacters) {
            if scratchpadMarker(in: text, at: line.location) != nil {
                let glyph = layoutManager.glyphRange(forCharacterRange: NSRange(location: line.location, length: 1),
                                                     actualCharacterRange: nil)
                let rect = layoutManager.boundingRect(forGlyphRange: glyph, in: textContainer)
                    .offsetBy(dx: origin.x, dy: origin.y).intersection(viewport)
                if !rect.isEmpty { rectangles.append(rect) }
            }
            let next = NSMaxRange(line)
            guard next < text.length else { break }
            line = text.lineRange(for: NSRange(location: next, length: 0))
        }
        return rectangles
    }

    override func didChangeText() {
        super.didChangeText()
        window?.invalidateCursorRects(for: self)
    }

    override func mouseDown(with event: NSEvent) {
        if let layoutManager, let textContainer, let onClickMarker, layoutManager.numberOfGlyphs > 0 {
            let point = convert(event.locationInWindow, from: nil)
            let textPoint = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
            let glyph = layoutManager.glyphIndex(for: textPoint, in: textContainer)
            if glyph < layoutManager.numberOfGlyphs,
               layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
                .contains(textPoint), onClickMarker(layoutManager.characterIndexForGlyph(at: glyph)) {
                return
            }
        }
        super.mouseDown(with: event)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        sender.draggingPasteboard.availableType(from: [.fileURL]) == nil
            ? super.draggingEntered(sender) : draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingPasteboard.availableType(from: [.fileURL]) != nil else {
            return super.draggingUpdated(sender)
        }
        let operation = ScratchpadDrop.operation(for: sender)
        onDropHighlight?(!operation.isEmpty)
        return operation
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onDropHighlight?(false)
        super.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if sender.draggingPasteboard.availableType(from: [.fileURL]) != nil {
            return !ScratchpadDrop.operation(for: sender).isEmpty
        }
        return super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard sender.draggingPasteboard.availableType(from: [.fileURL]) != nil else {
            return super.performDragOperation(sender)
        }
        onDropHighlight?(false)
        let point = convert(sender.draggingLocation, from: nil)
        let index = characterIndexForInsertion(at: point)
        return onDropFiles?(ScratchpadDrop.files(in: sender), index) ?? false
    }
}

private final class ScratchpadColorWell: NSColorWell {
    private static let wheel = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
        NSColor(srgbRed: 0.70, green: 0.72, blue: 0.76, alpha: 1).setFill()
        NSBezierPath(ovalIn: rect).fill()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        for angle in stride(from: 0, to: 360, by: 6) {
            let sector = NSBezierPath()
            sector.move(to: center)
            sector.appendArc(withCenter: center, radius: 6.1,
                             startAngle: CGFloat(angle - 1), endAngle: CGFloat(angle + 7))
            sector.close()
            NSColor(hue: CGFloat(angle) / 360, saturation: 0.78, brightness: 0.95, alpha: 1).setFill()
            sector.fill()
        }
        return true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let size = Self.wheel.size
        Self.wheel.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
                        from: .zero, operation: .sourceOver, fraction: 1)
    }
}

final class ScratchpadView: NSView, NSTextViewDelegate {
    var onChange: ((ScratchpadNote) -> Void)?
    var onColorChange: ((ModuleBackground.Color?) -> Void)?
    private let editor: ScratchpadTextView
    private let status = NSTextField(labelWithString: "")
    private let title = NSTextField(labelWithString: "Scratchpad")
    private let colorWell = ScratchpadColorWell(frame: .zero)
    private let header = NSView()
    private let rule = NSView()
    private static let yellow = NSColor(srgbRed: 1, green: 0.94, blue: 0.69, alpha: 1)
    private var paper = yellow
    private var appliedColor: ModuleBackground.Color?
    private var ink = NSColor.black
    private let noteUndo = UndoManager()
    private var draggingFiles = false
    private var isEmpty = true

    private var plainAttributes: [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: ink]
    }

    override init(frame: CGRect) {
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(containerSize: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        layout.addTextContainer(container)
        editor = ScratchpadTextView(frame: .zero, textContainer: container)
        super.init(frame: frame)
        appearance = NSAppearance(named: .aqua)
        wantsLayer = true
        registerForDraggedTypes([.fileURL])
        editor.registerForDraggedTypes([.fileURL])
        editor.delegate = self
        editor.isRichText = true
        editor.allowsUndo = true
        editor.importsGraphics = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.drawsBackground = false
        editor.isHorizontallyResizable = false
        editor.isVerticallyResizable = true
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainerInset = NSSize(width: 4, height: 4)
        editor.font = .systemFont(ofSize: 13)
        editor.textColor = .labelColor
        editor.linkTextAttributes = [.foregroundColor: NSColor.linkColor,
                                     .underlineStyle: NSUnderlineStyle.single.rawValue]
        editor.setAccessibilityLabel("Scratchpad note")
        editor.onDropHighlight = { [weak self] in self?.setDropHighlight($0) }
        editor.onDropFiles = { [weak self] in self?.insertFileLinks($0, at: $1) ?? false }
        editor.onClickMarker = { [weak self] in self?.toggleMarker(at: $0) ?? false }

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.documentView = editor
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let checklist = NSButton(image: NSImage(systemSymbolName: "checklist", accessibilityDescription: "Checklist") ?? NSImage(),
                                  target: self, action: #selector(toggleChecklist))
        checklist.isBordered = false
        checklist.toolTip = "Add or toggle a checklist item"
        title.font = NSFont(name: "Noteworthy-Bold", size: 17) ?? .systemFont(ofSize: 17, weight: .semibold)
        title.lineBreakMode = .byTruncatingTail
        status.font = .systemFont(ofSize: 10)
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        header.wantsLayer = true
        rule.wantsLayer = true
        colorWell.colorWellStyle = .minimal
        colorWell.appearance = NSAppearance(named: .aqua)
        colorWell.target = self
        colorWell.action = #selector(changeColor)
        colorWell.pulldownTarget = self
        colorWell.pulldownAction = #selector(showColorWheel)
        colorWell.isContinuous = true
        colorWell.supportsAlpha = false
        colorWell.toolTip = "Scratchpad color"
        colorWell.setAccessibilityLabel("Scratchpad color")
        let colorMenu = NSMenu()
        let resetColor = NSMenuItem(title: "Reset Scratchpad Color", action: #selector(resetColor), keyEquivalent: "")
        resetColor.target = self
        colorMenu.addItem(resetColor)
        colorWell.menu = colorMenu
        for view in [header, scroll] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        for view in [title, checklist, colorWell, status, rule] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview(view)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 34),
            rule.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            rule.heightAnchor.constraint(equalToConstant: 1),
            title.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 10),
            title.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            checklist.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            checklist.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -6),
            checklist.widthAnchor.constraint(equalToConstant: 25),
            checklist.heightAnchor.constraint(equalToConstant: 22),
            status.leadingAnchor.constraint(greaterThanOrEqualTo: title.trailingAnchor, constant: 5),
            colorWell.trailingAnchor.constraint(equalTo: checklist.leadingAnchor, constant: -2),
            colorWell.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            colorWell.widthAnchor.constraint(equalToConstant: 26),
            colorWell.heightAnchor.constraint(equalToConstant: 21),
            status.trailingAnchor.constraint(equalTo: colorWell.leadingAnchor, constant: -3),
            status.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3)
        ])
        applyColor(nil)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    func load(_ note: ScratchpadNote) {
        editor.textStorage?.setAttributedString(note.attributedText(using: plainAttributes))
        editor.typingAttributes = plainAttributes
        noteUndo.removeAllActions()
        isEmpty = note.text.isEmpty
        updateStatus()
        updateTextColor()
    }

    func applyColor(_ color: ModuleBackground.Color?) {
        renderColor(color)
        colorWell.color = paper
    }

    private func renderColor(_ color: ModuleBackground.Color?) {
        appliedColor = color
        paper = color?.appKitColor ?? Self.yellow
        let dark = color?.prefersLightText == true
        appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        ink = dark ? .white : .black
        let headerColor = color == nil ? NSColor(srgbRed: 1, green: 0.89, blue: 0.51, alpha: 1)
            : paper.blended(withFraction: 0.12, of: dark ? .black : .white) ?? paper
        header.layer?.backgroundColor = headerColor.cgColor
        rule.layer?.backgroundColor = ink.withAlphaComponent(0.22).cgColor
        title.textColor = ink
        status.textColor = ink
        editor.insertionPointColor = ink
        editor.linkTextAttributes = [.foregroundColor: ink, .underlineStyle: NSUnderlineStyle.single.rawValue]
        editor.typingAttributes = plainAttributes
        updateTextColor()
        needsDisplay = true
    }

    @objc private func showColorWheel() {
        NSApp.activate()
        colorWell.activate(true)
        let panel = NSColorPanel.shared
        panel.mode = .wheel
        panel.isContinuous = true
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func changeColor() {
        guard let color = ModuleBackground.Color(colorWell.color), color != appliedColor else { return }
        renderColor(color)
        onColorChange?(color)
    }

    func endColorEditing() {
        guard colorWell.isActive else { return }
        colorWell.deactivate()
        NSColorPanel.shared.orderOut(nil)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil { endColorEditing() }
        super.viewWillMove(toWindow: newWindow)
    }

    @objc private func resetColor() {
        applyColor(nil)
        onColorChange?(nil)
    }

    private func updateTextColor() {
        guard let length = editor.textStorage?.length, length > 0 else { return }
        editor.layoutManager?.addTemporaryAttribute(.foregroundColor, value: ink,
                                                    forCharacterRange: NSRange(location: 0, length: length))
    }

    func focus() {
        window?.makeKey()
        window?.makeFirstResponder(editor)
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = paper.cgColor
        layer?.cornerRadius = 10
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = draggingFiles ? 2 : 0
        layer?.borderColor = NSColor.controlAccentColor.cgColor
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let operation = ScratchpadDrop.operation(for: sender)
        setDropHighlight(!operation.isEmpty)
        return operation
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { setDropHighlight(false) }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        setDropHighlight(false)
        return insertFileLinks(ScratchpadDrop.files(in: sender), at: (editor.string as NSString).length)
    }

    private func setDropHighlight(_ active: Bool) {
        draggingFiles = active
        needsDisplay = true
        updateStatus()
    }

    private func updateStatus() {
        status.stringValue = draggingFiles ? "Link files" : (isEmpty ? "" : "Saved")
    }

    func undoManager(for view: NSTextView) -> UndoManager? { noteUndo }

    func textViewDidChangeSelection(_ notification: Notification) { editor.typingAttributes = plainAttributes }

    func textDidChange(_ notification: Notification) {
        guard let storage = editor.textStorage else { return }
        editor.typingAttributes = plainAttributes
        updateTextColor()
        isEmpty = storage.length == 0
        onChange?(ScratchpadNote(storage))
        updateStatus()
    }

    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        guard let storage = textView.textStorage, charIndex >= 0, charIndex < storage.length,
              let data = storage.attribute(.scratchpadReference, at: charIndex, effectiveRange: nil) as? Data,
              let file = try? JSONDecoder().decode(FileLink.self, from: data) else { return true }
        if !NSWorkspace.shared.open(file.url) { status.stringValue = "File unavailable" }
        return true
    }

    private func insertFileLinks(_ urls: [URL], at index: Int) -> Bool {
        let length = (editor.string as NSString).length
        let location = index == NSNotFound ? length : min(max(0, index), length)
        let content = NSMutableAttributedString(string: "")
        for item in urls {
            guard let url = try? DesktopFolder.sourceLocation(for: item),
                  let reference = ScratchpadNote.attributes(for: FileLink(url: url)) else { continue }
            let name = url.lastPathComponent
            if content.length > 0 { content.append(NSAttributedString(string: "\n", attributes: plainAttributes)) }
            let attributes = plainAttributes.merging(reference) { _, linkAttribute in linkAttribute }
            content.append(NSAttributedString(string: name, attributes: attributes))
        }
        guard content.length > 0 else { return false }
        let original = editor.string as NSString
        if location > 0, !CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(original.character(at: location - 1)) ?? "a") {
            content.insert(NSAttributedString(string: " ", attributes: plainAttributes), at: 0)
        }
        if location < length, !CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(original.character(at: location)) ?? "a") {
            content.append(NSAttributedString(string: " ", attributes: plainAttributes))
        }
        focus()
        editor.breakUndoCoalescing()
        editor.insertText(content, replacementRange: NSRange(location: location, length: 0))
        editor.breakUndoCoalescing()
        return true
    }

    private func line(at location: Int) -> NSRange {
        let text = editor.string as NSString
        return text.lineRange(for: NSRange(location: min(max(location, 0), text.length), length: 0))
    }

    private func marker(at location: Int) -> String? {
        scratchpadMarker(in: editor.string as NSString, at: location)
    }

    @discardableResult
    private func toggleMarker(at location: Int) -> Bool {
        guard line(at: location).location == location, let marker = marker(at: location) else { return false }
        let selection = editor.selectedRange()
        replace(NSRange(location: location, length: 1), with: marker == "☐" ? "☑" : "☐")
        editor.setSelectedRange(selection)
        return true
    }

    @objc private func toggleChecklist() {
        let selection = editor.selectedRange()
        let position = line(at: selection.location).location
        focus()
        if !toggleMarker(at: position) {
            replace(NSRange(location: position, length: 0), with: "☐ ")
            editor.setSelectedRange(NSRange(location: selection.location + 2, length: selection.length))
        }
    }

    func textView(_ textView: NSTextView, doCommandBy command: Selector) -> Bool {
        guard command == #selector(NSResponder.insertNewline(_:)), editor.selectedRange().length == 0 else { return false }
        let position = editor.selectedRange().location
        let line = line(at: position)
        guard marker(at: line.location) != nil else { return false }
        let text = editor.string as NSString
        guard position > line.location else { return false }
        if text.substring(with: line).dropFirst().trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let content = text.substring(with: line).trimmingCharacters(in: .newlines) as NSString
            replace(NSRange(location: line.location, length: content.length), with: "")
        } else {
            replace(NSRange(location: position, length: 0), with: "\n☐ ")
        }
        return true
    }

    private func replace(_ range: NSRange, with text: String) {
        editor.breakUndoCoalescing()
        editor.insertText(NSAttributedString(string: text, attributes: plainAttributes), replacementRange: range)
        editor.breakUndoCoalescing()
    }
}

final class ScratchpadDivider: NSView {
    var sideBySide = true {
        didSet { window?.invalidateCursorRects(for: self) }
    }
    var onResize: ((CGFloat) -> Void)?
    private var lastPoint = CGPoint.zero

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: sideBySide ? .resizeLeftRight : .resizeUpDown)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { lastPoint = NSEvent.mouseLocation }

    override func mouseDragged(with event: NSEvent) {
        let point = NSEvent.mouseLocation
        onResize?(sideBySide ? lastPoint.x - point.x : point.y - lastPoint.y)
        lastPoint = point
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        let grip = sideBySide
            ? CGRect(x: bounds.midX - 0.5, y: bounds.midY - 13, width: 1, height: 26)
            : CGRect(x: bounds.midX - 13, y: bounds.midY - 0.5, width: 26, height: 1)
        NSBezierPath(roundedRect: grip, xRadius: 0.5, yRadius: 0.5).fill()
    }
}
