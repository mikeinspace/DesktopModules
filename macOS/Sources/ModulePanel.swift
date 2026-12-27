import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers
import ImageIO

let moduleColors: [NSColor] = [.systemIndigo, .systemTeal, .systemOrange, .systemPink,
                               .systemBlue, .systemGreen]

private let moduleReorderType = NSPasteboard.PasteboardType("local.desktopmodules.reorder")

private func symbolImage(_ name: String, description: String? = nil) -> NSImage {
    NSImage(systemSymbolName: name, accessibilityDescription: description) ?? NSImage()
}

// AppKit desaturates the selected segment when a desktop panel isn't key.
// Keep its keyboard, tracking and accessibility behavior, drawing only the two faces.
private final class ViewPicker: NSSegmentedControl {
    var accent = NSColor.controlAccentColor { didSet { needsDisplay = true } }
    var labelFont = NSFont.systemFont(ofSize: 11, weight: .medium) { didSet { needsDisplay = true } }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var acceptsFirstResponder: Bool { isEnabled && takesKeyboardFocus }
    override var canBecomeKeyView: Bool { isEnabled && isKeyboardStop }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { drawFocusMask(radius: 6) }

    /// The arrow keys choose a side. Return and Space switch to the other one.
    override func keyDown(with event: NSEvent) {
        let next: Int
        switch event.keyCode {
        case _ where !event.heldModifiers.isEmpty: super.keyDown(with: event); return
        case KeyCode.left: next = 0
        case KeyCode.right: next = segmentCount - 1
        case KeyCode.returnKey, KeyCode.enter, KeyCode.space: next = (selectedSegment + 1) % segmentCount
        default: super.keyDown(with: event); return
        }
        guard next != selectedSegment, !event.isARepeat else { return }
        selectedSegment = next
        needsDisplay = true
        sendAction(action, to: target)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(Readability.shared.strong ? 0.22 : 0.09).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
        let width = bounds.width / 2
        for index in 0..<segmentCount {
            let selected = selectedSegment == index
            let rect = NSRect(x: CGFloat(index) * width, y: 0, width: width, height: bounds.height)
            var ink = NSColor.labelColor
            if selected {
                accent.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
                ink = ModuleBackground.Color(accent)?.prefersLightText == true ? .white : .black
            }
            if let label = label(forSegment: index), !label.isEmpty {
                let text = NSAttributedString(string: label, attributes: [.font: labelFont, .foregroundColor: ink])
                let size = text.size()
                text.draw(at: NSPoint(x: (rect.midX - size.width / 2).rounded(), y: (rect.midY - size.height / 2).rounded()))
                continue
            }
            guard let image = image(forSegment: index)?.withSymbolConfiguration(.init(paletteColors: [ink])) else { continue }
            let origin = NSPoint(x: rect.midX - image.size.width / 2, y: rect.midY - image.size.height / 2)
            image.draw(in: NSRect(origin: origin, size: image.size), from: .zero, operation: .sourceOver,
                       fraction: 1, respectFlipped: true, hints: nil)
        }
    }
}

final class PanelButton: KeyStopButton {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil && !trackingAreas.contains(where:{ $0.userInfo?["toolbar"] != nil }) {
            wantsLayer = true
            addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.mouseEnteredAndExited,.inVisibleRect],
                owner:self,userInfo:["toolbar":true]))
        }
    }
    override func mouseEntered(with event:NSEvent) {
        super.mouseEntered(with:event)
        layer?.cornerRadius = 5
        layer?.backgroundColor = (contentTintColor ?? .labelColor).withAlphaComponent(0.12).cgColor
    }
    override func mouseExited(with event:NSEvent) {
        super.mouseExited(with:event)
        layer?.backgroundColor = nil
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class PanelHandle: NSView {
    var doubleClick: (() -> Void)?
    var positionLocked = false
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2, let doubleClick { doubleClick(); return }
        if !positionLocked { PanelDrag.move(window, event: event) }
    }
}

enum ModuleCorner: CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight

    var left: Bool { self == .topLeft || self == .bottomLeft }
    var top: Bool { self == .topLeft || self == .topRight }

    func resized(_ frame: CGRect, delta: CGPoint, minimum: CGSize, within bounds: CGRect) -> CGRect {
        let width = frame.width + (left ? -delta.x : delta.x)
        let height = frame.height + (top ? delta.y : -delta.y)
        let limitX = left ? frame.maxX - bounds.minX : bounds.maxX - frame.minX
        let limitY = top ? bounds.maxY - frame.minY : frame.maxY - bounds.minY
        let w = max(minimum.width, min(width, max(frame.width, limitX)))
        let h = max(minimum.height, min(height, max(frame.height, limitY)))
        return CGRect(x: left ? frame.maxX - w : frame.minX, y: top ? frame.minY : frame.maxY - h,
                      width: w, height: h)
    }

    @MainActor var cursor: NSCursor {
        if #available(macOS 15, *) {
            let position: NSCursor.FrameResizePosition
            switch self {
            case .topLeft: position = .topLeft
            case .topRight: position = .topRight
            case .bottomLeft: position = .bottomLeft
            case .bottomRight: position = .bottomRight
            }
            return .frameResize(position: position, directions: .all)
        }
        let symbol = left == top ? "arrow.up.left.and.down.right" : "arrow.up.right.and.down.left"
        let image = symbolImage(symbol).withSymbolConfiguration(.init(pointSize: 15, weight: .bold)) ?? symbolImage(symbol)
        return NSCursor(image: image, hotSpot: CGPoint(x: image.size.width / 2, y: image.size.height / 2))
    }
}

private final class CornerHandle: NSView {
    let corner: ModuleCorner
    private lazy var cursor = corner.cursor
    private var drag: PanelDrag?

    init(_ corner: ModuleCorner) {
        self.corner = corner
        super.init(frame: .zero)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.cursorUpdate, .mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: cursor) }
    override func cursorUpdate(with event: NSEvent) { cursor.set() }
    override func mouseEntered(with event: NSEvent) { cursor.set() }
    override func mouseMoved(with event: NSEvent) { cursor.set() }
    override func mouseExited(with event: NSEvent) {
        if drag == nil { NSCursor.arrow.set() }
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, !isHidden else { return }
        drag = PanelDrag(window)
        cursor.set()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, !isHidden else { return }
        drag?.update(window, corner:corner)
        cursor.set()
    }

    override func mouseUp(with event: NSEvent) {
        drag?.finish()
        drag = nil
        window?.invalidateCursorRects(for: self)
    }
}

private final class FileRow: NSTableRowView {
    private var hovered = false
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if !trackingAreas.contains(where: { $0.userInfo?["rowHover"] != nil }) {
            addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.mouseEnteredAndExited,.inVisibleRect],
                owner:self,userInfo:["rowHover":true]))
        }
    }
    override func mouseEntered(with event:NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event:NSEvent) { hovered = false; needsDisplay = true }
    var alternate = false
    var accent = NSColor.controlAccentColor
    override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }

    override func drawBackground(in dirtyRect: NSRect) {
        if hovered && !isSelected {
            accent.withAlphaComponent(0.09).setFill()
            NSBezierPath(roundedRect:bounds.insetBy(dx:1.5,dy:0),xRadius:6,yRadius:6).fill()
        } else if alternate {
            NSColor.labelColor.withAlphaComponent(Readability.shared.strong ? 0.13 : 0.045).setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 0), xRadius: 6, yRadius: 6).fill()
        } else {
            super.drawBackground(in: dirtyRect)
        }
    }

    override func drawSelection(in dirtyRect: NSRect) {
        guard isSelected, selectionHighlightStyle != .none else { return }
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 6, yRadius: 6)
        accent.withAlphaComponent(Readability.shared.strong ? 0.3 : 0.15).setFill()
        shape.fill()
        accent.setStroke()
        shape.lineWidth = Readability.shared.strong ? 3 : 2
        shape.stroke()
    }
}

private final class FileTable: NSTableView {
    /// Tab shows where it has arrived by selecting the first file.
    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        if takesKeyboardFocus, (window as? DesktopPanel)?.keyboardNavigating == true, selectedRow < 0, numberOfRows > 0 {
            selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
        return true
    }

    private func showSelectionMenu() -> Bool {
        guard selectedRow >= 0, let menu = fileMenu?(selectedRow) else { return false }
        scrollRowToVisible(selectedRow)
        let area = rect(ofRow: selectedRow)
        return menu.popUp(positioning: nil, at: NSPoint(x: area.minX + 24, y: area.maxY), in: self)
    }

    var fileMenu: ((Int) -> NSMenu?)?
    var onPreview: (() -> Bool)?
    var onOpenSelection: (() -> Bool)?
    weak var dropTarget: DropArea?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func keyDown(with event: NSEvent) {
        if isQuickLookKey(event), event.isARepeat || onPreview?() == true { return }
        if KeyCode.isReturn(event.keyCode) {
            if event.heldModifiers == .control {
                if !event.isARepeat { _ = showSelectionMenu() }
                return
            }
            if onOpenSelection?() == true { return }
        }
        super.keyDown(with: event)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return .move }
        return sender.draggingSource as? NSView === self ? super.draggingEntered(sender) : dropTarget?.draggingUpdated(sender) ?? []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return .move }
        return sender.draggingSource as? NSView === self ? super.draggingUpdated(sender) : dropTarget?.draggingUpdated(sender) ?? []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        dropTarget?.draggingExited(sender)
        super.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return true }
        return sender.draggingSource as? NSView === self ? super.prepareForDragOperation(sender) : dropTarget?.canAccept(sender) == true
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return dropTarget?.performDragOperation(sender) == true }
        return sender.draggingSource as? NSView === self ? super.performDragOperation(sender) : dropTarget?.performDragOperation(sender) == true
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let index = row(at: convert(event.locationInWindow, from: nil))
        if index >= 0, !selectedRowIndexes.contains(index) {
            selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        }
        return fileMenu?(index)
    }
}

private final class FileGrid: NSCollectionView {
    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        if takesKeyboardFocus, (window as? DesktopPanel)?.keyboardNavigating == true, selectionIndexPaths.isEmpty,
           numberOfSections > 0, numberOfItems(inSection: 0) > 0 {
            selectionIndexPaths = [IndexPath(item: 0, section: 0)]
        }
        return true
    }

    private func showSelectionMenu() -> Bool {
        guard let path = selectionIndexPaths.min(), let menu = fileMenu?(path.item) else { return false }
        scrollToItems(at: [path], scrollPosition: .nearestVerticalEdge)
        guard let area = collectionViewLayout?.layoutAttributesForItem(at: path)?.frame else { return false }
        return menu.popUp(positioning: nil, at: NSPoint(x: area.midX, y: area.midY), in: self)
    }

    var fileMenu: ((Int) -> NSMenu?)?
    var onOpen: ((Int) -> Void)?
    var onPreview: (() -> Bool)?
    var onOpenSelection: (() -> Bool)?
    weak var dropTarget: DropArea?
    var onFreeDrop: ((NSDraggingInfo, Bool) -> Bool)?
    var dragOffset: CGPoint?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func keyDown(with event: NSEvent) {
        if isQuickLookKey(event), event.isARepeat || onPreview?() == true { return }
        if KeyCode.isReturn(event.keyCode) {
            if event.heldModifiers == .control {
                if !event.isARepeat { _ = showSelectionMenu() }
                return
            }
            if onOpenSelection?() == true { return }
        }
        super.keyDown(with: event)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let path = indexPathForItem(at: convert(event.locationInWindow, from: nil)) else {
            return fileMenu?(-1)
        }
        if !selectionIndexPaths.contains(path) { selectionIndexPaths = [path] }
        return fileMenu?(path.item)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let path = indexPathForItem(at: point)
        if event.clickCount == 2, let path {
            onOpen?(path.item)
            return
        }
        dragOffset = path.flatMap { collectionViewLayout?.layoutAttributesForItem(at: $0)?.frame.origin }
            .map { CGPoint(x: point.x - $0.x, y: point.y - $0.y) }
        super.mouseDown(with: event)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return .move }
        if sender.draggingSource as? NSView !== self { return dropTarget?.draggingUpdated(sender) ?? [] }
        return onFreeDrop?(sender, false) == true ? .move : super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingSource as? NSView !== self { return dropTarget?.draggingUpdated(sender) ?? [] }
        if dropTarget?.targetsFolder(sender) == true { return .move }
        return onFreeDrop?(sender, false) == true ? .move : super.draggingUpdated(sender)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return true }
        if sender.draggingSource as? NSView !== self { return dropTarget?.canAccept(sender) == true }
        return onFreeDrop?(sender, false) == true || super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if sender.draggingSource as? NSView === self, dropTarget?.targetsFolder(sender) == true { return dropTarget?.performDragOperation(sender) == true }
        if sender.draggingSource as? NSView !== self { return dropTarget?.performDragOperation(sender) == true }
        return onFreeDrop?(sender, true) == true || super.performDragOperation(sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        dropTarget?.draggingExited(sender)
        super.draggingExited(sender)
    }

}

private final class FileListHeader: NSTableHeaderView {
    var bandColor: NSColor = .windowBackgroundColor { didSet { needsDisplay = true } }
    var sort: ((String) -> Void)?
    var order: String? { didSet { needsDisplay = true } }
    var descending = false { didSet { needsDisplay = true } }
    override func mouseDown(with event:NSEvent) {
        let x = convert(event.locationInWindow,from:nil).x
        if let column = columns.last(where: { x >= $0.area.minX }) ?? columns.first { sort?(column.name) }
    }

    /// The columns on show, from left to right.
    var columns: [(name: String, area: CGRect)] {
        guard let tableView else { return [] }
        let file = tableView.rect(ofColumn: 0)
        let size = tableView.rect(ofColumn: 1)
        let kindWidth = FileListCell.kindWidth(for: file.width)
        let dated = file.width >= FileListCell.dateThreshold
        let dateStart = dated ? file.maxX - kindWidth - Readability.shared.dateWidth : file.maxX
        func area(_ from: CGFloat, _ to: CGFloat) -> CGRect { CGRect(x: from, y: 0, width: max(0, to - from), height: bounds.height) }
        var result = [(name: "Name", area: area(file.minX, dateStart))]
        if dated { result.append((name: "Modified", area: area(dateStart, file.maxX - kindWidth))) }
        if kindWidth > 0 { result.append((name: "Kind", area: area(file.maxX - kindWidth, file.maxX))) }
        result.append((name: "Size", area: area(file.maxX, size.maxX)))
        return result
    }

    /// The column the arrow keys have reached while the headings have the focus.
    private(set) var focusedColumn = 0 { didSet { needsDisplay = true } }
    private var isFocused: Bool { window?.firstResponder === self && window?.isKeyWindow == true }

    override var acceptsFirstResponder: Bool { takesKeyboardFocus }
    override var canBecomeKeyView: Bool { isKeyboardStop }
    override func becomeFirstResponder() -> Bool {
        focusedColumn = max(0, columns.firstIndex { $0.name == order } ?? 0)
        return super.becomeFirstResponder()
    }
    override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return super.resignFirstResponder()
    }

    override func keyDown(with event: NSEvent) {
        let columns = columns
        guard event.heldModifiers.isEmpty, !columns.isEmpty else { super.keyDown(with: event); return }
        let index = min(focusedColumn, columns.count - 1)
        switch event.keyCode {
        case KeyCode.left: focusedColumn = max(0, index - 1)
        case KeyCode.right: focusedColumn = min(columns.count - 1, index + 1)
        case KeyCode.returnKey, KeyCode.enter, KeyCode.space: if !event.isARepeat { sort?(columns[index].name) }
        default: super.keyDown(with: event)
        }
    }

    func label(_ text:String) -> NSString {
        (order == text ? text + (descending ? " ↓" : " ↑") : text) as NSString
    }
    var ink = NSColor.labelColor { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        guard let tableView else { return }
        // Cover rows passing under the pinned headings, even on transparent panels.
        bandColor.withAlphaComponent(1).setFill()
        bounds.fill()
        let file = tableView.rect(ofColumn: 0)
        let size = tableView.rect(ofColumn: 1)
        let style: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: Readability.shared.text(11), weight: .semibold),
            .foregroundColor: ink.withAlphaComponent(Readability.shared.opacity(0.78))
        ]
        func title(_ text: NSString, right: CGFloat) {
            text.draw(at: CGPoint(x: right - text.size(withAttributes: style).width, y: 4), withAttributes: style)
        }
        label("Name").draw(at: CGPoint(x: file.minX + 5, y: 4), withAttributes: style)
        let kindWidth = FileListCell.kindWidth(for: file.width)
        if kindWidth > 0 { title(label("Kind"), right: file.maxX - 8) }
        if file.width >= FileListCell.dateThreshold { title(label("Modified"), right: file.maxX - kindWidth - 8) }
        title(label("Size"), right: size.maxX - FileListCell.sizeInset)
        ink.withAlphaComponent(Readability.shared.strong ? 0.7 : 0.14).setFill()
        NSRect(x: 4, y: bounds.height - 1, width: bounds.width - 8, height: 1).fill()
        let columns = columns
        if isFocused, !columns.isEmpty {
            let area = columns[min(focusedColumn, columns.count - 1)].area.insetBy(dx: 1.5, dy: 1.5)
            let outline = NSBezierPath(roundedRect: area, xRadius: 5, yRadius: 5)
            outline.lineWidth = 2.5
            NSColor.controlAccentColor.setStroke()
            outline.stroke()
        }
    }
}

private final class FileListCell: NSTableCellView {
    static var dateThreshold: CGFloat { 86 + Readability.shared.kindWidth + Readability.shared.dateWidth }
    // Leaves room for the overlay scroller beside the last column.
    static let sizeInset: CGFloat = 14
    static func kindWidth(for width: CGFloat) -> CGFloat { width >= dateThreshold ? Readability.shared.kindWidth : 0 }
    private let kind = NSTextField(labelWithString: "")
    var isSize = false
    var iconSize: CGFloat = 0
    private let date = NSTextField(labelWithString: "")
    private let bytes = NSTextField(labelWithString: "")

    func show(_ details: FileDetails, for url: URL) {
        let size = details.isDirectory == true ? "—" : details.bytes.map {
            ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file)
        } ?? "—"
        let modified = details.modified?.formatted(date: .numeric, time: .shortened) ?? "—"
        let type = details.kind ?? "—"
        if kind.stringValue != type { kind.stringValue = type }
        if bytes.stringValue != size { bytes.stringValue = size }
        if date.stringValue != modified { date.stringValue = modified }
        toolTip = url.path + "\n" + type + " · " + size + " · Modified " + modified
    }

    func configure(_ url: URL, details: FileDetails, color: NSColor) {
        show(details, for: url)
        let label = isSize ? bytes : date
        label.font = .monospacedDigitSystemFont(ofSize: Readability.shared.text(11), weight: .regular)
        label.textColor = color
        label.alphaValue = Readability.shared.opacity(0.82)
        label.alignment = .right
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)
        if !isSize {
            kind.font = label.font
            kind.textColor = color
            kind.alphaValue = label.alphaValue
            kind.alignment = .right
            kind.lineBreakMode = .byTruncatingTail
            addSubview(kind)
        }
    }

    override func layout() {
        super.layout()
        let line = Readability.shared.lineHeight
        let dateWidth = Readability.shared.dateWidth
        let y = floor(bounds.midY - line / 2)
        if isSize {
            bytes.frame = CGRect(x: 0, y: y, width: max(0, bounds.width - Self.sizeInset), height: line)
            return
        }
        date.isHidden = bounds.width < Self.dateThreshold
        let kindWidth = Self.kindWidth(for: bounds.width)
        kind.isHidden = kindWidth == 0
        kind.frame = CGRect(x: bounds.maxX - kindWidth, y: y, width: max(0, kindWidth - 8), height: line)
        date.frame = CGRect(x: bounds.maxX - kindWidth - dateWidth, y: y, width: dateWidth - 8, height: line)
        imageView?.frame = CGRect(x: 5, y: floor(bounds.midY - iconSize / 2), width: iconSize, height: iconSize)
        let start = iconSize + 12
        let end = date.isHidden ? bounds.maxX : date.frame.minX
        textField?.frame = CGRect(x: start, y: y, width: max(0, end - start - 5), height: line)
    }
}

private final class DropMessage: NSTextField {
    override var intrinsicContentSize: NSSize {
        NSSize(width: super.intrinsicContentSize.width + 28, height: 32)
    }
    override func draw(_ dirtyRect: NSRect) {
        cell?.draw(withFrame: bounds.insetBy(dx: 12, dy: 7), in: self)
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private final class DropArea: NSView {
    // Extend the pinned heading through the scroll view insets. The pane clips
    // both the heading and its backing to the same rounded corners.
    private let headingBacking = CALayer()
    var headingHeight: CGFloat = 0 {
        didSet { if oldValue != headingHeight { updateOutline() } }
    }

    var bandColor = NSColor.windowBackgroundColor { didSet { updateOutline() } }
    var accent = NSColor.systemIndigo
    var acceptsItems = true
    var onDrop: (([URL], URL?) -> Bool)?
    var folderAt: ((NSPoint, [URL]) -> (URL, CGRect)?)?
    private let highlight = CAShapeLayer()
    /// Opens a hovered folder, then reports that its contents are showing. Until then, a drop still goes into that folder.
    var springOpen: ((URL, @escaping () -> Void) -> Void)?
    private var springTimer: Timer?
    private var springSequence: Int?
    private var folder: URL? {
        didSet {
            guard oldValue != folder else { return }
            springTimer?.invalidate()
            guard let folder, let sequence else { return }
            springTimer = Timer(timeInterval:0.85,repeats:false) { [weak self] _ in
                guard let self, self.sequence == sequence, self.folder == folder else { return }
                self.springOpen?(folder) { [weak self] in
                    guard let self, self.sequence == sequence else { return }
                    self.springSequence = sequence
                    self.folder = nil
                    self.highlight.path = nil
                    self.displayedAction = "Move into " + folder.lastPathComponent
                    self.updateMessage()
                }
            }
            RunLoop.main.add(springTimer!,forMode:.common)
        }
    }
    var dropTitle: (([URL]) -> String?)?
    var isOwnDrag: ((NSDraggingInfo) -> Bool)?
    private var sequence: Int?
    private var hoveredURLs: [URL] = []
    private var displayedAction: String?
    private let message = DropMessage(labelWithString: "")
    private lazy var messageCenter = message.centerYAnchor.constraint(equalTo: centerYAnchor)
    private let outline = CAShapeLayer()
    private var dragging = false {
        didSet {
            updateOutline()
            updateMessage()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(headingBacking)
        outline.fillColor = nil
        outline.lineWidth = 1.5
        outline.lineDashPattern = [5, 4]
        layer?.addSublayer(outline)
        highlight.zPosition = 2
        highlight.lineWidth = 2
        layer?.addSublayer(highlight)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    func installMessage() {
        message.alignment = .center
        message.font = .systemFont(ofSize: 13, weight: .semibold)
        message.lineBreakMode = .byTruncatingMiddle
        message.textColor = .white
        message.isBezeled = false
        message.wantsLayer = true
        message.layer?.backgroundColor = NSColor(srgbRed: 0.14, green: 0.17, blue: 0.25, alpha: 0.97).cgColor
        message.layer?.zPosition = 3
        message.layer?.cornerRadius = 12
        message.layer?.borderWidth = 1
        message.layer?.borderColor = NSColor.white.withAlphaComponent(0.22).cgColor
        message.layer?.masksToBounds = true
        message.translatesAutoresizingMaskIntoConstraints = false
        addSubview(message)
        NSLayoutConstraint.activate([
            message.centerXAnchor.constraint(equalTo: centerXAnchor),
            message.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -16),
            messageCenter,
            message.heightAnchor.constraint(equalToConstant: 32)
        ])
        updateMessage()
    }

    private func updateMessage() {
        message.stringValue = displayedAction ?? ""
        message.toolTip = displayedAction
        message.isHidden = displayedAction == nil
    }

    override func layout() {
        super.layout()
        updateOutline()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateOutline()
    }

    private func updateOutline() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outline.frame = bounds
        outline.path = CGPath(roundedRect: bounds.insetBy(dx: 1, dy: 1),
                              cornerWidth: 12, cornerHeight: 12, transform: nil)
        outline.fillColor = dragging ? accent.withAlphaComponent(0.09).cgColor : nil
        layer?.backgroundColor = MacGlassView.cardFill(for: effectiveAppearance).cgColor
        layer?.cornerRadius = 14
        layer?.cornerCurve = .continuous
        headingBacking.isHidden = headingHeight == 0
        headingBacking.frame = CGRect(x: 0, y: bounds.height - headingHeight,
                                      width: bounds.width, height: headingHeight)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            headingBacking.backgroundColor = bandColor.cgColor
        }
        outline.strokeColor = dragging ? accent.cgColor : nil
        outline.zPosition = 1
        CATransaction.commit()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    private func urls(from sender: NSDraggingInfo) -> [URL] {
        sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    func targetsFolder(_ sender: NSDraggingInfo) -> Bool {
        guard acceptsItems, !FileMoveHistory.shared.isMoving else { draggingExited(sender); return false }
        if sequence != sender.draggingSequenceNumber {
            sequence = sender.draggingSequenceNumber
            hoveredURLs = urls(from: sender)
        }
        let target = folderAt?(sender.draggingLocation, hoveredURLs)
        folder = target?.0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        highlight.fillColor = accent.withAlphaComponent(0.15).cgColor
        highlight.strokeColor = accent.cgColor
        highlight.path = target.map { CGPath(roundedRect: $0.1.insetBy(dx: 2, dy: 2),
                                               cornerWidth: 7, cornerHeight: 7, transform: nil) }
        CATransaction.commit()
        messageCenter.constant = target.map { ($0.1.midY > bounds.midY ? -1 : 1) * max(0, bounds.height / 2 - 22) } ?? 0
        if let folder {
            displayedAction = "Move into " + folder.lastPathComponent
            dragging = true
            return true
        }
        if springSequence == sender.draggingSequenceNumber {
            displayedAction = dropTitle?(hoveredURLs)
            dragging = true
            return true
        }
        if isOwnDrag?(sender) == true { displayedAction = nil; dragging = false }
        return false
    }

    func canAccept(_ sender: NSDraggingInfo) -> Bool {
        acceptsItems && (isOwnDrag?(sender) != true || folder != nil || springSequence == sender.draggingSequenceNumber) && !FileMoveHistory.shared.isMoving
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let targeted = targetsFolder(sender)
        guard canAccept(sender) else { draggingExited(sender); return [] }
        let mask = sender.draggingSourceOperationMask
        let operation = [NSDragOperation.link, .copy, .generic].first { mask.contains($0) }
        if !targeted { displayedAction = hoveredURLs.isEmpty ? nil : dropTitle?(hoveredURLs) }
        dragging = displayedAction != nil && operation != nil
        return dragging ? operation ?? [] : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        folder = nil
        if sender == nil { springSequence=nil }
        messageCenter.constant = 0
        highlight.path = nil
        sequence = nil
        hoveredURLs = []
        displayedAction = nil
        dragging = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { draggingExited(sender) }
        guard canAccept(sender) else { return false }
        let items = urls(from: sender)
        guard !items.isEmpty else { return false }
        guard folder == folderAt?(sender.draggingLocation, items)?.0 else { return false }
        return onDrop?(items, folder) ?? false
    }
}

@MainActor final class ModulePanelController: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate,
                                   NSCollectionViewDataSource, NSCollectionViewDelegate {
    let panel: DesktopPanel
    private var module: DesktopModule
    private let headerIcon = NSImageView()
    private let title = NSTextField(labelWithString: "")
    private let dropIcon = NSImageView()
    private let dropLabel = NSTextField(wrappingLabelWithString: "")
    private let dropNote = NSTextField(wrappingLabelWithString: "Shortcuts only. Files stay in place.")
    private let count = NSTextField(labelWithString: "")
    private let linkedLabel = NSTextField(labelWithString: "Linked folder:")
    private let folderPath = PanelButton()
    private lazy var folderPathWidth = folderPath.widthAnchor.constraint(equalToConstant: 0)
    private lazy var folderPathHeight = folderPath.heightAnchor.constraint(equalToConstant: Readability.shared.lineHeight)
    private let linkedCount = NSTextField(labelWithString: "")
    private let empty = NSStackView()
    private let setupModeButton = PanelButton()
    private let moveNotice = NoticeSurface()
    private let moveMessage = NSTextField(labelWithString: "")
    private let undoMove = PanelButton()
    private var noticeBatch: UUID?
    private var noticeNote: UUID?
    private var removedWatch: AnyCancellable?
    private var noticeTimer: Timer?
    private let scroll = NSScrollView()
    private let listTopInset: CGFloat = 4
    private let table = FileTable()
    private let grid = FileGrid()
    private let thumbnailLayout = NSCollectionViewFlowLayout()
    private let freeIconLayout = FreeIconLayout()
    private let gridScroll = NSScrollView()
    private let viewPicker = ViewPicker()
    private let more = PanelButton()
    private let fullScreenButton = PanelButton()
    private let clock = FullScreenClock()
    private lazy var buttonAtEdge = fullScreenButton.trailingAnchor.constraint(equalTo: header.trailingAnchor)
    private lazy var buttonByClock = fullScreenButton.trailingAnchor.constraint(equalTo: clock.leadingAnchor, constant: -8)
    private lazy var clockCenter = clock.centerYAnchor.constraint(equalTo: dividerTabs.topAnchor, constant: DividerTabs.height / 2)
    private lazy var fullScreenWidth = fullScreenButton.widthAnchor.constraint(equalToConstant: 28)
    private let header = PanelHandle()
    private let dividerTabs = DividerTabs(frame: .zero)
    private lazy var dividerTabsHeight = dividerTabs.heightAnchor.constraint(equalToConstant: 0)
    /// Keeps the tabs and header below a camera housing in full screen.
    private lazy var contentTop = dividerTabs.topAnchor.constraint(equalTo: surface.topAnchor)
    private lazy var headerTop = header.topAnchor.constraint(equalTo: dividerTabs.bottomAnchor, constant: 5)
    private lazy var headerHeight = header.heightAnchor.constraint(equalToConstant: 36)
    private let corners = ModuleCorner.allCases.map { CornerHandle($0) }
    private let surface = ModuleSurface()
    private static let bodyInset: CGFloat = 10
    private lazy var bodyTop = moduleBody.topAnchor.constraint(equalTo: header.bottomAnchor)
    private var bodyBottom: NSLayoutConstraint!
    private var appearanceEditor: ModuleAppearanceEditor?
    private enum ScratchpadLayout { case closed, beside, below, cardsBelow, cardsOnly }

    private let scratchpad = ScratchpadView()
    private let sidebar = NSView()
    private let sidebarMode = ViewPicker(labels: ["Scratchpad", "Cards"], trackingMode: .selectOne, target: nil, action: nil)
    private let cardSession = ModuleCardSession()
    private lazy var cardsView = ModuleCardsHost(rootView: ModuleCardsView(cards: [], session: cardSession,
                                                                           move: { _, _ in }, remove: { _ in }))
    private let cardDropHighlight = CardDropHighlight()
    private let cardVideo = SahurPlayer()
    private var renderedCards: [ModuleCard]?
    /// Whether the cards are built but out of sight behind the note, with their clocks and readings stopped.
    private var renderedResting = false
    /// Cards out of sight stay built only until the module or its note changes size, or each step would lay them out too.
    private var keepsCards = false
    /// Stops the cards' clocks a moment after a switch to the note, because that takes long enough to delay the click.
    private var pendingRest: DispatchWorkItem?
    private var renderedDoubled: [ModuleCard] = []
    private var renderedTheme: ModuleTheme?
    private var renderedExpanded = false
    /// Where the panel sits while it fills a display. This is never saved, so the module keeps its place on the desktop.
    private var fullScreenFrame: CGRect?
    var isFullScreen: Bool { fullScreenFrame != nil }
    private(set) static weak var fullScreenModule: ModulePanelController?
    var onFullScreenChange: (() -> Void)?
    private var isCollapsed: Bool { module.collapsed == true && !isFullScreen }
    private var iconSize: ModuleIconSize { fullScreenFrame.map { module.iconSize.enlarged(for: $0.height) } ?? module.iconSize }
    /// Rows keep their text size, so their icons stop at the largest desktop size.
    private var listIconSize: ModuleIconSize { ModuleIconSize(iconSize.percentage) }
    private var hasSidebarCards: Bool { module.cardSidebar?.cards.isEmpty == false }
    private var showingCards: Bool {
        module.isCardOnly || (isFullScreen ? hasSidebarCards : module.cardSidebar?.showsCards == true)
    }
    /// Full screen has room for the note and the cards together.
    private var showingNote: Bool { !module.isCardOnly && (isFullScreen || module.cardSidebar?.showsCards != true) }
    /// Collapsed from its header in full screen. This lasts until the app quits and never reaches the layout.
    private var noteCollapsed = false
    private enum SidebarStack { case picker, note, noteAndCards, header, headerAndCards }
    private var sidebarStacks: [SidebarStack: [NSLayoutConstraint]] = [:]
    private var activeSidebarStack: SidebarStack?
    private var sidebarOpen: Bool { module.isCardOnly || module.scratchpad?.isOpen == true }
    private let scratchpadButton = PanelButton()
    private let divider = ScratchpadDivider()
    /// Where the pointer has dragged the sidebar, before snapping.
    private var draggedWidth: CGFloat?
    private lazy var scratchpadWidth = sidebar.widthAnchor.constraint(equalToConstant: 226)
    private lazy var scratchpadHeight = sidebar.heightAnchor.constraint(equalToConstant: 128)
    private var scratchpadLayouts: [ScratchpadLayout: [NSLayoutConstraint]] = [:]
    private var activeScratchpadLayout: ScratchpadLayout?
    private var displayedURLs: [URL] = []
    private let dropArea = DropArea()
    private let moduleBody = NSView()
    private let folderBar = NSStackView()
    private lazy var folderBarHeight = folderBar.heightAnchor.constraint(equalToConstant: 0)
    private lazy var folderBarBottomGap = dropArea.topAnchor.constraint(equalTo: folderBar.bottomAnchor)
    private let breadcrumbSymbolStyle = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
    private let folderBack = PanelButton()
    private var folderTrail: [String] = []
    private var folderBarLabels: [String] = []
    private var subfolder: String { folderTrail.joined(separator: "/") }
    var onChange: ((DesktopModule) -> Void)?
    var onLeaveKeyboard: (() -> Void)?
    var onRename: (() -> Void)?
    var onDelete: (() -> Void)?
    var onAddCards: (() -> Void)?
    var onBringBack: ((UUID) -> Void)?
    var transferMenu: (([URL]) -> NSMenu?)?
    var savedThemesMenu: (() -> NSMenu?)?
    var onSaveTheme: ((ModuleBackground?, ModuleBackground.Color?) -> Void)?
    var addToStackMenu: (() -> NSMenu?)?
    var onMoveTab: ((UUID, Int) -> Void)?
    var onSelectTab: ((UUID) -> Void)?
    var onDetachTab: (() -> Void)?
    var onUndoDrop: ((UUID) -> Void)?
    private var updatingStackFrame = false

    init(module: DesktopModule) {
        self.module = module
        panel = DesktopPanel(contentRect: module.stack?.frame ?? module.frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        super.init()
        panel.title = module.name
        panel.delegate = self
        panel.collectionBehavior = Self.desktopBehavior
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.acceptsMouseMovedEvents = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 224, height: 160)
        panel.level = Self.desktopLevel
        panel.onToggleFullScreen = { [weak self] in self?.toggleFullScreen() }
        panel.onEscape = { [weak self] in
            guard let self else { return false }
            if isFullScreen {
                leaveFullScreen()
                return true
            }
            guard panel.keyboardNavigating else { return false }
            onLeaveKeyboard?()
            return true
        }
        panel.onKeyboardNavigation = { [weak self] in self?.cardSession.keyboard.active = $0 }
        // The next Tab into the cards starts from the first one again.
        panel.onButtonFocus = { [weak self] in self?.cardsView.scrollToFirstCard() }
        panel.autorecalculatesKeyViewLoop = true
        buildContent()
        NotificationCenter.default.addObserver(self, selector: #selector(fitFullScreen),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(moveHistoryChanged),
                                               name: FileMoveHistory.changed, object: FileMoveHistory.shared)
        updateIconLayout()
        updateScratchpadLayout()
        surface.layoutSubtreeIfNeeded()
        update()
    }

    private func buildContent() {
        let accent = moduleColors[module.color % moduleColors.count]
        surface.wantsLayer = true
        panel.contentView = surface
        surface.onResize = { [weak self] size in
            self?.keepsCards = false
            self?.updateScratchpadLayout(for: size)
        }

        updatePositionLock()
        headerIcon.contentTintColor = .labelColor
        title.textColor = .labelColor
        title.font = .systemFont(ofSize: 16, weight: .semibold)
        title.lineBreakMode = .byTruncatingTail
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        more.image = symbolImage("ellipsis.circle", description: "Module options")
        more.target = self
        more.action = #selector(showModuleMenu(_:))
        more.isBordered = false
        more.toolTip = "Module options"
        dividerTabs.addButton.target = self
        dividerTabs.addButton.action = #selector(showStackPicker(_:))
        header.doubleClick = { [weak self] in
            guard let self else { return }
            if isFullScreen { leaveFullScreen() } else { toggleCollapsed() }
        }
        fullScreenButton.imagePosition = .imageOnly
        fullScreenButton.isBordered = false
        fullScreenButton.target = self
        fullScreenButton.action = #selector(toggleFullScreen)
        updateFullScreenButton()
        viewPicker.segmentCount = 2
        viewPicker.trackingMode = .selectOne
        viewPicker.segmentStyle = .rounded
        for (index, name) in ["list.bullet", "square.grid.2x2"].enumerated() {
            let label = index == 0 ? "List view" : "Thumbnail view"
            viewPicker.setImage(symbolImage(name, description: label), forSegment: index)
            viewPicker.setToolTip(label, forSegment: index)
            viewPicker.setWidth(31, forSegment: index)
        }
        viewPicker.target = self
        viewPicker.action = #selector(pickView)
        scratchpadButton.target = self
        scratchpadButton.action = #selector(toggleScratchpad)
        scratchpadButton.isBordered = false
        scratchpadButton.imagePosition = .imageOnly
        if module.isCardOnly {
            scratchpadButton.image = symbolImage("plus.circle", description: "Add Card")
            scratchpadButton.action = #selector(chooseCards)
            scratchpadButton.toolTip = "Add Card"
            scratchpadButton.setAccessibilityLabel("Add Card")
            viewPicker.isHidden = true
        } else {
            scratchpadButton.image = symbolImage("sidebar.right")
        }
        scratchpad.applyAppearance(theme: theme, color: module.scratchpad?.color)
        scratchpad.load(module.scratchpad?.note ?? ScratchpadNote())
        scratchpad.onColorChange = { [weak self] color in
            self?.updateScratchpad { $0.color = color }
        }
        scratchpad.onChange = { [weak self] note in
            guard let self else { return }
            self.updateScratchpad { $0.note = note }
        }
        divider.onBegin = { [weak self] in self?.draggedWidth = nil }
        divider.onResize = { [weak self] delta in self?.resizeScratchpad(by: delta) }
        linkedCount.setContentCompressionResistancePriority(.required, for: .horizontal)
        linkedLabel.setContentHuggingPriority(.required, for: .horizontal)
        linkedLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        folderPath.isBordered = false
        folderPath.alignment = .left
        folderPath.target = self
        folderPath.action = #selector(openLinkedFolder)
        (folderPath.cell as? NSButtonCell)?.lineBreakMode = .byTruncatingMiddle
        // Long paths must truncate rather than enlarge a user-sized window.
        folderPath.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        folderPathWidth.priority = .defaultLow
        let footerHeight: CGFloat = 33

        dropIcon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 23, weight: .light)
        dropIcon.setAccessibilityElement(false)
        dropLabel.alignment = .center
        dropNote.alignment = .center
        empty.orientation = .vertical
        empty.alignment = .centerX
        empty.spacing = 4
        empty.addArrangedSubview(dropIcon)
        empty.addArrangedSubview(dropLabel)
        empty.addArrangedSubview(dropNote)
        setupModeButton.bezelStyle = .rounded
        setupModeButton.controlSize = .small
        setupModeButton.target = self
        setupModeButton.action = #selector(toggleSetupMode)
        empty.addArrangedSubview(setupModeButton)

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("file"))
        column.minWidth = 100
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        column.title = "Name"
        let sizeColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("size"))
        sizeColumn.title = "Size"
        sizeColumn.resizingMask = []
        table.addTableColumn(sizeColumn)
        table.style = .plain
        table.allowsColumnReordering = false
        table.allowsColumnResizing = false
        let columnHeader = FileListHeader(frame: NSRect(x: 0, y: 0, width: 200, height: Readability.shared.columnHeaderHeight))
        columnHeader.sort = { [weak self] column in self?.sortItems(column) }
        table.headerView = columnHeader
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.rowHeight = module.iconSize.listRowHeight + Readability.shared.extraRowHeight
        table.intercellSpacing = NSSize(width: 0, height: 1)
        table.backgroundColor = .clear
        table.delegate = self
        table.dataSource = self
        table.target = self
        table.doubleAction = #selector(openSelectedFile)
        table.fileMenu = { [weak self] in self?.fileMenu(at: $0) }
        table.allowsMultipleSelection = true
        table.onPreview = { [weak self] in self?.previewSelectedItem() ?? false }
        table.onOpenSelection = { [weak self] in self?.openSelection() ?? false }
        configureScroll(scroll, showing: table)
        table.registerForDraggedTypes([moduleReorderType, .fileURL])
        table.dropTarget = dropArea
        table.setDraggingSourceOperationMask([.move, .link], forLocal: true)
        table.setDraggingSourceOperationMask([], forLocal: false)

        thumbnailLayout.itemSize = module.iconSize.thumbnailSize
        thumbnailLayout.minimumInteritemSpacing = 4
        thumbnailLayout.minimumLineSpacing = 4
        thumbnailLayout.sectionInset = NSEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
        grid.collectionViewLayout = thumbnailLayout
        grid.backgroundColors = [.clear]
        grid.isSelectable = true
        grid.register(ModuleThumbnail.self, forItemWithIdentifier: ModuleThumbnail.reuseIdentifier)
        grid.delegate = self
        grid.dataSource = self
        grid.fileMenu = { [weak self] in self?.fileMenu(at: $0) }
        grid.allowsMultipleSelection = true
        grid.onOpen = { [weak self] in self?.openItem(at: $0) }
        grid.onPreview = { [weak self] in self?.previewSelectedItem() ?? false }
        grid.onOpenSelection = { [weak self] in self?.openSelection() ?? false }
        grid.onFreeDrop = { [weak self] info, apply in self?.freeDrop(info, apply: apply) ?? false }
        grid.registerForDraggedTypes([moduleReorderType, .fileURL])
        grid.dropTarget = dropArea
        grid.setDraggingSourceOperationMask([.move, .link], forLocal: true)
        grid.setDraggingSourceOperationMask([], forLocal: false)
        configureScroll(gridScroll, showing: grid)

        dropArea.accent = accent
        dropArea.springOpen = { [weak self] url, opened in
            guard let self, let parent = self.browsedFolder(),
                  parent.url.path == url.deletingLastPathComponent().path,
                  LinkedFolder.browsingChild(named: url.lastPathComponent, in: parent.url) != nil else { return }
            let trail = self.folderTrail + [url.lastPathComponent]
            self.refreshFolder(trail: trail) { [weak self] in
                if self?.folderTrail == trail { opened() }
            }
        }
        dropArea.folderAt = { [weak self] in self?.folderTarget(at: $0, sources: $1) }
        dropArea.onDrop = { [weak self] in self?.receiveDrop($0, folderTarget: $1) ?? false }
        dropArea.dropTitle = { [weak self] in self?.dropTitle(for: $0) }
        dropArea.isOwnDrag = { [weak self] sender in
            guard let self, let view = sender.draggingSource as? NSView else { return false }
            return view === self.table || view === self.grid
        }
        let body = moduleBody
        surface.tabStrip = dividerTabs
        dividerTabs.onStripChanged = { [weak self] in
            guard let self, self.theme?.usesSlabTexture == true else { return }
            self.surface.needsDisplay = true
        }
        dividerTabs.isHidden = true
        dividerTabs.onMove = { [weak self] in self?.onMoveTab?($0, $1) }
        dividerTabs.onSelect = { [weak self] in self?.onSelectTab?($0) }
        for view in [dividerTabs, header, body, count, linkedLabel, folderPath, linkedCount] as [NSView] { surface.addSubview(view) }
        for view in [folderBar, dropArea, divider, sidebar] as [NSView] { body.addSubview(view) }
        configureSidebar()
        folderBar.orientation = .horizontal
        folderBar.alignment = .centerY
        folderBar.spacing = 4
        folderBar.edgeInsets = NSEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        folderBar.wantsLayer = true
        folderBar.layer?.cornerRadius = 8
        folderBack.image = symbolImage("chevron.left").withSymbolConfiguration(breadcrumbSymbolStyle)
        folderBack.isBordered = false
        folderBack.toolTip = "Go to parent folder"
        folderBack.setAccessibilityLabel("Go to parent folder")
        folderBack.target = self
        folderBack.action = #selector(goToParentFolder)
        folderBar.isHidden = true
        for view in [headerIcon, title, viewPicker, scratchpadButton, more, fullScreenButton] as [NSView] { header.addSubview(view) }
        surface.addSubview(clock)
        clock.onResize = { [weak self] in self?.fitTabsToClock() }
        dropArea.menu = fileMenu(at: -1)
        empty.menu = fileMenu(at: -1)
        dropLabel.menu = fileMenu(at: -1)
        dropNote.menu = fileMenu(at: -1)
        dropIcon.menu = fileMenu(at: -1)
        scroll.menu = fileMenu(at: -1)
        gridScroll.menu = fileMenu(at: -1)
        dropArea.addSubview(scroll)
        dropArea.addSubview(gridScroll)
        dropArea.addSubview(empty)
        dropArea.installMessage()
        installMoveNotice()
        dropArea.layer?.masksToBounds = true
        for view in [dividerTabs, header, headerIcon, title, viewPicker, scratchpadButton, more, fullScreenButton, clock, body,
                     folderBar, dropArea, divider, scratchpad, count, linkedLabel, folderPath, linkedCount, scroll, gridScroll, empty] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        bodyBottom = body.bottomAnchor.constraint(equalTo:surface.bottomAnchor,constant:module.isCardOnly ? -8 : -footerHeight)
        bodyBottom.priority = .init(999)
        NSLayoutConstraint.activate([
            contentTop,
            dividerTabs.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            dividerTabs.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            dividerTabsHeight,
            headerTop,
            header.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: 13),
            header.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -10),
            headerHeight,
            headerIcon.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 2),
            headerIcon.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            headerIcon.widthAnchor.constraint(equalToConstant: 16),
            headerIcon.heightAnchor.constraint(equalToConstant: 16),
            title.leadingAnchor.constraint(equalTo: headerIcon.trailingAnchor, constant: 8),
            title.trailingAnchor.constraint(lessThanOrEqualTo: module.isCardOnly ? scratchpadButton.leadingAnchor : viewPicker.leadingAnchor, constant: -6),
            title.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            viewPicker.trailingAnchor.constraint(equalTo: scratchpadButton.leadingAnchor, constant: -8),
            viewPicker.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            scratchpadButton.trailingAnchor.constraint(equalTo: more.leadingAnchor, constant: -2),
            scratchpadButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            scratchpadButton.widthAnchor.constraint(equalToConstant: 27),
            scratchpadButton.heightAnchor.constraint(equalToConstant: 27),
            more.trailingAnchor.constraint(equalTo: fullScreenButton.leadingAnchor),
            buttonAtEdge,
            clock.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -Self.clockInset),
            clockCenter,
            fullScreenButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            fullScreenWidth,
            fullScreenButton.heightAnchor.constraint(equalToConstant: 28),
            more.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            more.widthAnchor.constraint(equalToConstant: 28),
            more.heightAnchor.constraint(equalToConstant: 28),
            bodyTop,
            body.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: Self.bodyInset),
            body.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -Self.bodyInset),
            bodyBottom,
            folderBar.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            folderBar.trailingAnchor.constraint(equalTo: dropArea.trailingAnchor),
            folderBar.topAnchor.constraint(equalTo: body.topAnchor),
            folderBarHeight,
            folderBarBottomGap,
            dropArea.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            scroll.topAnchor.constraint(equalTo: dropArea.topAnchor, constant: listTopInset),
            scroll.bottomAnchor.constraint(equalTo: dropArea.bottomAnchor, constant: -4),
            scroll.leadingAnchor.constraint(equalTo: dropArea.leadingAnchor, constant: 5),
            scroll.trailingAnchor.constraint(equalTo: dropArea.trailingAnchor, constant: -5),
            gridScroll.topAnchor.constraint(equalTo: scroll.topAnchor),
            gridScroll.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            gridScroll.leadingAnchor.constraint(equalTo: dropArea.leadingAnchor, constant: 4),
            gridScroll.trailingAnchor.constraint(equalTo: dropArea.trailingAnchor, constant: -4),
            empty.centerXAnchor.constraint(equalTo: dropArea.centerXAnchor),
            empty.centerYAnchor.constraint(equalTo: dropArea.centerYAnchor),
            dropLabel.widthAnchor.constraint(lessThanOrEqualTo: dropArea.widthAnchor, constant: -12),
            dropNote.widthAnchor.constraint(lessThanOrEqualTo: dropArea.widthAnchor, constant: -12),
            count.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: 15),
            count.trailingAnchor.constraint(lessThanOrEqualTo: surface.trailingAnchor, constant: -20),
            count.centerYAnchor.constraint(equalTo: surface.bottomAnchor, constant: -footerHeight / 2),
            linkedLabel.leadingAnchor.constraint(equalTo: count.leadingAnchor),
            linkedLabel.centerYAnchor.constraint(equalTo: count.centerYAnchor),
            folderPath.leadingAnchor.constraint(equalTo: linkedLabel.trailingAnchor, constant: 4),
            folderPath.trailingAnchor.constraint(lessThanOrEqualTo: linkedCount.leadingAnchor, constant: -8),
            folderPathWidth,
            linkedCount.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -20),
            linkedCount.centerYAnchor.constraint(equalTo: count.centerYAnchor),
            folderPath.centerYAnchor.constraint(equalTo: count.centerYAnchor),
            folderPathHeight
        ])
        for handle in corners {
            handle.translatesAutoresizingMaskIntoConstraints = false
            surface.addSubview(handle)
            NSLayoutConstraint.activate([
                handle.widthAnchor.constraint(equalToConstant: 17),
                handle.heightAnchor.constraint(equalToConstant: 17),
                handle.corner.left ? handle.leadingAnchor.constraint(equalTo: surface.leadingAnchor)
                    : handle.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
                handle.corner.top ? handle.topAnchor.constraint(equalTo: surface.topAnchor)
                    : handle.bottomAnchor.constraint(equalTo: surface.bottomAnchor)
            ])
        }
        scratchpadLayouts = [
            .closed: [
                dropArea.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                dropArea.bottomAnchor.constraint(equalTo: body.bottomAnchor)
            ],
            .beside: [
                dropArea.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                divider.leadingAnchor.constraint(equalTo: dropArea.trailingAnchor),
                divider.topAnchor.constraint(equalTo: body.topAnchor),
                divider.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                divider.widthAnchor.constraint(equalToConstant: 8),
                sidebar.leadingAnchor.constraint(equalTo: divider.trailingAnchor),
                sidebar.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                sidebar.topAnchor.constraint(equalTo: body.topAnchor),
                sidebar.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                scratchpadWidth
            ],
            .below: [
                dropArea.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                divider.topAnchor.constraint(equalTo: dropArea.bottomAnchor),
                divider.leadingAnchor.constraint(equalTo: body.leadingAnchor),
                divider.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                divider.heightAnchor.constraint(equalToConstant: 8),
                sidebar.topAnchor.constraint(equalTo: divider.bottomAnchor),
                sidebar.leadingAnchor.constraint(equalTo: body.leadingAnchor),
                sidebar.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                sidebar.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                scratchpadHeight
            ],
            .cardsBelow: [
                dropArea.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                divider.topAnchor.constraint(equalTo: dropArea.bottomAnchor),
                divider.leadingAnchor.constraint(equalTo: body.leadingAnchor),
                divider.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                divider.heightAnchor.constraint(equalToConstant: 8),
                sidebar.topAnchor.constraint(equalTo: divider.bottomAnchor),
                sidebar.centerXAnchor.constraint(equalTo: body.centerXAnchor),
                sidebar.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                scratchpadWidth, scratchpadHeight
            ],
            .cardsOnly: [
                dropArea.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                dropArea.bottomAnchor.constraint(equalTo: body.bottomAnchor),
                sidebar.leadingAnchor.constraint(equalTo: body.leadingAnchor),
                sidebar.trailingAnchor.constraint(equalTo: body.trailingAnchor),
                sidebar.topAnchor.constraint(equalTo: body.topAnchor),
                sidebar.bottomAnchor.constraint(equalTo: body.bottomAnchor)
            ]
        ]
    }

    private func configureSidebar() {
        sidebar.translatesAutoresizingMaskIntoConstraints = false
        sidebarMode.segmentDistribution = .fillEqually
        sidebarMode.controlSize = .small
        sidebarMode.target = self
        sidebarMode.action = #selector(chooseSidebarMode)
        sidebarMode.setAccessibilityLabel("Module sidebar")
        cardsView.sizingOptions = []
        panel.onCardEvent = { [weak self] in self?.handleCardEvent($0) == true }
        let contents: [NSView] = module.isCardOnly ? [cardsView] : [sidebarMode, scratchpad, cardsView]
        for view in contents {
            view.translatesAutoresizingMaskIntoConstraints = false
            sidebar.addSubview(view)
            view.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor).isActive = true
            view.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor).isActive = true
        }
        if module.isCardOnly {
            NSLayoutConstraint.activate([
                cardsView.topAnchor.constraint(equalTo: sidebar.topAnchor),
                cardsView.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor)
            ])
        } else {
            // The note starts level with the first card, which has the card list's own space above it.
            let gap: CGFloat = 3
            NSLayoutConstraint.activate([
                sidebarMode.topAnchor.constraint(equalTo: sidebar.topAnchor),
                sidebarMode.heightAnchor.constraint(equalToConstant: 23),
                cardsView.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor)
            ])
            let cardsBelowPicker = cardsView.topAnchor.constraint(equalTo: sidebarMode.bottomAnchor, constant: gap)
            sidebarStacks = [
                .picker: [
                    scratchpad.topAnchor.constraint(equalTo: sidebarMode.bottomAnchor, constant: gap + ModuleCardsView.listInset),
                    scratchpad.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor),
                    cardsBelowPicker
                ],
                .note: [
                    scratchpad.topAnchor.constraint(equalTo: sidebar.topAnchor),
                    scratchpad.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor),
                    cardsBelowPicker
                ],
                .noteAndCards: [
                    scratchpad.topAnchor.constraint(equalTo: sidebar.topAnchor),
                    scratchpad.heightAnchor.constraint(equalTo: sidebar.heightAnchor, multiplier: 0.34),
                    cardsView.topAnchor.constraint(equalTo: scratchpad.bottomAnchor,
                                                   constant: Self.bodyInset - ModuleCardsView.listInset)
                ],
                .header: [
                    scratchpad.topAnchor.constraint(equalTo: sidebar.topAnchor),
                    scratchpad.heightAnchor.constraint(equalToConstant: ScratchpadView.headerHeight),
                    cardsView.topAnchor.constraint(equalTo: sidebarMode.bottomAnchor, constant: gap)
                ],
                .headerAndCards: [
                    scratchpad.topAnchor.constraint(equalTo: sidebar.topAnchor),
                    scratchpad.heightAnchor.constraint(equalToConstant: ScratchpadView.headerHeight),
                    cardsView.topAnchor.constraint(equalTo: scratchpad.bottomAnchor,
                                                   constant: Self.bodyInset - ModuleCardsView.listInset)
                ]
            ]
        }

        cardDropHighlight.isHidden = true
        surface.addSubview(cardDropHighlight, positioned: .above, relativeTo: nil)
        surface.registerForDraggedTypes([ModuleCard.pasteboardType])
        surface.cardDragged = { [weak self] card, point, reordering in
            guard let self, let drop = cardDrop(card, at: point, reordering: reordering) else { return false }
            cardDropHighlight.isMarker = drop.marker != nil
            cardDropHighlight.frame = drop.marker ?? cardDropRect
            cardDropHighlight.needsDisplay = true
            cardDropHighlight.isHidden = false
            if !cardsView.isHidden { cardsView.scrollForDrag(at: cardsView.convert(point, from: nil)) }
            return true
        }
        surface.cardDragEnded = { [weak self] in self?.cardDropHighlight.isHidden = true }
        surface.cardDropped = { [weak self] card, point, reordering in
            guard let self, let drop = cardDrop(card, at: point, reordering: reordering) else { return false }
            updateCardSidebar(open: true) { $0.insert(card, at: drop.index) }
            return true
        }
    }

    /// Where a card dropped at a point in the window would go. Without cards on show it joins the end.
    /// Returns nil where a drop would change nothing.
    private func cardDrop(_ card: ModuleCard, at point: NSPoint, reordering: Bool) -> (index: Int?, marker: CGRect?)? {
        guard cardDropRect.contains(surface.convert(point, from: nil)) else { return nil }
        guard !cardsView.isHidden,
              let gap = CardDropGap(at: cardsView.convert(point, from: nil), among: cardsView.visibleSlots) else {
            return reordering ? nil : (nil, nil)
        }
        if reordering, let current = module.cardSidebar?.cards.firstIndex(of: card),
           gap.index == current || gap.index == current + 1 { return nil }
        // Keep the whole marker in view beside a card that touches the edge.
        var marker = gap.marker
        let area = cardsView.bounds
        marker.origin.x = min(max(marker.minX, area.minX), max(area.minX, area.maxX - marker.width))
        marker.origin.y = min(max(marker.minY, area.minY), max(area.minY, area.maxY - marker.height))
        return (gap.index, surface.convert(marker.intersection(area), from: cardsView))
    }

    private var cardDropRect: CGRect {
        guard !moduleBody.isHidden else { return .null }
        if !sidebar.isHidden { return surface.convert(sidebar.bounds, from: sidebar) }
        let body = surface.convert(moduleBody.bounds, from: moduleBody)
        let width = ModuleCardSidebar.displayWidth(in: body.width)
        if panel.frame.width < 445 {
            return CGRect(x: body.midX - width / 2, y: body.minY, width: width, height: min(64, body.height / 2))
        }
        return CGRect(x: body.maxX - width, y: body.minY, width: width, height: body.height)
    }

    private func updateCardSidebar(open: Bool = false, _ update: (inout ModuleCardSidebar) -> Void) {
        var shelf = module.cardSidebar ?? ModuleCardSidebar()
        update(&shelf)
        module.cardSidebar = shelf
        if open || module.isCardOnly {
            var notes = module.scratchpad ?? ModuleScratchpad()
            notes.isOpen = true
            module.scratchpad = notes
        }
        updateScratchpadLayout()
        onChange?(module)
    }

    @objc private func chooseSidebarMode() {
        let showCards = sidebarMode.selectedSegment == 1
        updateCardSidebar { $0.showsCards = showCards }
        if !showCards { scratchpad.focus() }
    }

    @objc private func showCardsSidebar() {
        updateCardSidebar(open: true) { $0.showsCards = true }
    }

    @objc private func chooseCards() { onAddCards?() }

    func addCards(_ cards: [ModuleCard]) {
        updateCardSidebar(open: true) { shelf in cards.forEach { shelf.insert($0) } }
    }

    private func updateCardContents(open: Bool, visible: Bool? = nil, restNow: Bool = false) {
        pendingRest?.cancel()
        pendingRest = nil
        let inView = open && !isCollapsed && (visible ?? panel.isVisible)
        let showCards = inView && showingCards
        // Building the cards takes longer than anything else in a switch to them, so the note only covers them.
        if showCards { keepsCards = true } else if !inView { keepsCards = false }
        let resting = !showCards && keepsCards
        let next = showCards || resting ? module.cardSidebar?.cards ?? [] : nil
        cardsView.isHidden = !showCards
        sidebarMode.selectedSegment = module.cardSidebar?.showsCards == true ? 1 : 0
        scratchpad.isHidden = !open || !showingNote
        if scratchpad.isHidden { scratchpad.endColorEditing() }
        if !showCards || next?.contains(.sahur) != true { cardVideo.close() }
        if !showCards { cardSession.pause() }
        let doubled: [ModuleCard] = module.cardSidebar?.doubled ?? []
        let restsLater = resting && !restNow && !renderedResting && renderedCards == next && next?.allSatisfy(\.restsInPlace) == true
        if restsLater {
            let rest = DispatchWorkItem { [weak self] in
                guard let self else { return }
                updateCardContents(open: sidebarOpen, visible: visible, restNow: true)
            }
            pendingRest = rest
            DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: rest)
            return
        }
        if renderedCards != next || renderedResting != resting || renderedDoubled != doubled || renderedTheme != theme || renderedExpanded != isFullScreen {
            renderedCards = next
            renderedResting = resting
            renderedDoubled = doubled
            renderedExpanded = isFullScreen
            renderedTheme = theme
            cardsView.rootView = ModuleCardsView(cards: next ?? [], session: cardSession, move: { [weak self] card, offset in
                self?.updateCardSidebar { $0.move(card, by: offset) }
            }, remove: { [weak self] card in
                self?.updateCardSidebar { $0.remove(card) }
            }, playVideo: { [weak self] video in
                guard let self, let screen = panel.screen else { return }
                cardVideo.show(video, below: panel.frame, screen: screen)
            }, focusGame: { [weak self] in
                self?.panel.makeKey()
                self?.panel.makeFirstResponder(nil)
            }, showMenu: { [weak self] in
                self?.showCardMenu($0)
            }, standalone: module.isCardOnly, theme: theme, expanded: isFullScreen, doubled: doubled, toggleDouble: { [weak self] card in
                self?.updateCardSidebar { $0.toggleDouble(card) }
            }, resting: resting)
        }
    }

    /// The card's own menu, opened from the keyboard.
    private func showCardMenu(_ card: ModuleCard) {
        guard let cards = module.cardSidebar?.cards, let index = cards.firstIndex(of: card),
              let slot = CardSlotView.all(in: cardsView).first(where: { $0.card == card }) else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (title, offset, enabled) in [(module.isCardOnly ? "Move Earlier" : "Move Up", -1, index > 0),
                                         (module.isCardOnly ? "Move Later" : "Move Down", 1, index < cards.count - 1)] {
            let item = makeMenuItem(title, action: #selector(moveCard(_:)), value: card.rawValue)
            item.tag = offset
            item.isEnabled = enabled
            menu.addItem(item)
        }
        menu.addItem(.separator())
        if module.isCardOnly {
            let double = makeMenuItem("Double Size", action: #selector(toggleDoubleCard(_:)), value: card.rawValue)
            double.state = module.cardSidebar?.doubled.contains(card) == true ? .on : .off
            double.isEnabled = cards.count > 1
                && CardGrid.columns(in: cardsView.bounds.width, spacing: CardFit.spacing) > 1
            menu.addItem(double)
            menu.addItem(.separator())
        }
        if card == .browser {
            for action in BrowserSession.shared.actions {
                let item = makeMenuItem(action.title, action: #selector(BrowserSession.runAction(_:)), value: action.title)
                item.target = BrowserSession.shared
                item.isEnabled = action.enabled
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }
        menu.addItem(makeMenuItem("Remove Card", action: #selector(removeCard(_:)), value: card.rawValue))
        let area = slot.convert(slot.bounds, to: cardsView)
        menu.popUp(positioning: nil, at: NSPoint(x: area.minX + 24, y: cardsView.isFlipped ? area.minY + 30 : area.maxY - 30), in: cardsView)
    }

    private func menuCard(_ sender: NSMenuItem) -> ModuleCard? {
        (sender.representedObject as? String).flatMap(ModuleCard.init(rawValue:))
    }

    @objc private func toggleDoubleCard(_ sender: NSMenuItem) {
        guard let card = menuCard(sender) else { return }
        updateCardSidebar { $0.toggleDouble(card) }
    }

    @objc private func moveCard(_ sender: NSMenuItem) {
        guard let card = menuCard(sender) else { return }
        updateCardSidebar { $0.move(card, by: sender.tag) }
    }

    @objc private func removeCard(_ sender: NSMenuItem) {
        guard let card = menuCard(sender) else { return }
        updateCardSidebar { $0.remove(card) }
    }

    /// A running game takes its keys unless the file list or a text field has focus.
    private func handleCardEvent(_ event: NSEvent) -> Bool {
        let blocks = !renderedResting && renderedCards?.contains(.blockfall) == true && cardSession.blocks.running
        let bay = !renderedResting && renderedCards?.contains(.glimmerBay) == true && cardSession.bay.mode == .playing
        guard blocks || bay else { return false }
        let filesFocused = panel.firstResponder === table || panel.firstResponder === grid
        if event.type == .leftMouseDown {
            // Clicking back on the cards returns the keys to the game.
            if filesFocused, cardsView.bounds.contains(cardsView.convert(event.locationInWindow, from: nil)) {
                panel.makeFirstResponder(nil)
            }
            return false
        }
        // Focus that Tab has moved to a button belongs to that button, not to the game.
        let buttonFocused = panel.keyboardNavigating && panel.firstResponder !== panel
        guard event.type == .keyDown, !filesFocused, !buttonFocused, !(panel.firstResponder is NSTextView),
              BrowserWebView.holding(panel.firstResponder) == nil,
              event.modifierFlags.isDisjoint(with: [.control, .command, .option]) else { return false }
        if blocks, cardSession.blocks.handle(event.keyCode, repeating: event.isARepeat) { return true }
        return bay && cardSession.bay.handle(event.keyCode, repeating: event.isARepeat)
    }

    // AppKit can order a hosting window out without removing its SwiftUI
    // hierarchy. Remove live cards explicitly so hidden tabs stop polling,
    // playing audio and using the camera.
    func refreshCardVisibility() {
        updateCardContents(open: sidebarOpen)
    }

    func suspendCards() {
        updateCardContents(open: sidebarOpen, visible: false)
        cardDropHighlight.isHidden = true
    }

    // Exercise the real AppKit layout and hosting view without showing a
    // window or modifying a user's saved desktop.
    func checkStandaloneCardLayout() {
        precondition(module.isCardOnly)
        for width in [CGFloat(244), CGFloat(520)] {
            var frame = panel.frame
            frame.size = CGSize(width: width, height: 210)
            panel.setFrame(frame, display: false)
            updateScratchpadLayout(for: frame.size)
            updateCardContents(open: true, visible: true)
            surface.layoutSubtreeIfNeeded()
            precondition(activeScratchpadLayout == .cardsOnly)
            precondition(dropArea.isHidden && divider.isHidden && viewPicker.isHidden)
            precondition(count.isHidden && folderPath.isHidden && sidebarMode.superview == nil)
            precondition(!sidebar.isHidden && !cardsView.isHidden && renderedCards == module.cardSidebar?.cards)
            precondition(abs(sidebar.frame.width - moduleBody.bounds.width) < 1)
            precondition(abs(sidebar.frame.height - moduleBody.bounds.height) < 1)
            precondition(abs(cardsView.frame.width - sidebar.bounds.width) < 1)
            precondition(abs(cardsView.frame.height - sidebar.bounds.height) < 1)
            precondition(!cardDropRect.isEmpty &&
                         cardDropRect.contains(CGPoint(x: cardDropRect.midX, y: cardDropRect.midY)))
        }
        let originalCards = module.cardSidebar?.cards ?? []
        updateCardSidebar { $0.insert(.worldClock) }
        updateCardSidebar { $0.insert(.worldClock) }
        precondition(module.cardSidebar?.cards == originalCards + [.worldClock])
        checkCardDrops()
        checkCardRemoval()
        precondition(!receiveDrop([URL(fileURLWithPath: "/tmp/card-panel-test")], folderTarget: nil))
        updateCardContents(open: true, visible: true)
        precondition(renderedCards == module.cardSidebar?.cards)
        checkCardSession()
        checkCardTheme()
        checkBandSpacing()
        suspendCards()
        precondition(cardsView.isHidden && renderedCards == nil && !renderedResting)
    }

    /// Enlarges a card on the real layout and drops another beside it.
    private func checkDoubleSize(_ cards: [ModuleCard], lay: (CGFloat) -> Void, point: (Int, CGFloat, CGFloat) -> NSPoint) {
        func frames() -> [CGRect] { cardsView.visibleSlots.sorted { $0.index < $1.index }.map(\.frame) }
        updateCardSidebar { $0.cards = cards; $0.toggleDouble(.calculator) }
        lay(860)
        var shown = frames()
        precondition(shown.count == 3 && shown.allSatisfy { cardsView.bounds.insetBy(dx: -1, dy: -1).contains($0) })
        precondition(abs(shown[0].width - 2 * shown[1].width - CardFit.spacing) < 1 && abs(shown[0].height - 2 * shown[1].height - CardFit.spacing) < 1)
        precondition(abs(shown[1].minX - shown[2].minX) < 1 && abs(shown[2].maxY - shown[0].maxY) < 1)
        // Dropping on the lower small card goes by that card, not the large one beside it.
        precondition(surface.cardDragged?(.calculator, point(2, 0.9, 0.5), true) == true)
        precondition(abs(cardDropHighlight.frame.height - shown[2].height) < 1)
        surface.cardDragEnded?()
        precondition(surface.cardDropped?(.weather, point(2, 0.1, 0.5), false) == true)
        precondition(module.cardSidebar?.cards == [.calculator, .worldClock, .weather, .life])
        updateCardSidebar { $0.remove(.weather) }
        // Two columns give the large card the full width, and one column has no room for it.
        lay(520)
        shown = frames()
        precondition(abs(shown[0].width - 2 * shown[1].width - CardFit.spacing) < 1 && shown[1].minY > shown[0].maxY)
        // Larger text doesn't take the double size away where two columns still fit.
        for larger in [true, false] {
            Readability.shared.preview(larger: larger, strong: false)
            lay(440)
            shown = frames()
            precondition(abs(shown[0].width - 2 * shown[1].width - CardFit.spacing) < 1)
        }
        lay(244)
        shown = frames()
        precondition(abs(shown[0].width - shown[1].width) < 1 && abs(shown[0].height - shown[1].height) < 4)
        updateCardSidebar { $0.toggleDouble(.calculator) }
    }

    /// Tab goes on to the next card only once it is loaded, even in a module too short to show its edge.
    func checkShortCardList() {
        let original = module.cardSidebar, frame = panel.frame
        updateCardSidebar { $0.cards = [.calculator, .worldClock, .life] }
        panel.setFrame(CGRect(origin: frame.origin, size: CGSize(width: 244, height: 160)), display: false)
        updateScratchpadLayout(for: panel.frame.size)
        updateCardContents(open: true, visible: true)
        func settle() {
            surface.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        }
        settle()
        func loaded() -> [ModuleCard] { CardSlotView.all(in: cardsView).map(\.card) }
        precondition(!loaded().contains(.life))
        for (card, next) in [(ModuleCard.calculator, ModuleCard.worldClock), (.worldClock, .life)] {
            guard let slot = CardSlotView.all(in: cardsView).first(where: { $0.card == card }),
                  let scroll = slot.enclosingScrollView, let document = scroll.documentView else {
                preconditionFailure("\(card.rawValue) is not loaded")
            }
            let place: CGRect = slot.convert(slot.bounds, to: document)
            let control = FocusRevealView(frame: CGRect(x: place.midX - 10, y: place.midY - 10, width: 20, height: 20))
            document.addSubview(control)
            settle()
            precondition(loaded().contains(next))
            precondition(scroll.contentView.bounds.contains(control.frame))
            control.removeFromSuperview()
        }
        updateCardSidebar { $0 = original ?? ModuleCardSidebar() }
        panel.setFrame(frame, display: false)
        settle()
    }

    /// Removing a card from the keyboard menu forgets its Double Size, as the pointer menu does.
    private func checkCardRemoval() {
        let original = module.cardSidebar
        updateCardSidebar { $0 = ModuleCardSidebar(); $0.insert(.calculator); $0.toggleDouble(.calculator) }
        precondition(module.cardSidebar?.doubled == [.calculator])
        let item = NSMenuItem()
        item.representedObject = ModuleCard.calculator.rawValue
        removeCard(item)
        precondition(module.cardSidebar?.cards.isEmpty == true && module.cardSidebar?.doubled.isEmpty == true)
        updateCardSidebar { $0 = original ?? ModuleCardSidebar() }
    }

    /// Drops cards on the real card layout, in one column and side by side.
    private func checkCardDrops() {
        let original = module.cardSidebar, size = panel.frame.size
        func lay(_ width: CGFloat) {
            panel.setFrame(CGRect(origin: panel.frame.origin, size: CGSize(width: width, height: 560)), display: false)
            updateScratchpadLayout(for: panel.frame.size)
            updateCardContents(open: true, visible: true)
            surface.layoutSubtreeIfNeeded()
            // SwiftUI places its cards on the next pass of the run loop.
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            surface.layoutSubtreeIfNeeded()
        }
        func point(_ index: Int, _ x: CGFloat, _ y: CGFloat) -> NSPoint {
            guard let frame = cardsView.visibleSlots.first(where: { $0.index == index })?.frame else {
                preconditionFailure("Card \(index) has no frame")
            }
            return cardsView.convert(CGPoint(x: frame.minX + frame.width * x, y: frame.minY + frame.height * y), to: nil)
        }
        let start: [ModuleCard] = [.calculator, .worldClock, .life]
        for width in [CGFloat(244), CGFloat(600)] {
            let across = width > 400
            updateCardSidebar { $0.cards = start }
            lay(width)
            precondition(cardsView.visibleSlots.count == 3)
            // Every card is a magnified copy of the Island's, whatever the module's shape.
            for frame in cardsView.visibleSlots.map(\.frame) {
                let shape = frame.height / frame.width * CardFit.card.width
                precondition(abs(shape - IslandDashboardModule.cardHeight) < 1)
            }
            // A card dropped beside itself stays put and shows no marker.
            precondition(surface.cardDragged?(.calculator, point(0, 0.5, 0.5), true) == false)
            let afterSecond = point(1, across ? 0.9 : 0.5, across ? 0.5 : 0.9)
            precondition(surface.cardDragged?(.calculator, afterSecond, true) == true)
            precondition(!cardDropHighlight.isHidden && cardDropHighlight.isMarker)
            precondition(surface.bounds.contains(cardDropHighlight.frame))
            precondition(across == (cardDropHighlight.frame.height > cardDropHighlight.frame.width))
            surface.cardDragEnded?()
            precondition(cardDropHighlight.isHidden && module.cardSidebar?.cards == start)
            precondition(surface.cardDropped?(.calculator, afterSecond, true) == true)
            precondition(module.cardSidebar?.cards == [.worldClock, .calculator, .life])
            lay(width)
            // A copy from elsewhere lands where it is dropped.
            precondition(surface.cardDropped?(.weather, point(0, 0.1, 0.1), false) == true)
            precondition(module.cardSidebar?.cards == [.weather, .worldClock, .calculator, .life])
        }
        checkDoubleSize(start, lay: lay, point: point)
        module.cardSidebar = original
        panel.setFrame(CGRect(origin: panel.frame.origin, size: size), display: false)
        updateScratchpadLayout(for: size)
        updateCardContents(open: true, visible: true)
        surface.layoutSubtreeIfNeeded()
    }

    /// Changes the theme as the appearance editor does, and expects the cards to follow.
    private func checkCardTheme() {
        for next: ModuleTheme? in [.walnut, .pine, .vaporwave, .aqua, .departures, .macOS, .macOSDark, .matcha, nil] {
            var background = module.background ?? ModuleBackground()
            if let next { background.applyTheme(next) } else { background.theme = nil }
            updateAppearance(background: background, size: module.iconSize)
            precondition(theme == next && renderedTheme == next && cardsView.rootView.theme == next)
            updateCardContents(open: true, visible: true)
            precondition(cardsView.rootView.theme == next && cardsView.rootView.cards == module.cardSidebar?.cards)
        }
    }

    /// Expects equal space below a textured title band and beside the content, and no extra space elsewhere.
    private func checkBandSpacing() {
        let original = module.background
        for next in ModuleTheme.allCases {
            var background = module.background ?? ModuleBackground()
            background.applyTheme(next)
            updateAppearance(background: background, size: module.iconSize)
            surface.layoutSubtreeIfNeeded()
            let gap = surface.bounds.maxY - ModuleSurface.bandHeight - moduleBody.frame.maxY
            let expected = next.panelTexture == nil ? 3 : moduleBody.frame.minX - ModuleCardsView.listInset
            precondition(abs(gap - expected) < 0.5)
        }
        updateAppearance(background: original ?? ModuleBackground(), size: module.iconSize)
    }

    /// Plays Blockfall through the panel's own key handling, then hides and reopens the cards.
    private func checkCardSession() {
        func press(_ code: UInt16, _ flags: NSEvent.ModifierFlags = []) -> Bool {
            handleCardEvent(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                             windowNumber: panel.windowNumber, context: nil, characters: "",
                                             charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)!)
        }
        let blocks = cardSession.blocks
        blocks.play(wide: false)
        precondition(!press(124)) // No Blockfall card in this panel yet.
        blocks.pause()
        updateCardSidebar { $0.insert(.blockfall) }
        updateCardContents(open: true, visible: true)
        precondition(!press(124))
        blocks.play(wide: false)
        panel.makeFirstResponder(nil)
        let x = blocks.board.x
        precondition(press(124) && blocks.board.x == x + 1 && !press(124, .command))
        cardSession.calculator.press("7")
        for card in [ModuleCard.sweets, .mixer, .radio, .paintChips, .rubberStamps, .kitchenTimer,
                     .golf, .minefield, .beatBox, .diceTray, .moonDial, .honeyRoad, .glimmerBay, .stackReader,
                     .qrMaker, .lavaLamp, .zenGarden, .rainWindow, .fishTank, .paint, .pixelPad, .spinArt, .pocketSynth,
                     .tipSplitter, .luckyBall, .fortuneCookie, .whitePaper, .crossword, .cryptogram, .sudoku, .memoryMatch, .slidingTiles,
                     .sunClock, .metronome, .starMap, .threePeaks, .kaleidoscope, .musicBox, .gita, .artGallery, .typewriter,
                     .bubbleWrap, .newtonsCradle, .fidgetSpinner, .switchPanel, .pinArt, .worryBeads, .magneticSand, .slime] {
            updateCardSidebar { $0.insert(card) }
        }
        updateCardContents(open: true, visible: true)
        surface.layoutSubtreeIfNeeded()
        let sweets = cardSession.sweets.board
        cardSession.sweets.tap(3)
        cardSession.mines.click(17)
        let mines = cardSession.mines.board
        let dice = cardSession.dice.dice
        let mile = cardSession.trail.trail.mile
        cardSession.life.step()
        cardSession.life.playing = true
        let life = cardSession.life.board
        blocks.pause()
        precondition(!press(124))
        cardSession.bay.start()
        precondition(press(124) && !press(124, .command))
        suspendCards()
        precondition(cardSession.bay.mode == .paused)
        precondition(!blocks.running && !cardSession.life.playing && !press(124))
        updateCardContents(open: true, visible: true)
        precondition(blocks.started && blocks.board.x == x + 1)
        precondition(cardSession.life.board == life && cardSession.life.generation == 1)
        precondition(cardSession.calculator.display == "7")
        precondition(cardSession.sweets.board == sweets && cardSession.sweets.selected == 3)
        precondition(cardSession.mines.board == mines && !mines.open.isEmpty && cardSession.dice.dice == dice)
        precondition(cardSession.trail.trail.mile == mile && cardSession.bay.mode == .paused)
        precondition(!SoundMixer.shared.playing && RadioTuner.shared.current == nil && !BeatBox.shared.playing && !KitchenTimer.shared.running)
        precondition(!RainSound.shared.playing && !PocketSynth.shared.sounding && !PixelPad.shared.playing && !SpinArt.shared.running)
        precondition(!Metronome.shared.playing && !MusicBox.shared.playing)
    }

    /// Switches the text size and contrast, then follows the keyboard through the panel's own controls.
    func checkReadability() {
        let readability = Readability.shared
        let larger = readability.larger, strong = readability.strong
        let original = module, changed = onChange
        defer {
            readability.preview(larger: larger, strong: strong)
            module = original
            onChange = changed
            refreshReadability()
        }
        var changes = 0
        onChange = { _ in changes += 1 }
        let frame = panel.frame
        readability.preview(larger: false, strong: false)
        refreshReadability()
        surface.layoutSubtreeIfNeeded()
        let row = table.rowHeight, titleSize = title.font!.pointSize
        precondition(count.font!.pointSize == 11 && linkedLabel.font!.pointSize == 11)
        readability.preview(larger: true, strong: true)
        refreshReadability()
        surface.layoutSubtreeIfNeeded()
        // Neither setting may move, resize or save the module.
        precondition(panel.frame == frame && changes == 0)
        precondition(count.font!.pointSize > 11 && title.font!.pointSize > titleSize)
        updateCardContents(open: true, visible: true)
        precondition(cardsView.rootView.cards.isEmpty || cardsView.rootView.scalesCards)
        for control in [scratchpadButton, more] as [NSView] { precondition(control.canBecomeKeyView && control.acceptsFirstResponder) }
        panel.keyboardNavigating = true
        precondition(cardSession.keyboard.active)
        guard module.acceptsFileContent else {
            panel.keyboardNavigating = false
            precondition(!cardSession.keyboard.active)
            return
        }
        precondition(table.rowHeight == row + readability.extraRowHeight)
        let heading = table.headerView as! FileListHeader
        precondition(heading.frame.height == readability.columnHeaderHeight)
        precondition(table.tableColumns.last!.width == readability.sizeWidth)
        let names = heading.columns.map(\.name)
        precondition(names.first == "Name" && names.last == "Size")
        precondition(zip(heading.columns, heading.columns.dropFirst()).allSatisfy { $0.area.maxX == $1.area.minX })
        func press(_ code: UInt16, _ view: NSView) {
            view.keyDown(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                windowNumber: panel.windowNumber, context: nil, characters: "",
                                                charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)!)
        }
        let sort = heading.sort
        var sorted: String?
        heading.sort = { sorted = $0 }
        for _ in names { press(KeyCode.right, heading) }
        press(KeyCode.returnKey, heading)
        precondition(sorted == "Size")
        for _ in names { press(KeyCode.left, heading) }
        press(KeyCode.space, heading)
        precondition(sorted == "Name")
        heading.sort = sort
        let list = usesListView
        // Tab reaches the headings in the list and skips them in the thumbnail view.
        precondition(heading.canBecomeKeyView == !scroll.isHiddenOrHasHiddenAncestor)
        press(list ? KeyCode.right : KeyCode.left, viewPicker)
        precondition(usesListView != list)
        press(KeyCode.returnKey, viewPicker)
        precondition(usesListView == list)
        // Arriving by shortcut selects a file even when the file list already has the focus.
        let shown = displayedURLs
        showItems([Bundle.main.bundleURL])
        focusFiles()
        table.deselectAll(nil)
        grid.deselectAll(nil)
        focusFirstStop()
        precondition(isCollapsed || (usesListView ? table.selectedRow == 0 : grid.selectionIndexPaths == [IndexPath(item: 0, section: 0)]))
        showItems(shown)
        KeyboardReturn.begin()
        precondition(!panel.canBecomeKey)
        KeyboardReturn.cancel()
        precondition(panel.canBecomeKey)
        panel.keyboardNavigating = false
        precondition(!cardSession.keyboard.active)
    }

    /// Fills a display and returns on an unshown panel. Nothing about the trip may reach the saved module.
    func checkFullScreen() {
        guard let screen = NSScreen.main else { return }
        func saved() -> Data {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return try! encoder.encode(module)
        }
        let original = module
        let changed = onChange
        defer {
            onChange = changed
            module = original
            applyCollapse()
            updateScratchpadLayout()
            if !module.isCardOnly { update() }
        }
        onChange = nil
        for collapsed in [false, true] {
            module.collapsed = collapsed
            applyCollapse()
            var changes = 0
            onChange = { _ in changes += 1 }
            surface.layoutSubtreeIfNeeded()
            let before = saved(), home = panel.frame, icons = thumbnailLayout.itemSize, button = fullScreenButton.frame
            enterFullScreen(on: screen)
            surface.layoutSubtreeIfNeeded()
            precondition(Self.fullScreenModule === self && panel.frame == Self.fullScreenArea(screen))
            precondition(!moduleBody.isHidden && corners.allSatisfy(\.isHidden) && header.positionLocked)
            let showsClock = Self.showsClock(screen: screen.frame, area: panel.frame)
            precondition(clock.isRunning == showsClock && clock.isHidden != showsClock)
            if showsClock {
                precondition(!clock.stringValue.isEmpty)
                checkClock(tabbed: module.stack != nil)
            }
            // Renaming or recoloring a tab reapplies its saved frame.
            configureStack(module.stack, tabs: [], soloFrame: module.frame)
            precondition(panel.frame == Self.fullScreenArea(screen))
            if showsClock {
                // Tabs move the clock up beside them, and the header's buttons back to its end.
                let membership = module.stack
                let tabs = (0..<40).map { ModuleStackTab(id: UUID(), name: "Tab", selected: $0 == 39, color: nil, theme: nil) }
                configureStack(ModuleStackMembership(id: UUID(), order: 39, selected: true, frame: home, locked: false), tabs: tabs, soloFrame: module.frame)
                surface.layoutSubtreeIfNeeded()
                checkClock(tabbed: true)
                configureStack(membership, tabs: [], soloFrame: module.frame)
                surface.layoutSubtreeIfNeeded()
                checkClock(tabbed: membership != nil)
            }
            if !module.isCardOnly {
                precondition(sidebarMode.isHidden && !divider.allowsResize)
                precondition(thumbnailLayout.itemSize.width >= icons.width)
            }
            precondition(panel.onEscape?() == true && !isFullScreen && Self.fullScreenModule == nil)
            precondition(panel.onEscape?() == false)
            surface.layoutSubtreeIfNeeded()
            precondition(!clock.isRunning && clock.isHidden && fullScreenButton.frame == button)
            precondition(panel.frame == home && panel.level == Self.desktopLevel && thumbnailLayout.itemSize == icons)
            precondition(saved() == before && changes == 0)
            onChange = nil
        }
        guard !module.isCardOnly else { return }
        module.collapsed = nil
        applyCollapse()
        updateScratchpad { $0.isOpen = true }
        updateCardSidebar { $0.cards = [.calculator]; $0.showsCards = false }
        enterFullScreen(on: screen)
        updateCardContents(open: true, visible: true)
        surface.layoutSubtreeIfNeeded()
        // The note and the cards share the sidebar, with the note on top.
        precondition(!scratchpad.isHidden && !cardsView.isHidden && scratchpad.frame.minY > cardsView.frame.maxY - ModuleCardsView.listInset)
        precondition(abs(sidebar.frame.width - Self.fullScreenSidebar(in: panel.frame.width)) < 1)
        // Clicking the note's header leaves only the header, and the cards take the space.
        let noteHeight = scratchpad.frame.height, cardsHeight = cardsView.frame.height, beforeCollapse = saved()
        scratchpad.onToggleCollapsed?()
        updateCardContents(open: true, visible: true)
        surface.layoutSubtreeIfNeeded()
        precondition(scratchpad.isCollapsed && abs(scratchpad.frame.height - ScratchpadView.headerHeight) < 1)
        precondition(abs(cardsView.frame.height - cardsHeight - (noteHeight - scratchpad.frame.height)) < 1)
        leaveFullScreen()
        surface.layoutSubtreeIfNeeded()
        precondition(!scratchpad.isCollapsed && scratchpad.onToggleCollapsed == nil)
        enterFullScreen(on: screen)
        precondition(scratchpad.isCollapsed)
        // Going to the note opens it again.
        scratchpad.focus()
        surface.layoutSubtreeIfNeeded()
        precondition(!scratchpad.isCollapsed && abs(scratchpad.frame.height - noteHeight) < 1 && saved() == beforeCollapse)
        leaveFullScreen()
        updateCardContents(open: true, visible: true)
        precondition(!scratchpad.isHidden && cardsView.isHidden && !sidebarMode.isHidden)
        checkRestingCards()
        checkFullScreenIcons(on: screen)
        suspendCards()
    }

    /// The note covers the cards without discarding them, until the module is hidden or changes size.
    private func checkRestingCards() {
        func show(cards: Bool) {
            module.cardSidebar?.showsCards = cards
            updateCardContents(open: true, visible: true)
        }
        show(cards: true)
        precondition(!cardsView.isHidden && !renderedResting && !cardsView.rootView.resting)
        show(cards: false)
        precondition(cardsView.isHidden && !renderedResting && pendingRest != nil)
        show(cards: true)
        precondition(!cardsView.isHidden && !renderedResting && pendingRest == nil)
        show(cards: false)
        updateCardContents(open: true, visible: true, restNow: true)
        precondition(cardsView.isHidden && renderedResting && pendingRest == nil && cardsView.rootView.resting)
        precondition(cardsView.rootView.cards == module.cardSidebar?.cards)
        show(cards: true)
        precondition(!cardsView.isHidden && !renderedResting && !cardsView.rootView.resting)
        show(cards: false)
        keepsCards = false
        updateCardContents(open: true, visible: true)
        precondition(renderedCards == nil && !renderedResting && cardsView.rootView.cards.isEmpty)
        // A card that must stop at once doesn't wait.
        let original = module.cardSidebar
        module.cardSidebar?.cards = [.calculator, .fishTank]
        show(cards: true)
        show(cards: false)
        precondition(renderedResting && pendingRest == nil && cardsView.rootView.resting)
        module.cardSidebar = original
        show(cards: true)
        show(cards: false)
        suspendCards()
        precondition(renderedCards == nil && pendingRest == nil && !renderedResting && cardsView.rootView.cards.isEmpty)
        updateCardContents(open: true, visible: true)
        precondition(renderedCards == nil)
    }

    /// The clock keeps to the middle of the top strip, clear of the buttons or the tabs.
    private func checkClock(tabbed: Bool) {
        let time = clock.convert(clock.bounds, to: surface)
        let strip = tabbed ? dividerTabs.convert(dividerTabs.bounds, to: surface) : header.convert(header.bounds, to: surface)
        precondition(abs(strip.maxY - (surface.bounds.maxY - surface.topInset)) < 0.6 && abs(time.midY - strip.midY) < 0.6)
        precondition(abs(surface.bounds.maxX - time.maxX - Self.clockInset) < 3)
        let neighbor: NSView = tabbed ? dividerTabs.addButton : fullScreenButton
        precondition(neighbor.convert(neighbor.bounds, to: surface).maxX < time.minX)
        if tabbed { precondition(buttonAtEdge.isActive && !buttonByClock.isActive) }
    }

    /// Icons keep one place at the module's own size and another in full screen.
    private func checkFullScreenIcons(on screen: NSScreen) {
        module.linkedFolder = nil
        module.files = (0..<3).map { FileLink(url: URL(fileURLWithPath: "/tmp/desktop-modules-icon-\($0).txt")) }
        module.rules = nil
        module.sortColumn = nil
        module.freePlacement = true
        module.usesListView = false
        module.fullScreenIconPositions = nil
        let key = module.files[0].id.uuidString
        let desktop = CGPoint(x: 20, y: 30), full = CGPoint(x: 400, y: 300)
        module.setIconPosition(desktop, for: key)
        update()
        func origin(_ item: Int = 0) -> CGPoint? {
            surface.layoutSubtreeIfNeeded()
            precondition(grid.collectionViewLayout === freeIconLayout)
            grid.layoutSubtreeIfNeeded()
            return freeIconLayout.layoutAttributesForItem(at: IndexPath(item: item, section: 0))?.frame.origin
        }
        precondition(origin() == desktop)
        enterFullScreen(on: screen)
        // Nothing is placed here yet, so the icon takes the first slot.
        precondition(origin() == CGPoint(x: 4, y: 4))
        let others = [origin(1), origin(2)]
        placeIcon(at: 0, origin: full)
        precondition(origin() == full && [origin(1), origin(2)] == others)
        // Opening the sidebar can leave an icon past the edge. It borrows a free slot and keeps its saved place.
        module.setIconPosition(CGPoint(x: 9000, y: 4), for: key, fullScreen: true)
        refreshIconPositions()
        let borrowed = origin()
        precondition(borrowed.map { $0.x < 9000 } == true && !others.contains(borrowed) && [origin(1), origin(2)] == others)
        module.setIconPosition(full, for: key, fullScreen: true)
        refreshIconPositions()
        leaveFullScreen()
        precondition(origin() == desktop && module.iconPositions?[key] == desktop)
        enterFullScreen(on: screen)
        precondition(origin() == full)
        leaveFullScreen()
    }

    /// Drags the real divider handler on an unshown panel.
    func checkScratchpadSnap() {
        precondition(!module.isCardOnly)
        var frame = panel.frame
        frame.size = CGSize(width: 720, height: 360)
        panel.setFrame(frame, display: false)
        updateScratchpad { $0.isOpen = true; $0.width = 300 }
        updateCardSidebar { $0.showsCards = false }
        updateScratchpadLayout(for: frame.size)
        let cards = cardsWidth(in: frame.width)
        precondition(activeScratchpadLayout == .beside && scratchpadWidth.constant == 300)
        surface.layoutSubtreeIfNeeded()
        precondition(abs(cardsView.frame.maxY - ModuleCardsView.listInset - scratchpad.frame.maxY) < 0.5)
        divider.onBegin?()
        // Approach in small steps, hold at the Cards width, then pull free on the far side.
        while scratchpadWidth.constant > cards { divider.onResize?(-2) }
        precondition(scratchpadWidth.constant == cards && module.scratchpad?.width == cards)
        for _ in 0..<5 { divider.onResize?(-2) }
        precondition(scratchpadWidth.constant == cards)
        for _ in 0..<10 { divider.onResize?(-2) }
        precondition(scratchpadWidth.constant < cards - ScratchpadDivider.snapDistance)
        precondition(sidebarMode.accent == viewPicker.accent)
    }

    /// Follows a disposable linked folder through the background reader.
    func checkLinkedFolderReading() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("DesktopModules-\(UUID().uuidString)", isDirectory: true)
        let child = root.appendingPathComponent("Album", isDirectory: true)
        try manager.createDirectory(at: child, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: root) }
        try Data("cover".utf8).write(to: child.appendingPathComponent("Cover.txt"))
        func names() -> [String] { displayedURLs.map(\.lastPathComponent) }
        func wait(_ what: String, until done: () -> Bool) {
            let deadline = Date().addingTimeInterval(10)
            while !done() {
                precondition(Date() < deadline, "Timed out: " + what)
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
        }

        setLinkedFolder(FileLink(url: root))
        precondition(displayedURLs.isEmpty && empty.isHidden && !dropArea.acceptsItems)
        wait("first reading") { names() == ["Album"] }
        precondition(dropArea.acceptsItems && linkedCount.stringValue == "1 item")

        try Data("notes".utf8).write(to: root.appendingPathComponent("Notes.txt"))
        wait("new file") { checkFolder(); return names() == ["Album", "Notes.txt"] }

        openItem(displayedURLs[0])
        precondition(folderTrail.isEmpty && names() == ["Album", "Notes.txt"])
        wait("open subfolder") { folderTrail == ["Album"] }
        precondition(names() == ["Cover.txt"] && !folderBar.isHidden)
        navigate(toDepth: 0)
        wait("return to parent") { folderTrail.isEmpty }
        precondition(selectedItem?.lastPathComponent == "Album")

        refreshFolder(trail: ["Album"])
        wait("reopen subfolder") { folderTrail == ["Album"] }
        try manager.removeItem(at: child)
        wait("removed subfolder") { checkFolder(); return folderTrail.isEmpty && names() == ["Notes.txt"] }

        try manager.removeItem(at: root)
        wait("missing folder") { checkFolder(); return !dropArea.acceptsItems }
        precondition(displayedURLs.isEmpty && !empty.isHidden && dropLabel.stringValue == "Linked folder unavailable")
        setLinkedFolder(nil)
        precondition(dropArea.acceptsItems && linkedCount.isHidden)
    }

    private func updateScratchpad(_ update: (inout ModuleScratchpad) -> Void) {
        var state = module.scratchpad ?? ModuleScratchpad()
        update(&state)
        module.scratchpad = state
        onChange?(module)
    }

    private var markdownConnection: MarkdownSync?
    @objc private func stopMarkdown() {
        markdownConnection?.stop()
        markdownConnection = nil
    }
    private func linkMarkdown(_ url:URL, text:String) {
        stopMarkdown()
        let sync = MarkdownSync(file:url,text:text)
        sync.current = { [weak self] in
            guard let self, activeNote.references.isEmpty, activeNote.images?.isEmpty != false else { return nil }
            return activeNote.text
        }
        sync.received = { [weak self] value in
            guard let self else { return }
            self.updateScratchpad { $0.note.text = value }
            self.scratchpad.load(self.activeNote)
            (self.floatingNote?.contentView as? ScratchpadView)?.load(self.activeNote)
        }
        sync.failed = { [weak self] in
            self?.stopMarkdown()
            self?.showError("Markdown sync stopped","Your local note is preserved. Check for conflicting edits, attachments, or an unavailable file before reconnecting.")
        }
        markdownConnection = sync
        sync.start()
    }

    private var floatingNote: NSPanel?
    private var previewNote: NSPanel?
    private var activeNote: ScratchpadNote { module.scratchpad?.note ?? ScratchpadNote() }

    private func openNotesMenu(_ menu:NSMenu) {
        let notes = NSMenu()
        let root = NSMenuItem(title:"Notes",action:nil,keyEquivalent:"")
        root.submenu = notes
        menu.addItem(root)
        notes.addItem(makeMenuItem("New Note",action:#selector(newNote)))
        notes.addItem(makeMenuItem("Float Note",action:#selector(floatNote)))
        notes.addItem(makeMenuItem("Markdown Preview",action:#selector(markdownPreview)))
        notes.addItem(makeMenuItem("Insert Image…",action:#selector(insertImage)))
        if markdownConnection == nil {
            notes.addItem(makeMenuItem("Sync Markdown File…",action:#selector(syncNote)))
        } else {
            notes.addItem(makeMenuItem("Stop Markdown Sync",action:#selector(stopMarkdown)))
        }
        notes.addItem(.separator())
        let current = makeMenuItem(activeNote.caption,action:#selector(showCurrentNote))
        current.state = .on
        notes.addItem(current)
        for (index,note) in (module.scratchpad?.otherNotes ?? []).enumerated() {
            let item = makeMenuItem(note.caption,action:#selector(switchNote(_:)))
            item.tag = index
            notes.addItem(item)
        }
        if module.scratchpad?.otherNotes?.isEmpty == false || !activeNote.text.isEmpty {
            notes.addItem(.separator())
            notes.addItem(makeMenuItem("Delete Current Note…",action:#selector(deleteNote)))
        }
    }

    @objc private func showCurrentNote() {
        floatingNote?.close()
        previewNote?.close()
        if module.scratchpad?.isOpen != true || !showingNote {
            updateCardSidebar(open: true) { $0.showsCards = false }
        }
        scratchpad.focus()
    }

    private func presentNote(_ note:ScratchpadNote, others:[ScratchpadNote]) {
        stopMarkdown()
        floatingNote?.close()
        previewNote?.close()
        module.cardSidebar?.showsCards = false
        updateScratchpad { state in
            state.otherNotes = others.isEmpty ? nil : others
            state.note = note
            state.isOpen = true
        }
        scratchpad.load(note)
        updateScratchpadLayout()
        scratchpad.focus()
    }

    @objc private func newNote() {
        if activeNote.text.isEmpty { showCurrentNote(); return }
        presentNote(ScratchpadNote(),others:[activeNote] + (module.scratchpad?.otherNotes ?? []))
    }

    @objc private func switchNote(_ sender:NSMenuItem) {
        var others = module.scratchpad?.otherNotes ?? []
        guard others.indices.contains(sender.tag) else { return }
        let next = others.remove(at:sender.tag)
        if !activeNote.text.isEmpty { others.insert(activeNote,at:0) }
        presentNote(next,others:others)
    }

    @objc private func deleteNote() {
        let alert = NSAlert()
        alert.messageText = "Delete “" + activeNote.caption + "”?"
        alert.informativeText = "Linked files and exported Markdown files will remain in place."
        alert.addButton(withTitle:"Cancel")
        alert.addButton(withTitle:"Delete").hasDestructiveAction = true
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        removeActiveNote()
    }

    private func removeActiveNote() {
        let deleted = activeNote
        var others = module.scratchpad?.otherNotes ?? []
        let next = others.isEmpty ? ScratchpadNote() : others.removeFirst()
        presentNote(next,others:others)
        guard !deleted.text.isEmpty else { return }
        let item = RemovedItem(removed: Date(), moduleNote: .init(note: deleted, owner: module.id, ownerName: module.name))
        RecentlyRemoved.shared.add(item)
        noticeBatch = nil
        noticeNote = item.id
        undoMove.isHidden = false
        undoMove.isEnabled = true
        presentNotice("Deleted “\(item.title)”")
    }

    /// Opens a deleted note again and keeps the others beside it.
    func bringBackNote(_ note: ScratchpadNote) {
        presentNote(note, others: (activeNote.text.isEmpty ? [] : [activeNote]) + (module.scratchpad?.otherNotes ?? []))
    }

    private func noteWindow(_ title:String) -> NSPanel {
        let window = NSPanel(contentRect:CGRect(x:0,y:0,width:340,height:310),styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.hidesOnDeactivate = false
        window.minSize = CGSize(width:230,height:150)
        window.title = title
        window.center()
        return window
    }

    @objc private func floatNote() {
        if let window = floatingNote, window.isVisible { window.makeKeyAndOrderFront(nil); return }
        if module.scratchpad?.isOpen == true { toggleScratchpad() }
        let window = noteWindow(module.name)
        let view = ScratchpadView(frame:window.contentView!.bounds)
        window.contentView = view
        view.applyAppearance(theme:theme,color:module.scratchpad?.color)
        view.load(activeNote)
        view.onChange = { [weak self] note in
            guard let self else { return }
            self.updateScratchpad { $0.note = note }
            self.scratchpad.load(note)
        }
        view.onColorChange = { [weak self] color in
            guard let self else { return }
            self.updateScratchpad { $0.color = color }
            self.scratchpad.applyAppearance(theme:self.theme,color:color)
        }
        floatingNote = window
        window.makeKeyAndOrderFront(nil)
        view.focus()
    }

    @objc private func markdownPreview() {
        previewNote?.close()
        let window = noteWindow("Markdown · " + module.name)
        let scroll = NSScrollView(frame:window.contentView!.bounds)
        scroll.hasVerticalScroller = true
        let text = NSTextView(frame:scroll.bounds)
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        text.textContainerInset = NSSize(width:16,height:16)
        text.isEditable = false
        text.textStorage?.setAttributedString(activeNote.markdownPreview())
        scroll.documentView = text
        window.contentView = scroll
        previewNote = window
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func insertImage() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.image]
        guard picker.runModal() == .OK, let url = picker.url else { return }
        showCurrentNote()
        if !scratchpad.insertImage(url) { showError("Couldn’t insert image","Choose an image that macOS can preview.") }
    }

    @objc private func syncNote() {
        let alert = NSAlert()
        alert.messageText = "Sync a Markdown file"
        alert.informativeText = "Save a plain-text copy, or open a Markdown file in iCloud Drive to sync edits both ways every four seconds while this note is selected. Switching notes or quitting disconnects. Conflicting edits, images or file links stop sync."
        alert.addButton(withTitle:"Save Copy…")
        alert.addButton(withTitle:"Open and Sync…")
        alert.addButton(withTitle:"Cancel")
        do {
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                let picker = NSSavePanel()
                picker.nameFieldStringValue = "Note.md"
                guard picker.runModal() == .OK, let url = picker.url else { return }
                try activeNote.text.replacingOccurrences(of:"\u{fffc}",with:"[Image]").write(to:url,atomically:true,encoding:.utf8)
            case .alertSecondButtonReturn:
                let picker = NSOpenPanel()
                picker.allowedContentTypes = [UTType(filenameExtension:"md") ?? .plainText]
                guard picker.runModal() == .OK, let url = picker.url else { return }
                guard ["md","markdown"].contains(url.pathExtension.lowercased()),
                      (try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? Int.max) <= 2_000_000 else {
                    showError("Choose a Markdown file","Use an .md file smaller than 2 MB.")
                    return
                }
                var note = ScratchpadNote()
                note.text = try String(contentsOf:url,encoding:.utf8)
                presentNote(note,others:(activeNote.text.isEmpty ? [] : [activeNote]) + (module.scratchpad?.otherNotes ?? []))
                linkMarkdown(url,text:note.text)
            default: break
            }
        } catch { showError("Couldn’t read or save Markdown",error.localizedDescription) }
    }

    func closeNotes() {
        leaveFullScreen(animated: false)
        suspendCards()
        stopMarkdown()
        floatingNote?.close()
        previewNote?.close()
    }

    @objc private func toggleScratchpad() {
        guard !module.isCardOnly else { return }
        floatingNote?.close()
        updateScratchpad { $0.isOpen.toggle() }
        updateScratchpadLayout()
        if module.scratchpad?.isOpen == true && showingNote && !scratchpad.isCollapsed {
            scratchpad.focus()
        } else {
            focusFiles()
        }
    }

    private func updateScratchpadLayout(for size: CGSize? = nil) {
        let state = module.scratchpad ?? ModuleScratchpad()
        let size = size ?? panel.frame.size
        let layout: ScratchpadLayout = module.isCardOnly ? .cardsOnly :
            (!state.isOpen ? .closed : (size.width >= 445 ? .beside : (showingCards ? .cardsBelow : .below)))
        updateSidebarStack()
        fullScreenWidth.constant = size.width < Self.fullScreenButtonWidth ? 0 : 28
        fullScreenButton.isHidden = fullScreenWidth.constant == 0
        scratchpadWidth.constant = isFullScreen ? Self.fullScreenSidebar(in: size.width) : showingCards ? cardsWidth(in: size.width)
            : ScratchpadDivider.snapped(clampedScratchpadWidth(state.width, frameWidth: size.width), to: cardsWidth(in: size.width))
        divider.allowsResize = !isFullScreen && (!showingCards || layout != .beside)
        scratchpadHeight.constant = clampedScratchpadHeight(state.height, frameHeight: size.height)
        updateCardContents(open: sidebarOpen)
        guard layout != activeScratchpadLayout, let constraints = scratchpadLayouts[layout] else { return }
        if let activeScratchpadLayout {
            NSLayoutConstraint.deactivate(scratchpadLayouts[activeScratchpadLayout] ?? [])
        }
        NSLayoutConstraint.activate(constraints)
        activeScratchpadLayout = layout
        sidebar.isHidden = !sidebarOpen
        divider.isHidden = module.isCardOnly || !state.isOpen
        dropArea.isHidden = module.isCardOnly
        divider.sideBySide = layout == .beside
        guard !module.isCardOnly else { return }
        let label = state.isOpen ? "Hide Sidebar" : "Show Sidebar"
        scratchpadButton.contentTintColor = state.isOpen ? (module.background?.selectionAccent ?? .controlAccentColor) : (theme?.textColor ?? Readability.shared.quietText)
        scratchpadButton.toolTip = label
        scratchpadButton.setAccessibilityLabel(label)
    }

    private func cardsWidth(in frameWidth: CGFloat) -> CGFloat { ModuleCardSidebar.displayWidth(in: frameWidth - 20) }

    private func clampedScratchpadWidth(_ width: CGFloat, frameWidth: CGFloat) -> CGFloat {
        min(max(width, 155), max(155, frameWidth - 198))
    }

    private func clampedScratchpadHeight(_ height: CGFloat, frameHeight: CGFloat) -> CGFloat {
        let usableHeight = frameHeight - 82
        let fileHeight = min(90, max(38, usableHeight * 0.42))
        return min(max(height, 54), max(54, usableHeight - fileHeight))
    }

    private func resizeScratchpad(by delta: CGFloat) {
        keepsCards = false
        switch activeScratchpadLayout {
        case .beside:
            guard !showingCards, !isFullScreen else { return }
            let dragged = (draggedWidth ?? scratchpadWidth.constant) + delta
            draggedWidth = dragged
            let cards = cardsWidth(in: panel.frame.width)
            let width = ScratchpadDivider.snapped(clampedScratchpadWidth(dragged, frameWidth: panel.frame.width), to: cards)
            guard width != scratchpadWidth.constant else { return }
            if width == cards { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
            updateScratchpad { $0.width = width }
        case .below, .cardsBelow:
            let height = clampedScratchpadHeight(scratchpadHeight.constant + delta, frameHeight: panel.frame.height)
            updateScratchpad { $0.height = height }
        default: return
        }
        updateScratchpadLayout()
    }

    private func configureScroll(_ scrollView: NSScrollView, showing documentView: NSView) {
        scrollView.documentView = documentView
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.automaticallyAdjustsContentInsets = false
        documentView.autoresizingMask = [.width]
    }

    private var usesListView: Bool { module.usesListView == true }
    private var positionLocked: Bool { module.stack?.locked ?? (module.positionLocked == true) }

    func configureStack(_ membership: ModuleStackMembership?, tabs: [ModuleStackTab], soloFrame: CGRect) {
        let wasStacked = module.stack != nil
        module.stack = membership
        module.frame = soloFrame
        dividerTabs.isHidden = membership == nil
        dividerTabsHeight.constant = membership == nil ? 0 : DividerTabs.height
        dividerTabs.show(tabs)
        surface.needsDisplay = true
        updateBodyTop()
        placeClock()
        updatingStackFrame = true
        panel.minSize.height = membership == nil ? 160 : 160 + DividerTabs.height
        if membership != nil || wasStacked || module.collapsed == true || isFullScreen {
            var frame = fullScreenFrame ?? membership?.frame ?? soloFrame
            if frame.height < panel.minSize.height {
                frame.origin.y = frame.maxY - panel.minSize.height
                frame.size.height = panel.minSize.height
            }
            if panel.frame != frame { panel.setFrame(frame, display: panel.isVisible) }
        }
        applyCollapse()
        updatingStackFrame = false
        updatePositionLock()
        updateScratchpadLayout()
    }

    // MARK: Full screen

    private static let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    private static let desktopBehavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
    /// Narrower panels need their header for the name. Full screen stays in the module menu.
    private static let fullScreenButtonWidth: CGFloat = 300
    private static let clockInset: CGFloat = 16

    static func fullScreenSidebar(in width: CGFloat) -> CGFloat { min(480, max(320, (width * 0.28).rounded())) }

    /// The whole display, or the part below the menu bar when that shares its row with a camera housing.
    static func fullScreenArea(screen: CGRect, visible: CGRect, cameraInset: CGFloat) -> CGRect {
        guard cameraInset > 0, cameraStrip(screen: screen, visible: visible, cameraInset: cameraInset) == 0 else { return screen }
        return CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: visible.maxY - screen.minY)
    }

    /// The height beside the camera housing that a module's background fills while the menu bar is hidden.
    static func cameraStrip(screen: CGRect, visible: CGRect, cameraInset: CGFloat) -> CGFloat {
        cameraInset > 0 && visible.maxY >= screen.maxY - cameraInset ? cameraInset : 0
    }

    /// A module that stops below the menu bar leaves the time to the menu bar's own clock.
    static func showsClock(screen: CGRect, area: CGRect) -> Bool { area.maxY >= screen.maxY }

    private static func fullScreenArea(_ screen: NSScreen) -> CGRect {
        fullScreenArea(screen: screen.frame, visible: screen.visibleFrame, cameraInset: screen.safeAreaInsets.top)
    }

    private static func cameraStrip(_ screen: NSScreen) -> CGFloat {
        cameraStrip(screen: screen.frame, visible: screen.visibleFrame, cameraInset: screen.safeAreaInsets.top)
    }

    @objc private func toggleFullScreen() {
        if isFullScreen { leaveFullScreen() } else { enterFullScreen() }
    }

    /// Covers the display with this panel. `previous` is the outgoing tab when a full-screen stack changes tabs.
    func enterFullScreen(on display: NSScreen? = nil, replacing previous: ModulePanelController? = nil) {
        guard !isFullScreen, let screen = display ?? panel.screen ?? NSScreen.main else { return }
        if let other = Self.fullScreenModule, other !== previous { other.leaveFullScreen(animated: false) }
        closeAppearanceEditor()
        panel.dismissQuickLook()
        Self.fullScreenModule = self
        panel.collectionBehavior = [.ignoresCycle, .fullScreenNone]
        // An ordinary level keeps alerts, menus, notes and Quick Look in front, and lets other apps cover the module.
        panel.level = .normal
        if NSApp.isRunning {
            NSApp.presentationOptions = screen.safeAreaInsets.top > 0 ? [.autoHideDock] : [.autoHideDock, .autoHideMenuBar]
            NSApp.activate()
        }
        let area = Self.fullScreenArea(screen)
        showFullScreen(area, below: Self.cameraStrip(screen), clock: Self.showsClock(screen: screen.frame, area: area), animated: previous == nil)
        if panel.isVisible { panel.makeKeyAndOrderFront(nil) }
        onFullScreenChange?()
    }

    func leaveFullScreen(animated: Bool = true) {
        guard isFullScreen else { return }
        showFullScreen(nil, animated: animated)
        panel.level = Self.desktopLevel
        panel.collectionBehavior = Self.desktopBehavior
        if Self.fullScreenModule === self {
            Self.fullScreenModule = nil
            if NSApp.isRunning { NSApp.presentationOptions = [] }
        }
        onFullScreenChange?()
    }

    private func showFullScreen(_ area: CGRect?, below strip: CGFloat = 0, clock showsClock: Bool = false, animated: Bool) {
        let selection = selectedItems
        // Resizing reports frames along the way. None of them is the module's own.
        updatingStackFrame = true
        fullScreenFrame = area
        let full = area != nil
        surface.fillsScreen = full
        surface.topInset = strip
        contentTop.constant = strip
        panel.hasShadow = !full
        // Other windows shouldn't show through a translucent theme.
        panel.backgroundColor = full && theme?.isMac != true ? .windowBackgroundColor : .clear
        updateFullScreenButton()
        clock.isRunning = showsClock
        updateBodyTop()
        placeClock()
        if !module.isCardOnly {
            applyIconSize()
            updateIconLayout()
            grid.reloadData()
        }
        let frame = area ?? module.stack?.frame ?? module.frame
        let moves = animated && panel.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if moves, !(area == nil && module.collapsed == true) { panel.setFrame(frame, display: true, animate: true) }
        applyCollapse()
        updatingStackFrame = false
        updateScratchpadLayout()
        if !module.isCardOnly { selectItems(selection) }
    }

    @objc private func fitFullScreen() {
        guard let current = fullScreenFrame else { return }
        guard let screen = panel.screen else { leaveFullScreen(animated: false); return }
        let area = Self.fullScreenArea(screen), strip = Self.cameraStrip(screen)
        if area != current || strip != surface.topInset {
            showFullScreen(area, below: strip, clock: Self.showsClock(screen: screen.frame, area: area), animated: false)
        }
    }

    /// The clock shares the top strip with the tabs, or with the header when there are none.
    private func placeClock() {
        let besideButtons = clock.isRunning && module.stack == nil
        (besideButtons ? buttonAtEdge : buttonByClock).isActive = false
        (besideButtons ? buttonByClock : buttonAtEdge).isActive = true
        fitTabsToClock()
    }

    private func fitTabsToClock() {
        dividerTabs.clockSpace = clock.isRunning ? ceil(clock.intrinsicContentSize.width) + Self.clockInset + 8 : 0
    }

    private func updateFullScreenButton() {
        let label = isFullScreen ? "Exit Full Screen" : "Enter Full Screen"
        fullScreenButton.image = symbolImage(isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                                             description: label)
        fullScreenButton.toolTip = isFullScreen ? label + " (Esc)" : label
        fullScreenButton.setAccessibilityLabel(label)
    }

    private func toggleNoteCollapsed() {
        noteCollapsed.toggle()
        let editing = (panel.firstResponder as? NSView)?.isDescendant(of: scratchpad) == true
        updateScratchpadLayout()
        if noteCollapsed, editing { focusFiles() }
    }

    /// Brings the module in front of other windows and gives it the keyboard, until it is left or loses the focus.
    func beginKeyboardNavigation() {
        KeyboardReturn.cancel()
        if !isFullScreen { panel.level = .floating }
        panel.orderFrontRegardless()
        refreshCardVisibility()
        panel.makeKey()
        panel.keyboardNavigating = true
        focusFirstStop()
    }

    private func focusFirstStop() {
        // The files are often focused already, and they select the first one only on gaining the focus.
        panel.makeFirstResponder(nil)
        if module.acceptsFileContent, !isCollapsed, !displayedURLs.isEmpty {
            focusFiles()
        } else {
            let first: NSView? = [viewPicker, scratchpadButton, more].first { $0.canBecomeKeyView }
            panel.makeFirstResponder(first)
        }
    }

    /// Goes back to the desktop. The window server then returns the keyboard to the app in front.
    func endKeyboardNavigation() {
        panel.keyboardNavigating = false
        panel.makeFirstResponder(nil)
        settleOnDesktop()
        guard panel.isKeyWindow, !isFullScreen else { return }
        KeyboardReturn.begin()
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }

    private func settleOnDesktop() {
        if !isFullScreen, panel.level != Self.desktopLevel { panel.level = Self.desktopLevel }
    }

    func windowDidResignKey(_ notification: Notification) {
        panel.keyboardNavigating = false
        settleOnDesktop()
    }

    private func focusFiles() {
        let files: NSView = usesListView ? table : grid
        panel.makeFirstResponder(displayedURLs.isEmpty ? nil : files)
    }

    private func updateSidebarStack() {
        guard !module.isCardOnly else { return }
        let collapsed = isFullScreen && noteCollapsed
        let stack: SidebarStack
        if !isFullScreen {
            stack = .picker
        } else if hasSidebarCards {
            stack = collapsed ? .headerAndCards : .noteAndCards
        } else {
            stack = collapsed ? .header : .note
        }
        sidebarMode.isHidden = isFullScreen
        scratchpad.isCollapsed = collapsed
        if isFullScreen != (scratchpad.onToggleCollapsed != nil) {
            scratchpad.onToggleCollapsed = isFullScreen ? { [weak self] in self?.toggleNoteCollapsed() } : nil
        }
        guard stack != activeSidebarStack else { return }
        if let activeSidebarStack { NSLayoutConstraint.deactivate(sidebarStacks[activeSidebarStack] ?? []) }
        NSLayoutConstraint.activate(sidebarStacks[stack] ?? [])
        activeSidebarStack = stack
    }

    private func applyIconSize() {
        let size = iconSize
        thumbnailLayout.itemSize = size.thumbnailSize
        freeIconLayout.itemSize = size.thumbnailSize
        freeIconLayout.invalidateLayout()
        for case let thumbnail as ModuleThumbnail in grid.visibleItems() { thumbnail.applySize(size) }
        thumbnailLayout.invalidateLayout()
        table.rowHeight = listIconSize.listRowHeight + Readability.shared.extraRowHeight
        table.reloadData()
    }

    func presentTab(replacing previous: ModulePanelController) {
        previous.closeAppearanceEditor()
        previous.panel.dismissQuickLook()
        surface.layoutSubtreeIfNeeded()
        dividerTabs.matchViewport(of: previous.dividerTabs)
        // Draw and order the incoming panel before retiring the old one, at the same z-order.
        panel.display()
        panel.order(.above, relativeTo: previous.panel.windowNumber)
        refreshCardVisibility()
        if previous.panel.keyboardNavigating { beginKeyboardNavigation() } else { panel.makeKey() }
        previous.suspendCards()
        previous.panel.orderOut(nil)
    }

    func restorePlacement(_ placement:DesktopModule) {
        updatingStackFrame = true
        module.frame = placement.frame
        module.stack = placement.stack
        module.collapsed = placement.collapsed
        applyCollapse()
        updatingStackFrame = false
    }

    private func applyCollapse() {
        let closed = isCollapsed
        var frame = fullScreenFrame ?? module.stack?.frame ?? module.frame
        let stacked = module.stack != nil
        panel.minSize.height = closed ? 46 : (stacked ? 200 : 160)
        if closed {
            let height:CGFloat = stacked ? 90 : 46
            frame.origin.y = frame.maxY - height
            frame.size.height = height
        }
        // Keep the hidden folder and scratchpad from setting the window's minimum height.
        bodyBottom.priority = closed ? .defaultLow : .init(999)
        moduleBody.isHidden = closed
        updateCardContents(open: sidebarOpen)
        updatePositionLock()
        count.isHidden = module.isCardOnly || closed || module.linkedFolder != nil
        for view in [linkedLabel, linkedCount, folderPath] as [NSView] { view.isHidden = module.isCardOnly || closed || module.linkedFolder == nil }
        if panel.frame != frame { panel.setFrame(frame,display:true) }
    }

    var onCollapseGroup: ((Bool) -> Void)?
    @objc private func collapseGroup() { onCollapseGroup?(module.collapsed != true) }

    @objc private func toggleCollapsed() {
        module.collapsed = module.collapsed != true
        updatingStackFrame = true
        applyCollapse()
        updatingStackFrame = false
        onChange?(module)
    }

    @objc private func showStackPicker(_ sender: NSButton) {
        let menu = addToStackMenu?() ?? NSMenu()
        if menu.items.isEmpty {
            menu.addItem(NSMenuItem(title: "All modules are in this stack.", action: nil, keyEquivalent: ""))
        }
        menu.popUp(positioning: nil, at: CGPoint(x: 0, y: sender.bounds.minY), in: sender)
    }

    private func updatePositionLock() {
        let locked = positionLocked || isFullScreen
        header.positionLocked = locked
        dividerTabs.positionLocked = locked
        for handle in corners {
            handle.isHidden = locked || isCollapsed
            panel.invalidateCursorRects(for: handle)
        }
    }

    @objc private func togglePositionLock() {
        if module.stack != nil { module.stack?.locked.toggle() }
        else { module.positionLocked = positionLocked ? nil : true }
        updatePositionLock()
        onChange?(module)
    }

    @objc private func saveTheme() { onSaveTheme?(module.background, module.scratchpad?.color) }

    func applySavedTheme(_ preset: SavedModuleTheme) {
        appearanceEditor?.close()
        module.scratchpad = module.scratchpad ?? ModuleScratchpad()
        module.scratchpad?.color = preset.noteColor
        updateAppearance(background: preset.background ?? ModuleBackground(), size: module.iconSize)
        scratchpad.applyAppearance(theme: theme, color: preset.noteColor)
    }

    func replaceShortcuts(_ files: [FileLink]) {
        guard module.acceptsFileContent, module.linkedFolder == nil else { return }
        module.files = files
        update()
        onChange?(module)
    }

    func receiveShortcuts(_ urls: [URL]) {
        guard module.acceptsFileContent, module.linkedFolder == nil else { return }
        addFiles(urls)
    }

    func showSearchResult(_ result: ModuleSearch.Result) {
        let previous = folderTrail
        refreshFolder(trail: result.folderTrail) { [weak self] in self?.reveal(result, returningTo: previous) }
    }

    private func reveal(_ result: ModuleSearch.Result, returningTo previous: [String]) {
        let resolvedPath = result.url.resolvingSymlinksInPath().path
        let matches: (URL) -> Bool = { $0.path == result.url.path || $0.resolvingSymlinksInPath().path == resolvedPath }
        guard let item = displayedURLs.first(where: matches) else {
            let candidates = module.linkedFolder == nil ? module.files.map(\.url) : (try? browsedFolder()?.contents()) ?? []
            let hidden = module.rules != nil && candidates.contains(where: matches)
            refreshFolder(trail: previous)
            showError(hidden ? "This item is hidden by the module’s filter" : "The item is no longer in this module",
                      hidden ? "Clear the module’s filter to show this item.\n" + result.url.path : result.url.path)
            return
        }
        if let other = Self.fullScreenModule, other !== self { other.leaveFullScreen(animated: false) }
        selectItem(item, scrollToItem: true)
        raiseAboveApps()
        panel.orderFrontRegardless()
        refreshCardVisibility()
        panel.makeKey()
        panel.makeFirstResponder(usesListView ? table : grid)
    }

    /// Modules sit on the desktop, so a found file could stay hidden behind other apps. This lasts until the module loses focus.
    private func raiseAboveApps() {
        if !isFullScreen { panel.level = .floating }
    }

    func checkSearchReveal() {
        raiseAboveApps()
        precondition(panel.level == .floating)
        windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification))
        precondition(panel.level == Self.desktopLevel)
    }

    private var theme: ModuleTheme? { module.background?.theme }
    private var ink: NSColor { theme?.textColor ?? .labelColor }

    private func updateColumnColor() {
        let fill: NSColor
        if theme?.isMac == true {
            fill = MacGlassView.columnFill
        } else if let base = module.background?.color {
            fill = base.appKitColor.blended(withFraction: base.prefersLightText ? 0.10 : 0.50, of: .white) ?? base.appKitColor
        } else {
            fill = .windowBackgroundColor
        }
        dropArea.bandColor = fill
        (table.headerView as? FileListHeader)?.bandColor = fill
    }

    /// Leaves the same space below a textured title band as beside the content.
    /// In a stack the band holds the tabs, and the toolbar already separates it from the content.
    /// A card-only module counts the space its card list already has.
    private func updateBodyTop() {
        let belowBand = module.stack == nil && theme?.panelTexture != nil
        // Full screen centers the header in its strip, level with the clock. The body stays where it was.
        let strip: CGFloat = belowBand ? ModuleSurface.bandHeight : 41
        headerTop.constant = module.stack != nil || isFullScreen ? 0 : 5
        headerHeight.constant = module.stack != nil ? 44 : (isFullScreen ? strip : 36)
        clockCenter.constant = (module.stack != nil ? DividerTabs.height : strip) / 2
        let inset = Self.bodyInset - (module.isCardOnly ? ModuleCardsView.listInset : 0)
        bodyTop.constant = belowBand
            ? ModuleSurface.bandHeight + inset - headerTop.constant - headerHeight.constant : 0
    }

    /// Everything whose size comes from the text size setting.
    private func applyTextSize() {
        let readability = Readability.shared
        clock.font = .monospacedDigitSystemFont(ofSize: readability.text(13), weight: .regular)
        count.font = .monospacedDigitSystemFont(ofSize: readability.text(11), weight: .regular)
        linkedCount.font = count.font
        linkedLabel.font = .systemFont(ofSize: readability.text(11))
        dropLabel.font = .systemFont(ofSize: readability.text(13), weight: .semibold)
        dropNote.font = .systemFont(ofSize: readability.text(11))
        moveMessage.font = .systemFont(ofSize: readability.text(11), weight: .medium)
        folderPathHeight.constant = readability.lineHeight
        if let size = table.tableColumns.last, size.width != readability.sizeWidth {
            size.minWidth = min(size.minWidth, readability.sizeWidth)
            size.maxWidth = readability.sizeWidth
            size.minWidth = readability.sizeWidth
            size.width = readability.sizeWidth
        }
        if let heading = table.headerView, heading.frame.height != readability.columnHeaderHeight {
            heading.setFrameSize(NSSize(width: heading.frame.width, height: readability.columnHeaderHeight))
            scroll.tile()
            updateFileVisibility()
        }
    }

    /// Redraws this module after the text size or Increase Contrast changes.
    func refreshReadability() {
        dividerTabs.refreshReadability()
        scratchpad.refreshReadability()
        (floatingNote?.contentView as? ScratchpadView)?.refreshReadability()
        surface.needsDisplay = true
        guard module.acceptsFileContent else { applyTheme(); return }
        let selection = selectedItems
        applyIconSize()
        update()
        selectItems(selection)
        table.sizeLastColumnToFit()
        table.headerView?.needsDisplay = true
        cardsView.needsLayout = true
    }

    private func applyTheme() {
        applyTextSize()
        updateBodyTop()
        fitTabsToClock()
        let style:NSScroller.KnobStyle = surface.effectiveAppearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua ? .light : .dark
        scroll.scrollerKnobStyle = style
        gridScroll.scrollerKnobStyle = style
        let secondary = theme?.textColor ?? Readability.shared.quietText
        title.textColor = ink
        clock.textColor = ink
        title.font = .systemFont(ofSize: Readability.shared.text(16), weight: .semibold)
        folderBar.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.09).cgColor
        folderBarLabels = []
        updateFolderBar()
        count.textColor = secondary
        linkedCount.textColor = secondary
        linkedLabel.textColor = ink
        (table.headerView as? FileListHeader)?.ink = ink
        updateColumnColor()
        dropLabel.textColor = ink
        dropNote.textColor = secondary
        if renderedTheme != theme { refreshCardVisibility() }
        dropArea.accent = theme?.accent ?? moduleColors[module.color % moduleColors.count]
        dropIcon.contentTintColor = dropArea.accent
        viewPicker.accent = module.background?.selectionAccent ?? .controlAccentColor
        sidebarMode.accent = viewPicker.accent
        sidebarMode.labelFont = .systemFont(ofSize: Readability.shared.text(11), weight: .medium)
        viewPicker.selectedSegment = usesListView ? 0 : 1
        headerIcon.contentTintColor = theme?.accent ?? ink
        more.contentTintColor = theme?.textColor
        dividerTabs.addButton.contentTintColor = ink
        fullScreenButton.contentTintColor = theme?.textColor
        if isFullScreen { panel.backgroundColor = theme?.isMac == true ? .clear : .windowBackgroundColor }
        scratchpadButton.contentTintColor = module.isCardOnly || module.scratchpad?.isOpen == true ? (module.background?.selectionAccent ?? .controlAccentColor) : (theme?.textColor ?? Readability.shared.quietText)
        scratchpad.applyAppearance(theme: theme, color: module.scratchpad?.color)
        (floatingNote?.contentView as? ScratchpadView)?.applyAppearance(theme:theme,color:module.scratchpad?.color)
    }

    @objc private func pickView() {
        if (viewPicker.selectedSegment == 0) != usesListView { toggleView() }
    }

    @objc private func toggleView() {
        let selection = selectedItems
        module.usesListView = !usesListView
        if usesListView { table.reloadData() }
        updateViewMode()
        selectItems(selection, scrollToItem: true)
        onChange?(module)
    }

    private func updateViewMode() {
        viewPicker.selectedSegment = usesListView ? 0 : 1
        updateFileVisibility()
    }

    private func updateFileVisibility() {
        scroll.isHidden = displayedURLs.isEmpty || !usesListView
        gridScroll.isHidden = displayedURLs.isEmpty || usesListView
        dropArea.headingHeight = scroll.isHidden ? 0 : listTopInset + (table.headerView?.frame.height ?? 0)
    }

    private func update() {
        panel.title = module.name
        title.stringValue = module.name
        if module.isCardOnly {
            headerIcon.image = symbolImage("rectangle.grid.2x2", description: "Card module")
            headerIcon.toolTip = "Card module"
            title.toolTip = module.name
            for view in [count, linkedLabel, folderPath, linkedCount, folderBar, dropArea] as [NSView] { view.isHidden = true }
            dropArea.acceptsItems = false
            surface.applyBackground(module.background ?? ModuleBackground())
            applyTheme()
            return
        }
        let linking = module.linkOnFirstDrop == true
        let icon = module.linkedFolder != nil ? "folder.fill" : linking ? "folder.badge.plus" : "arrowshape.turn.up.right.fill"
        headerIcon.image = symbolImage(icon)
        headerIcon.toolTip = module.linkedFolder?.url.path ?? (linking ? "Link a folder" : "Shortcuts")
        updateViewMode()
        updateIconLayout()
        surface.applyBackground(module.background ?? ModuleBackground())
        applyTheme()
        title.toolTip = module.linkedFolder?.url.path ?? module.name
        updateFolderBar()
        if module.linkedFolder != nil {
            if folderReader.isNew { awaitingFolder = true }
            // Keep the current items until the folder has been read again.
            showItems(displayedURLs)
            refreshFolder()
        } else {
            awaitingFolder = false
            dropArea.acceptsItems = true
            folderReader.reset()
            showItems(module.visibleItems(module.files.map(\.url)))
        }
    }

    private lazy var folderReader = FolderReader(module: { [unowned self] in module }, visible: { [unowned self] in visibleURLs },
                                                 show: { [unowned self] in show($0) })
    /// True until a newly linked folder has been read once.
    private var awaitingFolder = false

    private var visibleURLs: [URL] {
        guard panel.isVisible else { return [] }
        let indexes = usesListView ? Array(visibleRows) : grid.indexPathsForVisibleItems().map(\.item)
        return indexes.compactMap { displayedURLs.indices.contains($0) ? displayedURLs[$0] : nil }
    }

    private var visibleRows: Range<Int> {
        let rows = table.rows(in: table.visibleRect)
        return rows.length > 0 ? rows.location..<NSMaxRange(rows) : 0..<0
    }

    /// Larger previews need more pixels than the ones kept for the desktop.
    private var thumbnailScale: CGFloat { panel.backingScaleFactor * (isFullScreen ? 1.5 : 1) }

    /// Looks for changes in the background, on a timer.
    func checkFolder() {
        guard module.acceptsFileContent else { return }
        folderReader.check()
    }

    /// Reads the items again in the background. `then` runs once they are showing.
    func refreshFolder(trail: [String]? = nil, then: (() -> Void)? = nil) {
        guard module.acceptsFileContent else { return }
        folderReader.read(trail: trail, then: then)
    }

    private func show(_ reading: FolderReading) {
        let moved = folderTrail != reading.trail
        folderTrail = reading.trail
        awaitingFolder = false
        dropArea.acceptsItems = reading.isAvailable
        if moved { updateFolderBar() }
        if let items = reading.items { showItems(items) }
        showDetails(reading.details)
    }

    private func showDetails(_ details: [URL: FileDetails]) {
        guard !details.isEmpty else { return }
        if usesListView {
            for row in visibleRows where displayedURLs.indices.contains(row) {
                guard let file = details[displayedURLs[row]] else { continue }
                for index in 0..<table.numberOfColumns {
                    let cell = table.view(atColumn: index, row: row, makeIfNecessary: false) as? FileListCell
                    cell?.show(file, for: displayedURLs[row])
                    (cell?.imageView as? FilePreviewView)?.show(displayedURLs[row], details: file, scale: panel.backingScaleFactor)
                }
            }
        } else {
            for case let item as ModuleThumbnail in grid.visibleItems() {
                guard let path = grid.indexPath(for: item), displayedURLs.indices.contains(path.item),
                      let file = details[displayedURLs[path.item]] else { continue }
                item.show(displayedURLs[path.item], details: file, scale: thumbnailScale)
            }
        }
    }

    private func browsedFolder() -> LinkedFolder? {
        LinkedFolder.browsing(module.linkedFolder, trail: folderTrail)
    }

    private func updateFolderBar() {
        let visible = module.linkedFolder != nil && !folderTrail.isEmpty
        folderBar.isHidden = !visible
        folderBarHeight.constant = visible ? 33 : 0
        folderBarBottomGap.constant = visible ? 5 : 0
        let labels = visible ? [module.name] + folderTrail : []
        guard labels != folderBarLabels else { return }
        folderBarLabels = labels
        for view in folderBar.arrangedSubviews { view.removeFromSuperview() }
        guard visible, let current = labels.last else { return }
        folderBack.contentTintColor = ink
        folderBar.addArrangedSubview(folderBack)
        addBreadcrumb(labels[0], depth: 0)
        if labels.count > 2 {
            addChevron()
            addBreadcrumb(labels.count == 3 ? labels[1] : "…", depth: labels.count == 3 ? 1 : -1)
        }
        addChevron()
        let name = NSTextField(labelWithString: current)
        name.font = .systemFont(ofSize: Readability.shared.text(12), weight: .semibold)
        name.textColor = ink
        name.lineBreakMode = .byTruncatingTail
        name.toolTip = current
        name.setAccessibilityLabel("Current folder, " + current)
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        folderBar.addArrangedSubview(name)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        folderBar.addArrangedSubview(spacer)
    }

    private func addBreadcrumb(_ name: String, depth: Int) {
        let button = PanelButton(title: name, target: self, action: #selector(goToBreadcrumb(_:)))
        button.tag = depth
        button.isBordered = false
        button.attributedTitle = NSAttributedString(string: name, attributes: [
            .font: NSFont.systemFont(ofSize: Readability.shared.text(12)),
            .foregroundColor: ink
        ])
        (button.cell as? NSButtonCell)?.lineBreakMode = .byTruncatingTail
        button.toolTip = depth < 0 ? "Parent folders" : "Go to " + name
        button.setAccessibilityLabel(button.toolTip)
        folderBar.addArrangedSubview(button)
        button.widthAnchor.constraint(lessThanOrEqualToConstant: folderTrail.count == 1 ? 106 : 66).isActive = true
    }

    private func addChevron() {
        let chevron = NSImageView(image: symbolImage("chevron.right"))
        chevron.symbolConfiguration = breadcrumbSymbolStyle
        chevron.contentTintColor = ink
        chevron.setAccessibilityElement(false)
        folderBar.addArrangedSubview(chevron)
    }

    @objc private func goToParentFolder() {
        if !folderTrail.isEmpty { navigate(toDepth: folderTrail.count - 1) }
    }

    @objc private func goToBreadcrumb(_ sender: NSButton) {
        if sender.tag >= 0 {
            navigate(toDepth: sender.tag)
        } else {
            let menu = NSMenu()
            for (index, folder) in folderTrail.dropLast().enumerated() {
                menu.addItem(makeMenuItem(folder, action: #selector(goToAncestor(_:)), value: index + 1))
            }
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.minY), in: sender)
        }
    }

    @objc private func goToAncestor(_ sender: NSMenuItem) {
        if let depth = sender.representedObject as? Int { navigate(toDepth: depth) }
    }

    private func navigate(toDepth depth: Int) {
        guard depth >= 0 && depth < folderTrail.count else { return }
        let childName = folderTrail[depth]
        refreshFolder(trail: Array(folderTrail.prefix(depth))) { [weak self] in
            guard let self else { return }
            if let child = displayedURLs.first(where: { $0.lastPathComponent == childName }) {
                selectItem(child, scrollToItem: true)
            }
            panel.makeFirstResponder(usesListView ? table : grid)
        }
    }

    private func showItems(_ urls: [URL]) {
        guard module.acceptsFileContent else { return }
        if module.rules != nil { title.stringValue = module.name + "  •  Filtered" }
        let column = table.headerView as? FileListHeader
        column?.order = module.sortColumn
        column?.descending = module.descending == true
        let itemCount = awaitingFolder ? "…" : urls.count == 1 ? "1 item" : "\(urls.count) items"
        count.stringValue = itemCount
        linkedCount.stringValue = itemCount
        linkedCount.isHidden = module.linkedFolder == nil
        count.isHidden = module.linkedFolder != nil
        folderPath.isHidden = module.linkedFolder == nil
        linkedLabel.isHidden = module.linkedFolder == nil
        if let link = module.linkedFolder {
            let path = link.url.path
            let label = (path as NSString).abbreviatingWithTildeInPath
            folderPath.attributedTitle = NSAttributedString(string: label, attributes: [
                .font: NSFont.systemFont(ofSize: Readability.shared.text(11)),
                .foregroundColor: ink,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ])
            folderPathWidth.constant = ceil(folderPath.attributedTitle.size().width) + 2
            folderPath.toolTip = path + "\n" + itemCount
            folderPath.setAccessibilityLabel("Open linked folder, \(path)")
            folderPath.isEnabled = dropArea.acceptsItems
        }
        if isCollapsed {
            for view in [linkedLabel, linkedCount, folderPath, count] as [NSView] { view.isHidden = true }
        }
        empty.isHidden = !urls.isEmpty || awaitingFolder
        if urls.isEmpty { updateEmptyState() }
        if urls != displayedURLs {
            let selection = selectedItems
            displayedURLs = urls
            refreshIconPositions()
            table.reloadData()
            grid.reloadData()
            selectItems(selection)
        }
        updateFileVisibility()
    }

    private func updateEmptyState() {
        if module.rules != nil && dropArea.acceptsItems {
            dropLabel.stringValue = "No matching items"
            dropIcon.image = symbolImage("line.3.horizontal.decrease.circle")
            setupModeButton.isHidden = false
            setupModeButton.title = "Clear Filters"
            dropNote.isHidden = true
            return
        }
        let linking = module.linkOnFirstDrop == true
        let linked = module.linkedFolder != nil
        setupModeButton.isHidden = linked
        dropNote.isHidden = linked || linking
        if linked {
            dropIcon.image = symbolImage(dropArea.acceptsItems ? "tray.and.arrow.down" : "exclamationmark.triangle")
            dropLabel.stringValue = dropArea.acceptsItems ? "Drop files here to move them" : "Linked folder unavailable"
        } else {
            dropIcon.image = symbolImage(linking ? "folder.badge.plus" : "arrowshape.turn.up.right.fill")
            dropLabel.stringValue = linking ? "Drop a file or folder to link its location" : "Drop files or folders"
            setupModeButton.title = linking ? "Use Shortcuts" : "Use a Linked Folder"
        }
    }

    private func refreshIconPositions() {
        freeIconLayout.movesOverflow = isFullScreen
        freeIconLayout.positions = displayedURLs.enumerated().map { index, url in
            module.iconPosition(for: module.iconKey(at: index, url: url, subfolder: subfolder), fullScreen: isFullScreen)
        }
        freeIconLayout.invalidateLayout()
    }

    @objc private func openLinkedFolder() {
        if let folder = module.linkedFolder { open(folder.url, reveal: false) }
    }

    @objc private func toggleIconPlacement() {
        let selection = selectedItems
        module.toggleFreePlacement()
        // Turning it on ends sorting, so the files may need their own order back.
        update()
        selectItems(selection)
        onChange?(module)
    }

    private func updateIconLayout() {
        let layout: NSCollectionViewLayout = module.usesFreePlacementLayout ? freeIconLayout : thumbnailLayout
        freeIconLayout.itemSize = iconSize.thumbnailSize
        refreshIconPositions()
        if grid.collectionViewLayout !== layout { grid.collectionViewLayout = layout }
    }

    private func freeDrop(_ info: NSDraggingInfo, apply: Bool) -> Bool {
        guard module.usesFreePlacementLayout, let index = reorderIndex(info, in: grid) else { return false }
        if apply {
            let size = iconSize.thumbnailSize
            let offset = grid.dragOffset ?? CGPoint(x: size.width / 2, y: size.height / 2)
            let point = grid.convert(info.draggingLocation, from: nil)
            let maxX = max(4, gridScroll.contentView.bounds.width - size.width - 4)
            let placed = CGPoint(x: min(max(4, point.x - offset.x), maxX), y: max(4, point.y - offset.y))
            placeIcon(at: index, origin: placed)
            onChange?(module)
        }
        return true
    }

    private func placeIcon(at index: Int, origin: CGPoint) {
        let keys = displayedURLs.enumerated().map { module.iconKey(at: $0, url: $1, subfolder: subfolder) }
        if isFullScreen {
            // Every icon starts out unplaced here. Keep the others from sliding into the gap.
            for (item, key) in keys.enumerated() where module.iconPosition(for: key, fullScreen: true) == nil {
                guard let frame = freeIconLayout.layoutAttributesForItem(at: IndexPath(item: item, section: 0))?.frame else { continue }
                module.setIconPosition(frame.origin, for: key, fullScreen: true)
            }
        }
        module.setIconPosition(origin, for: keys[index], fullScreen: isFullScreen)
        refreshIconPositions()
    }

    private var selectedItem: URL? {
        selectedItems.first
    }

    private var selectedItems: [URL] {
        let indices = usesListView ? Array(table.selectedRowIndexes) : grid.selectionIndexPaths.map(\.item).sorted()
        return indices.compactMap { displayedURLs.indices.contains($0) ? displayedURLs[$0] : nil }
    }

    private func previewSelectedItem() -> Bool {
        guard let url = selectedItem else { return false }
        panel.toggleQuickLook(for: url)
        return true
    }

    private func selectItem(_ url: URL?, scrollToItem: Bool = false) {
        selectItems(url.map { [$0] } ?? [], scrollToItem: scrollToItem)
    }

    private func selectItems(_ urls: [URL], scrollToItem: Bool = false) {
        let selected = Set(urls)
        let indexes = displayedURLs.indices.filter { selected.contains(displayedURLs[$0]) }
        guard let first = indexes.first else {
            table.deselectAll(nil)
            grid.selectionIndexPaths = []
            return
        }
        if usesListView {
            table.selectRowIndexes(IndexSet(indexes), byExtendingSelection: false)
            if scrollToItem { table.scrollRowToVisible(first) }
        } else {
            grid.selectionIndexPaths = Set(indexes.map { IndexPath(item: $0, section: 0) })
            if scrollToItem { grid.scrollToItems(at: [IndexPath(item: first, section: 0)], scrollPosition: .nearestVerticalEdge) }
        }
    }

    func setName(_ name: String) {
        module.name = name
        update()
        onChange?(module)
    }

    var name: String { module.name }

    private func addFiles(_ urls: [URL]) {
        module.linkOnFirstDrop = nil
        module.add(urls)
        update()
        onChange?(module)
    }

    private func dropTitle(for items: [URL]) -> String {
        if let folder = browsedFolder() {
            return "Move to " + (folder.url.lastPathComponent.isEmpty ? module.name : folder.url.lastPathComponent)
        }
        if module.linkOnFirstDrop == true {
            guard let folder = try? LinkedFolder.forDrop(items, validateContents: false) else {
                return "Drop a folder or files from one folder"
            }
            return "Link to: " + (folder.url.path as NSString).abbreviatingWithTildeInPath
        }
        return items.count == 1 ? "Add shortcut" : "Add shortcuts"
    }

    private func installMoveNotice() {
        moveNotice.orientation = .horizontal
        moveNotice.alignment = .centerY
        moveNotice.spacing = 4
        moveNotice.edgeInsets = NSEdgeInsets(top: 2, left: 7, bottom: 2, right: 5)
        moveNotice.distribution = .fill
        moveNotice.wantsLayer = true
        moveNotice.cornerRadius = 7
        moveNotice.isHidden = true
        moveNotice.translatesAutoresizingMaskIntoConstraints = false
        moveMessage.lineBreakMode = .byTruncatingTail
        moveMessage.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        moveMessage.setContentHuggingPriority(.defaultLow, for: .horizontal)
        undoMove.setContentHuggingPriority(.required, for: .horizontal)
        undoMove.title = "Undo"
        undoMove.controlSize = .small
        undoMove.bezelStyle = .rounded
        undoMove.target = self
        undoMove.action = #selector(undoDroppedFiles)
        moveNotice.addArrangedSubview(moveMessage)
        moveNotice.addArrangedSubview(undoMove)
        dropArea.addSubview(moveNotice)
        removedWatch = RecentlyRemoved.shared.$items.sink { [weak self] items in
            guard let self, let id = noticeNote, !items.contains(where: { $0.id == id }) else { return }
            noticeNote = nil
            moveNotice.isHidden = true
        }
        NSLayoutConstraint.activate([
            moveNotice.leadingAnchor.constraint(equalTo: dropArea.leadingAnchor, constant: 5),
            moveNotice.trailingAnchor.constraint(equalTo: dropArea.trailingAnchor, constant: -5),
            moveNotice.bottomAnchor.constraint(equalTo: dropArea.bottomAnchor, constant: -5)
        ])
    }

    func showMoveNotice(count: Int, destination: URL, batch: UUID?) {
        guard count > 0 else { return }
        let itemCount = count == 1 ? "1 item" : "\(count) items"
        let message = "Moved \(itemCount) to \(destination.lastPathComponent.isEmpty ? destination.path : destination.lastPathComponent)"
        noticeNote = nil
        noticeBatch = batch
        undoMove.isHidden = batch == nil
        undoMove.isEnabled = FileMoveHistory.shared.canUndo
        presentNotice(message)
    }

    private func presentNotice(_ message: String) {
        moveMessage.stringValue = message
        moveMessage.toolTip = message
        moveNotice.isHidden = false
        NSAccessibility.post(element: moveNotice, notification: .announcementRequested,
                             userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        noticeTimer?.invalidate()
        noticeTimer = Timer.scheduledTimer(withTimeInterval: RecentlyRemoved.noticeTime, repeats: false) { [weak self] _ in
            self?.moveNotice.isHidden = true
        }
    }

    @objc private func moveHistoryChanged() {
        guard let batch = noticeBatch else { return }
        if FileMoveHistory.shared.undoBatch != batch { moveNotice.isHidden = true }
        undoMove.isEnabled = FileMoveHistory.shared.canUndo && FileMoveHistory.shared.undoBatch == batch
    }

    @objc private func undoDroppedFiles() {
        if let id = noticeNote { onBringBack?(id); return }
        guard let batch = noticeBatch, FileMoveHistory.shared.undoBatch == batch else { return }
        onUndoDrop?(batch)
    }

    private func folderTarget(at location: NSPoint, sources: [URL]) -> (URL, CGRect)? {
        let index: Int
        let rect: CGRect
        if usesListView {
            let point = table.convert(location, from: nil)
            index = table.row(at: point)
            guard index >= 0 else { return nil }
            let row = table.rect(ofRow: index)
            guard row.insetBy(dx: 0, dy: row.height * 0.17).contains(point) else { return nil }
            rect = dropArea.convert(row, from: table)
        } else {
            let point = grid.convert(location, from: nil)
            guard let path = grid.indexPathForItem(at: point),
                  let item = grid.collectionViewLayout?.layoutAttributesForItem(at: path)?.frame,
                  item.insetBy(dx: item.width * 0.17, dy: 0).contains(point) else { return nil }
            index = path.item
            rect = dropArea.convert(item, from: grid)
        }
        guard displayedURLs.indices.contains(index), !sources.isEmpty else { return nil }
        let url = displayedURLs[index]
        guard !sources.contains(where: { $0.standardizedFileURL.path == url.standardizedFileURL.path }),
              let child = LinkedFolder.browsingChild(named: url.lastPathComponent, in: url.deletingLastPathComponent())
        else { return nil }
        return (child, rect)
    }

    private func receiveDrop(_ urls: [URL], folderTarget: URL?) -> Bool {
        guard module.acceptsFileContent else { return false }
        if let folderTarget {
            guard let folder = try? LinkedFolder(url: folderTarget) else { return false }
            if module.linkedFolder == nil {
                let alert = NSAlert()
                alert.messageText = "Move the original items into “\(folderTarget.lastPathComponent)”?"
                alert.informativeText = folderTarget.path
                alert.addButton(withTitle: "Cancel")
                alert.addButton(withTitle: "Move Originals")
                guard alert.runModal() == .alertSecondButtonReturn else { return false }
            }
            return moveDroppedItems(urls, into: folder, destination: FileLink(url: folder.url, captureBookmark: false))
        }
        guard let link = module.linkedFolder else {
            guard module.linkOnFirstDrop == true else {
                addFiles(urls)
                return true
            }
            do {
                let folder = try LinkedFolder.forDrop(urls)
                setLinkedFolder(FileLink(url: folder.url))
                return true
            } catch {
                showError("Couldn’t link this drop", error.localizedDescription)
                return false
            }
        }
        guard let folder = browsedFolder(), (try? folder.contents()) != nil else { return false }
        let destination = folderTrail.isEmpty ? link : FileLink(url: folder.url, captureBookmark: false)
        return moveDroppedItems(urls, into: folder, destination: destination)
    }

    private func moveDroppedItems(_ urls: [URL], into folder: LinkedFolder, destination: FileLink) -> Bool {
        let shortcuts = module.shortcutPaths()
        FileMoveHistory.shared.move(urls, into: destination) { [weak self] folderError, failures, moved, batch in
            if let self, self.module.linkedFolder == nil {
                self.replaceShortcuts(self.module.files(removing: moved, recorded: shortcuts))
            } else { self?.refreshFolder() }
            self?.showMoveNotice(count: moved.count, destination: folder.url, batch: batch)
            if let folderError {
                self?.showError("The linked folder couldn’t be opened", folderError)
            } else if !failures.isEmpty {
                self?.showError("Some items couldn’t be moved", failures.joined(separator: "\n"))
            }
        }
        return true
    }

    private func showError(_ message: String, _ details: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = details
        NSApp.activate()
        alert.runModal()
    }

    func windowDidMove(_ notification: Notification) { recordFrame() }
    func windowDidResize(_ notification: Notification) {
        updateScratchpadLayout()
        recordFrame()
    }

    private func recordFrame() {
        guard !updatingStackFrame, !isFullScreen else { return }
        if module.collapsed == true {
            var frame = module.stack?.frame ?? module.frame
            frame.origin = CGPoint(x:panel.frame.minX,y:panel.frame.maxY - frame.height)
            if module.stack == nil { module.frame = frame } else { module.stack?.frame = frame }
        } else if module.stack != nil { module.stack?.frame = panel.frame }
        else { module.frame = panel.frame }
        onChange?(module)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { displayedURLs.count }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let fileRow = FileRow()
        fileRow.accent = module.background?.selectionAccent ?? .controlAccentColor
        fileRow.alternate = !row.isMultiple(of: 2)
        return fileRow
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let url = displayedURLs[row]
        let cell = FileListCell()
        cell.isSize = tableColumn?.identifier.rawValue == "size"
        let details = FileDetails(url)
        cell.configure(url, details: details, color: ink)
        if cell.isSize { return cell }
        let icon = FilePreviewView()
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.show(url, details: details, scale: panel.backingScaleFactor)
        let iconSize = listIconSize.listIconSize
        let name = NSTextField(labelWithString: details.name)
        name.lineBreakMode = .byTruncatingMiddle
        name.font = .systemFont(ofSize: Readability.shared.text(12))
        name.textColor = ink
        cell.iconSize = iconSize
        cell.addSubview(icon)
        cell.addSubview(name)
        cell.imageView = icon
        cell.textField = name
        return cell
    }

    @objc private func openSelectedFile() { openItem(at: table.clickedRow) }

    private func openItem(at index: Int) {
        guard displayedURLs.indices.contains(index) else { return }
        openItem(displayedURLs[index])
    }

    private func openSelection() -> Bool {
        guard let item = selectedItems.first, let index = displayedURLs.firstIndex(of: item) else { return false }
        openItem(at: index)
        return true
    }

    private func openItem(_ url: URL) {
        if let folder = browsedFolder(),
           let child = LinkedFolder.browsingChild(named: url.lastPathComponent, in: folder.url),
           (try? LinkedFolder.sourceLocation(for: url))?.path == child.path {
            let trail = folderTrail + [url.lastPathComponent]
            refreshFolder(trail: trail) { [weak self] in
                guard let self else { return }
                // A folder that can't be read here may still open in Finder, which can ask for access.
                if folderTrail == trail { panel.makeFirstResponder(usesListView ? table : grid) }
                else { open(url, reveal: false) }
            }
        } else {
            open(url, reveal: false)
        }
    }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        displayedURLs.count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath)
        -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: ModuleThumbnail.reuseIdentifier, for: indexPath)
        if let thumbnail = item as? ModuleThumbnail {
            thumbnail.applySize(iconSize)
            thumbnail.applyTheme(theme, accent: module.background?.selectionAccent)
            let url = displayedURLs[indexPath.item]
            thumbnail.show(url, details: FileDetails(url), scale: thumbnailScale)
        }
        return item
    }

    private func reorderPayload(at index: Int) -> NSPasteboardWriting? {
        guard displayedURLs.indices.contains(index) else { return nil }
        let item = NSPasteboardItem()
        let url = displayedURLs[index]
        item.setString(url.absoluteString, forType: moduleReorderType)
        item.setString(url.absoluteString, forType: .fileURL)
        return item
    }

    private func reorderIndex(_ info: NSDraggingInfo, in view: NSView) -> Int? {
        guard module.sortColumn == nil, module.rules == nil, info.draggingSource as? NSView === view,
              (info.draggingPasteboard.pasteboardItems?.count ?? 0) <= 1,
              let value = info.draggingPasteboard.string(forType: moduleReorderType) else { return nil }
        return displayedURLs.firstIndex(where: { $0.absoluteString == value })
    }

    private func reorder(_ info: NSDraggingInfo, in view: NSView, before target: Int) -> Bool {
        guard let index = reorderIndex(info, in: view) else { return false }
        let selection = displayedURLs[index]
        guard module.reorderItems(displayedURLs, from: index, before: target, subfolder: subfolder) != nil else { return false }
        update()
        refreshFolder { [weak self] in self?.selectItem(selection, scrollToItem: true) }
        onChange?(module)
        return true
    }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        reorderPayload(at: row)
    }

    func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo,
                   proposedRow row: Int, proposedDropOperation operation: NSTableView.DropOperation) -> NSDragOperation {
        guard reorderIndex(info, in: tableView) != nil, row >= 0 else { return [] }
        tableView.setDropRow(row, dropOperation: .above)
        return .move
    }

    func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
                   dropOperation: NSTableView.DropOperation) -> Bool {
        reorder(info, in: tableView, before: row)
    }

    func collectionView(_ collectionView: NSCollectionView, pasteboardWriterForItemAt indexPath: IndexPath)
        -> NSPasteboardWriting? {
        reorderPayload(at: indexPath.item)
    }

    func collectionView(_ collectionView: NSCollectionView, validateDrop info: NSDraggingInfo,
                        proposedIndexPath indexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
                        dropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
        guard !module.usesFreePlacementLayout, reorderIndex(info, in: collectionView) != nil else { return [] }
        dropOperation.pointee = .before
        return .move
    }

    func collectionView(_ collectionView: NSCollectionView, acceptDrop info: NSDraggingInfo,
                        indexPath: IndexPath, dropOperation: NSCollectionView.DropOperation) -> Bool {
        !module.usesFreePlacementLayout && reorder(info, in: collectionView, before: indexPath.item)
    }

    private func open(_ url: URL, reveal: Bool) {
        if FileManager.default.fileExists(atPath: url.path) {
            if reveal {
                NSWorkspace.shared.activateFileViewerSelecting([url])
                return
            }
            if NSWorkspace.shared.open(url) { return }
        }
        showError("Couldn’t \(reveal ? "find" : "open") “\(url.lastPathComponent)”", url.path)
    }

    private func fileMenu(at row: Int) -> NSMenu? {
        let menu = NSMenu()
        addCreationOptions(to: menu)
        guard displayedURLs.indices.contains(row) else { return menu }
        menu.addItem(.separator())
        let urls = selectedItems.contains(displayedURLs[row]) ? selectedItems : [displayedURLs[row]]
        if let submenu = transferMenu?(urls), !submenu.items.isEmpty {
            let move = NSMenuItem(title: "Move or Add to Module", action: nil, keyEquivalent: "")
            move.submenu = submenu
            menu.addItem(move)
        }
        if module.linkedFolder != nil {
            menu.addItem(makeMenuItem("Move to Desktop", action: #selector(returnToDesktop(_:)), value: urls))
        }
        if urls.count > 1 {
            menu.addItem(makeMenuItem("Move \(urls.count) Items to Trash…", action: #selector(trashFile(_:)), value: urls))
            if module.linkedFolder == nil {
                menu.addItem(makeMenuItem("Remove \(urls.count) Shortcuts", action: #selector(removeShortcuts(_:)), value: urls))
            }
            return menu
        }
        let item: Any
        if module.linkedFolder == nil {
            guard let file = module.files.first(where: { $0.url.path == displayedURLs[row].path }) else { return menu }
            item = file
        } else { item = displayedURLs[row] }
        menu.addItem(makeMenuItem("Open", action: #selector(openItemFromMenu(_:)), value: item))
        menu.addItem(makeMenuItem("Show in Finder", action: #selector(revealFile(_:)), value: item))
        menu.addItem(.separator())
        let isShortcut = module.linkedFolder == nil
        menu.addItem(makeMenuItem(isShortcut ? "Rename Original…" : "Rename…",
                                  action: #selector(renameFile(_:)), value: item))
        menu.addItem(makeMenuItem(isShortcut ? "Move Original to Trash…" : "Move to Trash…",
                                  action: #selector(trashFile(_:)), value: item))
        if module.linkedFolder == nil {
            menu.addItem(.separator())
            menu.addItem(makeMenuItem("Remove from Module", action: #selector(removeFile(_:)), value: item))
        }
        return menu
    }

    private func makeMenuItem(_ title: String, action: Selector, value: Any? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        return item
    }

    private func fileURL(for sender: NSMenuItem) -> URL? {
        (sender.representedObject as? FileLink)?.url ?? (sender.representedObject as? URL)
    }

    @objc private func openItemFromMenu(_ sender: NSMenuItem) {
        if let url = fileURL(for: sender) { openItem(url) }
    }

    @objc private func openFile(_ sender: NSMenuItem) {
        if let url = fileURL(for: sender) { open(url, reveal: false) }
    }

    @objc private func revealFile(_ sender: NSMenuItem) {
        if let url = fileURL(for: sender) { open(url, reveal: true) }
    }

    @objc private func renameFile(_ sender: NSMenuItem) {
        guard let url = fileURL(for: sender) else { return }
        let name = url.lastPathComponent
        let alert = NSAlert()
        alert.messageText = "Rename Item"
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 290, height: 24))
        field.stringValue = name
        alert.accessoryView = field
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        alert.window.makeFirstResponder(field)
        let editableName = url.pathExtension.isEmpty ? name : url.deletingPathExtension().lastPathComponent
        (field.currentEditor() as? NSTextView)?.selectedRange = NSRange(location: 0, length: editableName.utf16.count)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            let renamed = try FileItemOperations.rename(url, to: field.stringValue)
            guard renamed != url else { return }
            if let file = sender.representedObject as? FileLink,
               let index = module.files.firstIndex(where: { $0.id == file.id }) {
                module.files[index] = FileLink(url: renamed, id: file.id)
            } else if let previous = module.linkedIconKey(name: name, subfolder: subfolder),
                      let next = module.linkedIconKey(name: renamed.lastPathComponent, subfolder: subfolder) {
                let order = module.itemOrder(in: subfolder)?.map { $0 == name ? renamed.lastPathComponent : $0 }
                module.setItemOrder(order, in: subfolder)
                module.moveIconPositions(from: previous, to: next)
            }
            update()
            refreshFolder { [weak self] in self?.selectItem(renamed, scrollToItem: true) }
            onChange?(module)
        } catch {
            showError("Couldn’t rename “\(name)”", error.localizedDescription)
        }
    }

    @objc private func trashFile(_ sender: NSMenuItem) {
        let urls = sender.representedObject as? [URL] ?? fileURL(for: sender).map { [$0] } ?? []
        guard !urls.isEmpty, !FileMoveHistory.shared.isMoving else { return }
        let alert = NSAlert()
        alert.messageText = urls.count == 1 ? "Move “\(urls[0].lastPathComponent)” to Trash?" : "Move \(urls.count) items to Trash?"
        alert.informativeText = "You can put it back from the Trash in Finder."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Move to Trash")
        alert.buttons[1].hasDestructiveAction = true
        NSApp.activate()
        guard alert.runModal() == .alertSecondButtonReturn else { return }

        var failures: [String] = []
        for url in urls {
            let matchingIDs = Set(module.files.filter { $0.url.path == url.path }.map(\.id))
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
                module.files.removeAll { matchingIDs.contains($0.id) }
                for id in matchingIDs { module.removeIconPositions(for: id.uuidString) }
                if let key = module.linkedIconKey(name: url.lastPathComponent, subfolder: subfolder) {
                    module.removeIconPositions(for: key)
                    let order = module.itemOrder(in: subfolder)?.filter { $0 != url.lastPathComponent }
                    module.setItemOrder(order, in: subfolder)
                }
            } catch { failures.append("\(url.lastPathComponent): \(error.localizedDescription)") }
        }
        update()
        onChange?(module)
        if !failures.isEmpty { showError("Some items couldn’t be moved to Trash", failures.joined(separator: "\n")) }
    }

    @objc private func returnToDesktop(_ sender: NSMenuItem) {
        guard let urls = sender.representedObject as? [URL], !FileMoveHistory.shared.isMoving else { return }
        FileMoveHistory.shared.move(urls, into: FileLink(url: .desktopDirectory)) { [weak self] error, failures in
            self?.refreshFolder()
            let details = ([error].compactMap { $0 } + failures).joined(separator: "\n")
            if !details.isEmpty { self?.showError("Some items couldn’t be moved", details) }
        }
    }

    @objc private func removeShortcuts(_ sender: NSMenuItem) {
        guard let urls = sender.representedObject as? [URL] else { return }
        let paths = Set(urls.map(\.path))
        replaceShortcuts(module.files.filter { !paths.contains($0.url.path) })
    }

    @objc private func removeFile(_ sender: NSMenuItem) {
        guard let file = sender.representedObject as? FileLink else { return }
        module.files.removeAll { $0.id == file.id }
        update()
        onChange?(module)
    }

    private func sortItems(_ column:String) {
        let selection = selectedItems
        module.descending = module.sortColumn == column ? module.descending != true : column != "Name"
        module.sortColumn = column == "Manual" ? nil : column
        update()
        selectItems(selection)
        onChange?(module)
    }

    private func applyRules(_ rules:ModuleRules?) {
        module.rules = rules == ModuleRules() ? nil : rules
        update()
        onChange?(module)
    }

    private func addFilters(_ menu:NSMenu) {
        for (label,options,action) in [
            ("Quick Filter", ModuleRules.kinds + ["Last 7 days"], #selector(filterChoice(_:))),
            ("Sort By", ["Manual","Name","Modified","Kind","Last Opened","Size"], #selector(sortChoice(_:)))
        ] {
            let parent = NSMenuItem(title:label,action:nil,keyEquivalent:"")
            let list = NSMenu()
            for option in options {
                let item = makeMenuItem(option,action:action)
                let selected = label == "Sort By" ? module.sortColumn ?? "Manual" : module.rules?.days == 7 ? "Last 7 days" : module.rules?.kind ?? "All"
                item.state = selected == option ? .on : .off
                list.addItem(item)
            }
            parent.submenu = list
            menu.addItem(parent)
        }
        menu.addItem(makeMenuItem("Smart Rules…",action:#selector(editRules)))
        if module.rules != nil { menu.addItem(makeMenuItem("Clear Filters",action:#selector(clearRules))) }
    }

    @objc private func sortChoice(_ item:NSMenuItem) { sortItems(item.title) }
    @objc private func filterChoice(_ item:NSMenuItem) {
        applyRules(item.title == "Last 7 days" ? ModuleRules(days:7) : ModuleRules(kind:item.title))
    }
    @objc private func clearRules() { applyRules(nil) }
    @objc private func editRules() {
        if let rules = (module.rules ?? ModuleRules()).edit() { applyRules(rules) }
    }
    @objc private func chooseTabImage() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.image]
        guard picker.runModal() == .OK, let url = picker.url else { return }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,
                       kCGImageSourceThumbnailMaxPixelSize:48] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let icon = CGImageSourceCreateThumbnailAtIndex(source,0,options),
              let data = NSBitmapImageRep(cgImage:icon).representation(using:.png,properties:[:]) else {
            showError("Couldn’t use this image","Choose an image that macOS can preview.")
            return
        }
        module.tabSymbol = nil
        module.tabImage = data
        onChange?(module)
    }

    @objc private func chooseSymbol() {
        let alert = NSAlert()
        alert.messageText = "Tab Symbol"
        alert.informativeText = "Enter an SF Symbol name such as briefcase, star, photo or folder. Leave blank to remove it."
        let field = NSTextField(string:module.tabSymbol ?? "")
        field.frame.size = CGSize(width:260,height:24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle:"Save")
        alert.addButton(withTitle:"Cancel")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let value = field.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard value.isEmpty || NSImage(systemSymbolName:value,accessibilityDescription:nil) != nil else {
            showError("Unknown symbol",value)
            return
        }
        module.tabImage = nil
        module.tabSymbol = value.isEmpty ? nil : value
        onChange?(module)
    }

    @objc private func showModuleMenu(_ sender: NSButton) {
        let menu = NSMenu()
        menu.appearance = surface.effectiveAppearance
        let fullScreen = makeMenuItem(isFullScreen ? "Exit Full Screen" : "Enter Full Screen", action: #selector(toggleFullScreen))
        fullScreen.keyEquivalent = "f"
        fullScreen.keyEquivalentModifierMask = [.control, .command]
        menu.addItem(fullScreen)
        if !isFullScreen { addCollapseOptions(menu) }
        menu.addItem(makeMenuItem("Rename…", action: #selector(renameModule)))
        menu.addItem(makeMenuItem("Tab Symbol…",action:#selector(chooseSymbol)))
        menu.addItem(makeMenuItem("Choose Tab Image…",action:#selector(chooseTabImage)))
        if !module.isCardOnly { addFilters(menu) }
        menu.addItem(makeMenuItem("Appearance…", action: #selector(editAppearance)))
        if let submenu = addToStackMenu?(), !submenu.items.isEmpty {
            let attach = NSMenuItem(title: module.stack == nil ? "Stack With Module" : "Add Module to Stack",
                                    action: nil, keyEquivalent: "")
            attach.submenu = submenu
            menu.addItem(attach)
        }
        if module.stack != nil { menu.addItem(makeMenuItem("Detach Tab", action: #selector(detachTab))) }
        menu.addItem(makeMenuItem("Save as Theme…", action: #selector(saveTheme)))
        if let submenu = savedThemesMenu?(), !submenu.items.isEmpty {
            let saved = NSMenuItem(title: "Saved Themes", action: nil, keyEquivalent: "")
            saved.submenu = submenu
            menu.addItem(saved)
        }
        menu.addItem(makeMenuItem(positionLocked ? "Unlock Module Position" : "Lock Module Position",
                                  action: #selector(togglePositionLock)))
        if module.isCardOnly {
            menu.addItem(makeMenuItem("Add Cards…", action: #selector(chooseCards)))
            menu.addItem(.separator())
            menu.addItem(makeMenuItem("Remove Module…", action: #selector(deleteModule)))
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.minY), in: sender)
            return
        }
        let placement = makeMenuItem("Freely Place Icons", action: #selector(toggleIconPlacement))
        placement.state = module.placesIconsFreely ? .on : .off
        menu.addItem(placement)
        let sidebarAction = module.scratchpad?.isOpen == true ? "Hide Sidebar" : "Show Sidebar"
        menu.addItem(makeMenuItem(sidebarAction, action: #selector(toggleScratchpad)))
        menu.addItem(makeMenuItem("Show Cards", action: #selector(showCardsSidebar)))
        menu.addItem(makeMenuItem("Add Sidebar Cards…", action: #selector(chooseCards)))
        openNotesMenu(menu)
        menu.addItem(.separator())
        addCreationOptions(to: menu)
        menu.addItem(.separator())
        if let folder = module.linkedFolder {
            menu.addItem(makeMenuItem("Open Linked Folder", action: #selector(openFile(_:)), value: folder))
            menu.addItem(makeMenuItem("Change Linked Folder…", action: #selector(pickFolder)))
            menu.addItem(makeMenuItem("Unlink Folder", action: #selector(unlinkFolder)))
        } else {
            menu.addItem(makeMenuItem("Link to Folder…", action: #selector(pickFolder)))
            if module.linkOnFirstDrop == true {
                menu.addItem(makeMenuItem("Use Shortcuts", action: #selector(unlinkFolder)))
            } else {
                menu.addItem(makeMenuItem("Add Files or Folders…", action: #selector(pickFiles)))
                if module.files.isEmpty {
                    menu.addItem(makeMenuItem("Use a Linked Folder", action: #selector(enableLinkOnDrop)))
                }
            }
        }
        menu.addItem(.separator())
        menu.addItem(makeMenuItem("Remove Module…", action: #selector(deleteModule)))
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.minY), in: sender)
    }

    private func addCollapseOptions(_ menu: NSMenu) {
        menu.addItem(makeMenuItem(module.collapsed == true ? "Expand" : "Collapse",action:#selector(toggleCollapsed)))
        if module.stack != nil {
            menu.addItem(makeMenuItem(module.collapsed == true ? "Expand All Tabs" : "Collapse All Tabs",action:#selector(collapseGroup)))
        }
    }

    private func addCreationOptions(to menu: NSMenu) {
        menu.addItem(makeMenuItem("New Folder…", action: #selector(createFolder)))
        menu.addItem(makeMenuItem("New Text File…", action: #selector(createText)))
    }

    @objc private func createFolder() { createItem(directory: true) }
    @objc private func createText() { createItem(directory: false) }

    private func createItem(directory: Bool) {
        NSApp.activate()
        let parent: URL
        let shortcut = module.linkedFolder == nil
        if shortcut {
            let picker = NSOpenPanel()
            picker.canChooseFiles = false
            picker.canChooseDirectories = true
            picker.message = "Choose where to create the item. This module will keep a shortcut."
            guard picker.runModal() == .OK, let url = picker.url else { return }
            parent = url
        } else if let folder = browsedFolder() {
            parent = folder.url
        } else {
            showError("Folder unavailable", "Reconnect the linked folder and try again.")
            return
        }
        let alert = NSAlert()
        alert.messageText = directory ? "New Folder" : "New Text File"
        alert.informativeText = parent.path
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 290, height: 24))
        field.stringValue = directory ? "Untitled Folder" : "Untitled.txt"
        alert.accessoryView = field
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let item = try FileItemOperations.create(in: parent, name: field.stringValue, directory: directory)
            if shortcut { addFiles([item]) }
            refreshFolder { [weak self] in self?.selectItems([item], scrollToItem: true) }
        } catch { showError("Couldn’t create item", error.localizedDescription) }
    }

    func refreshDesign(sync:ModuleTheme?) {
        surface.needsDisplay = true
        guard let sync, theme != sync else { return }
        closeAppearanceEditor()
        var background = module.background ?? ModuleBackground()
        background.applyTheme(sync)
        updateAppearance(background:background, size:module.iconSize)
    }

    @objc private func editAppearance() {
        if appearanceEditor == nil {
            appearanceEditor = ModuleAppearanceEditor(showIconSize: !module.isCardOnly) { [weak self] background, size in
                self?.updateAppearance(background: background, size: size)
            }
        }
        appearanceEditor?.show(for: module, beside: panel)
    }

    private func updateAppearance(background: ModuleBackground, size: ModuleIconSize) {
        let savedBackground = background == ModuleBackground() ? nil : background
        let themeChanged = theme != background.theme
        let colorChanged = module.background?.color != background.color
        if module.background != savedBackground {
            module.background = savedBackground
            surface.applyBackground(background)
        }
        if module.isCardOnly {
            applyTheme()
            onChange?(module)
            return
        }
        if themeChanged {
            let selection = selectedItems
            applyTheme()
            showItems(displayedURLs)
            table.reloadData()
            if usesListView { selectItems(selection) }
            for case let thumbnail as ModuleThumbnail in grid.visibleItems() { thumbnail.applyTheme(theme, accent: module.background?.selectionAccent) }
        }
        if colorChanged && !themeChanged {
            applyTheme()
            let accent = module.background?.selectionAccent ?? .controlAccentColor
            table.enumerateAvailableRowViews { row, _ in
                (row as? FileRow)?.accent = accent
                row.needsDisplay = true
            }
            for case let thumbnail as ModuleThumbnail in grid.visibleItems() {
                thumbnail.applyTheme(theme, accent: module.background?.selectionAccent)
            }
        }
        if size != module.iconSize {
            let selection = selectedItems
            module.iconSizePercent = size == .standard ? nil : size.percentage
            applyIconSize()
            if usesListView { selectItems(selection) }
        }
        onChange?(module)
    }

    func closeAppearanceEditor() {
        appearanceEditor?.close()
        scratchpad.endColorEditing()
    }

    @objc private func pickFolder() {
        let picker = NSOpenPanel()
        picker.title = "Link Module to a Folder"
        picker.message = "Choose a folder. Files and folders you drop into this module will move there."
        picker.directoryURL = .desktopDirectory
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.canCreateDirectories = true
        picker.prompt = "Link Folder"
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let folder = try LinkedFolder(url: url)
            _ = try folder.contents()
            setLinkedFolder(FileLink(url: folder.url))
        } catch {
            showError("Couldn’t link this folder", error.localizedDescription)
        }
    }

    @objc private func unlinkFolder() { setLinkedFolder(nil) }

    @objc private func toggleSetupMode() {
        if module.rules != nil { applyRules(nil); return }
        if module.linkOnFirstDrop == true { unlinkFolder() }
        else { enableLinkOnDrop() }
    }

    @objc private func enableLinkOnDrop() {
        module.linkOnFirstDrop = true
        update()
        onChange?(module)
    }

    private func setLinkedFolder(_ folder: FileLink?) {
        module.linkOnFirstDrop = nil
        if module.linkedFolder?.url != folder?.url {
            folderTrail.removeAll()
            folderReader.reset()
            displayedURLs = []
            table.reloadData()
            grid.reloadData()
            dropArea.acceptsItems = false
            module.folderItemOrder = nil
            module.subfolderItemOrder = nil
        }
        module.linkedFolder = folder
        update()
        onChange?(module)
    }

    @objc private func renameModule() { onRename?() }
    @objc private func deleteModule() { onDelete?() }
    @objc private func detachTab() { onDetachTab?() }

    @objc private func pickFiles() {
        let picker = NSOpenPanel()
        picker.canChooseDirectories = true
        picker.canChooseFiles = true
        picker.allowsMultipleSelection = true
        picker.prompt = "Add"
        NSApp.activate()
        if picker.runModal() == .OK { addFiles(picker.urls) }
    }
}
