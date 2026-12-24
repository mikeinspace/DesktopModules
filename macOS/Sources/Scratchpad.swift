import AppKit
import ImageIO

private extension NSAttributedString.Key {
    static let scratchpadReference = NSAttributedString.Key("DesktopModulesScratchpadFile")
}

struct ScratchpadNote: Codable {
    struct Reference: Codable {
        let location: Int
        let length: Int
        let file: FileLink
    }

    struct InlineImage: Codable {
        var location: Int
        var png: Data
    }
    var images: [InlineImage]?
    var caption: String {
        let line = text.replacingOccurrences(of:"\u{fffc}",with:"Image").split(whereSeparator: { $0.isNewline }).first
        return line.map { String($0.prefix(40)) } ?? "Untitled Note"
    }
    var text = ""
    var references: [Reference] = []

    init() {}

    init(_ content: NSAttributedString) {
        text = content.string
        var attachments = [InlineImage]()
        content.enumerateAttribute(.attachment, in:NSRange(location:0,length:content.length)) { item, range, _ in
            if let data = (item as? NSTextAttachment)?.contents {
                attachments.append(.init(location:range.location,png:data))
            }
        }
        images = attachments.isEmpty ? nil : attachments
        content.enumerateAttribute(.scratchpadReference, in: NSRange(location: 0, length: content.length)) { value, range, _ in
            if let data = value as? Data, let file = try? JSONDecoder().decode(FileLink.self, from: data) {
                references.append(Reference(location: range.location, length: range.length, file: file))
            }
        }
    }

    func attributedText(using attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let content = NSMutableAttributedString(string: text, attributes: attributes)
        for attachment in images ?? [] where attachment.location >= 0 && attachment.location < content.length {
            guard (text as NSString).character(at:attachment.location) == 0xfffc,
                  let image = Self.attachment(attachment.png) else { continue }
            content.addAttribute(.attachment,value:image,range:NSRange(location:attachment.location,length:1))
        }
        for reference in references {
            guard reference.location >= 0, reference.location <= content.length, reference.length > 0,
                  reference.length <= content.length - reference.location,
                  let linkAttributes = Self.attributes(for: reference.file) else { continue }
            content.addAttributes(linkAttributes, range: NSRange(location: reference.location, length: reference.length))
        }
        return content
    }

    static func attachment(_ data:Data) -> NSTextAttachment? {
        guard data.count < 2_000_000, let image = NSImage(data:data), image.size.width > 0 else { return nil }
        let factor = min(1, 122 / max(image.size.width,image.size.height))
        image.size = NSSize(width:image.size.width*factor,height:image.size.height*factor)
        let item = NSTextAttachment(data:data, ofType:"public.png")
        item.image = image
        item.contents = data
        return item
    }

    static func attributes(for file: FileLink) -> [NSAttributedString.Key: Any]? {
        guard let data = try? JSONEncoder().encode(file) else { return nil }
        return [.link: URL(fileURLWithPath: file.path), .scratchpadReference: data]
    }
}

struct ModuleScratchpad: Codable {
    var isOpen = false
    var width: CGFloat = IslandWidth.medium.card
    var height: CGFloat = 128
    var note = ScratchpadNote()
    var otherNotes: [ScratchpadNote]?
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
    var accent = NSColor.controlAccentColor { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        for target in checkboxHitTargets() where dirtyRect.intersects(target.rect) {
            let checked = scratchpadMarker(in: string as NSString, at: target.location) == "☑"
            let rect = CGRect(x: target.rect.midX - 7, y: target.rect.midY - 7, width: 14, height: 14)
            let circle = NSBezierPath(ovalIn: rect)
            if checked {
                accent.setFill()
                circle.fill()
                let mark = NSBezierPath()
                mark.move(to: CGPoint(x: rect.minX + 3.5, y: rect.midY))
                mark.line(to: CGPoint(x: rect.minX + 6, y: rect.midY + 3))
                mark.line(to: CGPoint(x: rect.minX + 10.5, y: rect.minY + 4))
                (ModuleBackground.Color(accent)?.prefersLightText == true ? NSColor.white : NSColor.black).setStroke()
                mark.lineWidth = 1.5
                mark.stroke()
            } else {
                NSColor.secondaryLabelColor.setStroke()
                circle.lineWidth = 1.4
                circle.stroke()
            }
        }
    }

    var onDropHighlight: ((Bool) -> Void)?
    var onDropFiles: (([URL], Int) -> Bool)?
    var onClickMarker: ((Int) -> Bool)?
    private var hoverTrackingArea: NSTrackingArea?
    private var hoveringCheckbox = false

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

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let tracking = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .activeAlways, .mouseMoved, .mouseEnteredAndExited],
                                      owner: self, userInfo: nil)
        addTrackingArea(tracking)
        hoverTrackingArea = tracking
    }

    override func cursorUpdate(with event: NSEvent) {
        if marker(at: convert(event.locationInWindow, from: nil)) != nil {
            hoveringCheckbox = true
            NSCursor.arrow.set()
        } else {
            hoveringCheckbox = false
            super.cursorUpdate(with: event)
        }
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        updateHoverCursor(with: event)
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        updateHoverCursor(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        if event.trackingArea === hoverTrackingArea { hoveringCheckbox = false }
        super.mouseExited(with: event)
    }

    private func updateHoverCursor(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if marker(at: point) != nil {
            hoveringCheckbox = true
            NSCursor.arrow.set()
        } else if hoveringCheckbox {
            hoveringCheckbox = false
            let index = characterIndexForInsertion(at: point)
            let hasLink = textStorage.map {
                index >= 0 && index < $0.length && $0.attribute(.link, at: index, effectiveRange: nil) != nil
            } ?? false
            (hasLink ? NSCursor.pointingHand : NSCursor.iBeam).set()
        }
    }

    private func marker(at point: NSPoint) -> Int? {
        checkboxHitTargets().first { $0.rect.contains(point) }?.location
    }

    func checkboxHitTargets() -> [(rect: NSRect, location: Int)] {
        let text = string as NSString
        let viewport = visibleRect
        guard text.length > 0, !viewport.isEmpty, let layoutManager, let textContainer else { return [] }
        let origin = textContainerOrigin
        let visibleGlyphs = layoutManager.glyphRange(forBoundingRect: viewport.offsetBy(dx: -origin.x, dy: -origin.y),
                                                     in: textContainer)
        let visibleCharacters = layoutManager.characterRange(forGlyphRange: visibleGlyphs, actualGlyphRange: nil)
        guard visibleCharacters.length > 0, visibleCharacters.location < text.length else { return [] }
        var line = text.lineRange(for: NSRange(location: visibleCharacters.location, length: 0))
        var targets: [(rect: NSRect, location: Int)] = []
        while line.length > 0, line.location < NSMaxRange(visibleCharacters) {
            if scratchpadMarker(in: text, at: line.location) != nil {
                let glyph = layoutManager.glyphRange(forCharacterRange: NSRange(location: line.location, length: 1),
                                                     actualCharacterRange: nil)
                let rect = layoutManager.boundingRect(forGlyphRange: glyph, in: textContainer)
                    .offsetBy(dx: origin.x, dy: origin.y).insetBy(dx: -1, dy: 0).intersection(viewport)
                if !rect.isEmpty { targets.append((rect, line.location)) }
            }
            let next = NSMaxRange(line)
            guard next < text.length else { break }
            line = text.lineRange(for: NSRange(location: next, length: 0))
        }
        return targets
    }

    override func didChangeText() {
        super.didChangeText()
        window?.invalidateCursorRects(for: self)
    }

    override func mouseDown(with event: NSEvent) {
        if let marker = marker(at: convert(event.locationInWindow, from: nil)), onClickMarker?(marker) == true { return }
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

private final class ScratchpadColorButton: KeyStopButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The band above the note. While it has an action, a click anywhere outside its buttons runs it.
private final class ScratchpadHeader: NSView {
    var onClick: (() -> Void)?
    override var mouseDownCanMoveWindow: Bool { onClick == nil && super.mouseDownCanMoveWindow }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { onClick != nil }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return onClick == nil || hit == nil || hit is NSButton ? hit : self
    }

    override func mouseDown(with event: NSEvent) {
        if onClick == nil { super.mouseDown(with: event) }
    }

    override func mouseUp(with event: NSEvent) {
        guard let onClick else { return super.mouseUp(with: event) }
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() }
    }
}

private let stickyColors: [(name: String, hex: UInt32)] = [
    ("Butter Yellow", 0xfff0a8), ("Baby Blue", 0xcbe7ff), ("Mint", 0xd3f4e4),
    ("Pistachio", 0xe2edc1), ("Lavender", 0xe7ddfa), ("Ballet Pink", 0xf9d7e9),
    ("Peach", 0xffddc9), ("Sea Glass", 0xd1f2f1), ("Periwinkle", 0xdee3ff), ("Cream", 0xf6edd8)
]

final class ScratchpadView: NSView, NSTextViewDelegate {
    var onChange: ((ScratchpadNote) -> Void)?
    var onColorChange: ((ModuleBackground.Color?) -> Void)?
    /// Shows or hides the note below the header. Only full screen sets it.
    var onToggleCollapsed: (() -> Void)? {
        didSet {
            header.onClick = onToggleCollapsed
            updateCollapse()
        }
    }
    var isCollapsed = false { didSet { if isCollapsed != oldValue { updateCollapse() } } }
    static let headerHeight: CGFloat = 34
    private let editor: ScratchpadTextView
    private let scroll = NSScrollView()
    private let status = NSTextField(labelWithString: "")
    private let title = NSTextField(labelWithString: "Scratchpad")
    private let checklist = ScratchpadColorButton(frame: .zero)
    private let colorButton = ScratchpadColorButton(frame: .zero)
    private let palette = NSPopover()
    private let header = ScratchpadHeader()
    private let chevron = ScratchpadColorButton(frame: .zero)
    private static let yellow = NSColor(srgbRed: 1, green: 0.94, blue: 0.69, alpha: 1)
    private static let checkboxFont = NSFont(name: "AppleSymbols", size: 21) ?? .systemFont(ofSize: 21)
    private static var bodyFont: NSFont { .systemFont(ofSize: Readability.shared.text(13)) }
    private var paper = yellow
    private var appliedColor: ModuleBackground.Color?
    private var theme: ModuleTheme?
    private var ink = NSColor.black
    private let noteUndo = UndoManager()
    private var draggingFiles = false
    private var isEmpty = true

    private var plainAttributes: [NSAttributedString.Key: Any] {
        [.font: Self.bodyFont, .foregroundColor: ink]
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
        editor.font = Self.bodyFont
        editor.textColor = .labelColor
        editor.linkTextAttributes = [.foregroundColor: NSColor.linkColor,
                                     .underlineStyle: NSUnderlineStyle.single.rawValue]
        editor.setAccessibilityLabel("Scratchpad note")
        editor.onDropHighlight = { [weak self] in self?.setDropHighlight($0) }
        editor.onDropFiles = { [weak self] in self?.insertFileLinks($0, at: $1) ?? false }
        editor.onClickMarker = { [weak self] in self?.toggleMarker(at: $0) ?? false }

        scroll.drawsBackground = false
        scroll.documentView = editor
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        checklist.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Checklist")
        checklist.target = self
        checklist.action = #selector(toggleChecklist)
        checklist.isBordered = false
        checklist.toolTip = "Add or toggle a checklist item"
        title.font = .systemFont(ofSize: Readability.shared.text(13), weight: .semibold)
        title.lineBreakMode = .byTruncatingTail
        status.font = .systemFont(ofSize: Readability.shared.text(11))
        status.textColor = .secondaryLabelColor
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        header.wantsLayer = true
        colorButton.image = NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: "Scratchpad colors")
        colorButton.imagePosition = .imageOnly
        colorButton.isBordered = false
        colorButton.target = self
        colorButton.action = #selector(showColorPalette)
        colorButton.toolTip = "Scratchpad colors"
        colorButton.setAccessibilityLabel("Scratchpad colors")
        chevron.imagePosition = .imageOnly
        chevron.isBordered = false
        chevron.target = self
        chevron.action = #selector(toggleCollapsed)
        palette.behavior = .transient
        for view in [header, scroll, status] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        for view in [title, chevron, checklist, colorButton] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview(view)
        }
        // A collapsed note is only as tall as its header.
        let scrollBottom = scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -24)
        scrollBottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor),
            header.leadingAnchor.constraint(equalTo: leadingAnchor),
            header.trailingAnchor.constraint(equalTo: trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: Self.headerHeight),
            title.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 10),
            title.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            chevron.leadingAnchor.constraint(equalTo: title.trailingAnchor, constant: 2),
            chevron.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 20),
            chevron.heightAnchor.constraint(equalToConstant: 22),
            checklist.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            checklist.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -6),
            checklist.widthAnchor.constraint(equalToConstant: 25),
            checklist.heightAnchor.constraint(equalToConstant: 22),
            title.trailingAnchor.constraint(lessThanOrEqualTo: colorButton.leadingAnchor, constant: -3),
            colorButton.trailingAnchor.constraint(equalTo: checklist.leadingAnchor, constant: -2),
            colorButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            colorButton.widthAnchor.constraint(equalToConstant: 26),
            colorButton.heightAnchor.constraint(equalToConstant: 22),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            scrollBottom,
            status.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            status.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        ])
        applyAppearance(theme: nil, color: nil)
        updateCollapse()
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    func insertImage(_ url:URL) -> Bool {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways:true, kCGImageSourceCreateThumbnailWithTransform:true,
                       kCGImageSourceThumbnailMaxPixelSize:360] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let preview = CGImageSourceCreateThumbnailAtIndex(source,0,options),
              let data = NSBitmapImageRep(cgImage:preview).representation(using:.png,properties:[:]),
              let attachment = ScratchpadNote.attachment(data) else { return false }
        editor.insertText(NSAttributedString(attachment:attachment),replacementRange:editor.selectedRange())
        return true
    }

    /// Applies a new text size without touching the note, its selection or its undo history.
    func refreshReadability() {
        title.font = .systemFont(ofSize: Readability.shared.text(13), weight: .semibold)
        status.font = .systemFont(ofSize: Readability.shared.text(11))
        if let storage = editor.textStorage, storage.length > 0 {
            storage.addAttribute(.font, value: Self.bodyFont, range: NSRange(location: 0, length: storage.length))
        }
        updateCheckboxFonts()
        applyAppearance(theme: theme, color: appliedColor)
    }

    func load(_ note: ScratchpadNote) {
        editor.textStorage?.setAttributedString(note.attributedText(using: plainAttributes))
        editor.typingAttributes = plainAttributes
        noteUndo.removeAllActions()
        isEmpty = note.text.isEmpty
        updateStatus()
        updateCheckboxFonts()
        updateTextColor()
    }

    func applyAppearance(theme: ModuleTheme?, color: ModuleBackground.Color?) {
        self.theme = theme
        appliedColor = color
        let colors = theme?.scratchpadColors
        let base = color ?? colors.map { ModuleBackground.Color(hex: $0.paper) }
        paper = base?.appKitColor ?? Self.yellow
        let dark = base?.prefersLightText == true
        let native = theme?.isMac == true && color == nil
        appearance = native ? nil : NSAppearance(named: dark ? .darkAqua : .aqua)
        let headerColor: NSColor
        if native {
            paper = NSColor(name: nil) { MacGlassView.cardFill(for: $0) }
            ink = .labelColor
            headerColor = .clear
        } else if color == nil, let colors {
            ink = ModuleBackground.Color(hex: colors.text).appKitColor
            headerColor = ModuleBackground.Color(hex: colors.header).appKitColor
        } else if color == nil {
            ink = .black
            headerColor = NSColor(srgbRed: 1, green: 0.89, blue: 0.51, alpha: 1)
        } else {
            ink = dark ? .white : .black
            let band = paper.blended(withFraction: 0.14, of: .black) ?? paper
            headerColor = !dark && ModuleBackground.Color(band)?.prefersLightText == true ? paper : band
        }
        header.layer?.backgroundColor = headerColor.cgColor
        // Deep Ocean uses light paper on a dark panel.
        editor.accent = color != nil || theme == .leather ? ink : theme == .verdeAlpi ? ModuleBackground.Color(hex: 0x325e47).appKitColor : theme == .walnut ? ModuleBackground.Color(hex: 0x815d29).appKitColor : theme == .deepOcean ? ModuleBackground.Color(hex: 0x126270).appKitColor : theme?.accent ?? .controlAccentColor
        title.textColor = ink
        status.textColor = native ? Readability.shared.quietText : ink.withAlphaComponent(Readability.shared.opacity(0.72))
        colorButton.contentTintColor = ink
        title.stringValue = "Scratchpad"
        if let icon = NSImage(systemSymbolName: "note", accessibilityDescription: nil) {
            let attachment = NSTextAttachment()
            attachment.image = icon
            let label = NSMutableAttributedString(attachment: attachment)
            label.addAttribute(.foregroundColor, value: editor.accent, range: NSRange(location: 0, length: 1))
            label.append(NSAttributedString(string: "  Scratchpad", attributes: [.font: title.font!, .foregroundColor: ink]))
            title.attributedStringValue = label
        }
        checklist.contentTintColor = ink
        chevron.contentTintColor = ink
        editor.insertionPointColor = editor.accent
        editor.linkTextAttributes = [.foregroundColor: ink, .underlineStyle: NSUnderlineStyle.single.rawValue]
        editor.typingAttributes = plainAttributes
        updateTextColor()
        needsDisplay = true
    }

    @objc private func showColorPalette() {
        if palette.isShown {
            palette.performClose(nil)
            return
        }
        let label = NSTextField(labelWithString: "Background colour")
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        let swatches = stickyColors.enumerated().map { index, swatch in
            let color = ModuleBackground.Color(hex: swatch.hex)
            let selected = appliedColor == color
            let chip = NSImage(size: CGSize(width: 34, height: 32), flipped: false) { rect in
                let shape = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
                color.appKitColor.setFill()
                shape.fill()
                NSColor.black.withAlphaComponent(0.20).setStroke()
                shape.stroke()
                if selected {
                    let check = NSBezierPath()
                    check.move(to: CGPoint(x: 11, y: 16))
                    check.line(to: CGPoint(x: 15, y: 12))
                    check.line(to: CGPoint(x: 23, y: 21))
                    check.lineWidth = 1.8
                    NSColor.black.setStroke()
                    check.stroke()
                }
                return true
            }
            let button = NSButton(image: chip, target: self, action: #selector(chooseStickyColor(_:)))
            button.isBordered = false
            button.tag = index
            button.toolTip = swatch.name
            button.setAccessibilityLabel(selected ? "\(swatch.name), selected" : swatch.name)
            return button
        }
        let firstRow = NSStackView(views: Array(swatches.prefix(5)))
        let secondRow = NSStackView(views: Array(swatches.suffix(5)))
        firstRow.spacing = 5
        secondRow.spacing = 5
        let follow = NSButton(checkboxWithTitle: "Match theme", target: self, action: #selector(chooseStickyColor(_:)))
        follow.tag = -1
        follow.state = appliedColor == nil ? .on : .off
        let stack = NSStackView(views: [label, firstRow, secondRow, follow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        let horizontalPadding: CGFloat = 22
        let topPadding: CGFloat = 11
        let bottomPadding: CGFloat = 12
        let size = stack.fittingSize
        let content = NSView(frame: CGRect(x: 0, y: 0, width: size.width + horizontalPadding * 2,
                                          height: size.height + topPadding + bottomPadding))
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: horizontalPadding),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -horizontalPadding),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: topPadding),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -bottomPadding)
        ])
        let controller = NSViewController()
        controller.view = content
        palette.contentViewController = controller
        palette.contentSize = content.frame.size
        NSApp.activate()
        palette.show(relativeTo: colorButton.bounds, of: colorButton, preferredEdge: .minY)
    }

    @objc private func chooseStickyColor(_ sender: NSButton) {
        let color = stickyColors.indices.contains(sender.tag) ? ModuleBackground.Color(hex: stickyColors[sender.tag].hex) : nil
        let changed = color != appliedColor
        endColorEditing()
        if changed {
            applyAppearance(theme: theme, color: color)
            onColorChange?(color)
        }
        focus()
    }

    func endColorEditing() { if palette.isShown { palette.performClose(nil) } }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil { endColorEditing() }
        super.viewWillMove(toWindow: newWindow)
    }

    private func updateCheckboxFonts() {
        guard let storage = editor.textStorage, storage.length > 0 else { return }
        let text = storage.string as NSString
        let symbols = CharacterSet(charactersIn: "☐☑")
        var remainder = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        defer { storage.endEditing() }
        while remainder.length > 0 {
            let symbol = text.rangeOfCharacter(from: symbols, options: [], range: remainder)
            guard symbol.location != NSNotFound else { break }
            let line = text.lineRange(for: symbol)
            let font = line.location == symbol.location ? Self.checkboxFont : Self.bodyFont
            if storage.attribute(.font, at: symbol.location, effectiveRange: nil) as? NSFont != font {
                storage.addAttribute(.font, value: font, range: symbol)
            }
            let next = NSMaxRange(symbol)
            remainder = NSRange(location: next, length: text.length - next)
        }
    }

    private func updateTextColor() {
        guard let length = editor.textStorage?.length, length > 0 else { return }
        editor.layoutManager?.addTemporaryAttribute(.foregroundColor, value: ink,
                                                    forCharacterRange: NSRange(location: 0, length: length))
        let text = editor.string as NSString
        var remaining = NSRange(location: 0, length: length)
        while remaining.length > 0 {
            let mark = text.rangeOfCharacter(from: CharacterSet(charactersIn: "☐☑"), options: [], range: remaining)
            guard mark.location != NSNotFound else { break }
            if text.lineRange(for: mark).location == mark.location {
                editor.layoutManager?.addTemporaryAttribute(.foregroundColor, value: NSColor.clear,
                                                            forCharacterRange: mark)
            }
            let next = NSMaxRange(mark)
            remaining = NSRange(location: next, length: length - next)
        }
    }

    @objc private func toggleCollapsed() { onToggleCollapsed?() }

    private func updateCollapse() {
        if isCollapsed { endColorEditing() }
        for view in [scroll, status, checklist, colorButton] as [NSView] { view.isHidden = isCollapsed }
        chevron.isHidden = onToggleCollapsed == nil
        let label = isCollapsed ? "Expand Scratchpad" : "Collapse Scratchpad"
        chevron.image = NSImage(systemSymbolName: isCollapsed ? "chevron.right" : "chevron.down", accessibilityDescription: label)?
            .withSymbolConfiguration(.init(pointSize: 10, weight: .semibold))
        chevron.toolTip = label
        chevron.setAccessibilityLabel(label)
    }

    func focus() {
        // Typing or dropping a file needs the note in view.
        if isCollapsed { onToggleCollapsed?() }
        window?.makeKey()
        window?.makeFirstResponder(editor)
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = paper.cgColor
        layer?.cornerRadius = 14
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = draggingFiles ? 2 : 0
        layer?.borderColor = editor.accent.cgColor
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
        updateCheckboxFonts()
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
            guard let url = try? LinkedFolder.sourceLocation(for: item),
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
        if marker == "☐", UserDefaults.standard.bool(forKey:"SortCompleted"), let storage = editor.textStorage {
            let content = ScratchpadNote.movingCompletedLine(storage,at:location,attributes:plainAttributes)
            editor.breakUndoCoalescing()
            editor.insertText(content,replacementRange:NSRange(location:0,length:storage.length))
            editor.breakUndoCoalescing()
            editor.setSelectedRange(NSRange(location:min(location,content.length),length:0))
            return true
        }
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
    var allowsResize = true {
        didSet { if oldValue != allowsResize { window?.invalidateCursorRects(for: self); needsDisplay = true } }
    }
    var onResize: ((CGFloat) -> Void)?
    var onBegin: (() -> Void)?
    private var lastPoint = CGPoint.zero

    static let snapDistance: CGFloat = 8
    static func snapped(_ width: CGFloat, to target: CGFloat) -> CGFloat {
        abs(width - target) <= snapDistance ? target : width
    }

    override func resetCursorRects() {
        guard allowsResize else { return }
        addCursorRect(bounds, cursor: sideBySide ? .resizeLeftRight : .resizeUpDown)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        lastPoint = NSEvent.mouseLocation
        onBegin?()
    }

    override func mouseDragged(with event: NSEvent) {
        guard allowsResize else { return }
        let point = NSEvent.mouseLocation
        onResize?(sideBySide ? lastPoint.x - point.x : point.y - lastPoint.y)
        lastPoint = point
    }

    override func draw(_ dirtyRect: NSRect) {
        guard allowsResize else { return }
        NSColor.separatorColor.setFill()
        let grip = sideBySide
            ? CGRect(x: bounds.midX - 0.5, y: bounds.midY - 13, width: 1, height: 26)
            : CGRect(x: bounds.midX - 13, y: bounds.midY - 0.5, width: 26, height: 1)
        NSBezierPath(roundedRect: grip, xRadius: 0.5, yRadius: 0.5).fill()
    }
}
