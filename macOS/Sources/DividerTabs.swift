import AppKit

private final class DividerTabButton: KeyStopButton {
    private let selected: Bool
    var accent = NSColor.controlAccentColor
    private static let labelInset: CGFloat = 10

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(title: String, ink: NSColor, selected: Bool, target: AnyObject, action: Selector) {
        self.selected = selected
        super.init(frame: .zero)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.mouseEnteredAndExited,.inVisibleRect],owner:self,userInfo:nil))
        self.target = target
        self.action = action
        isBordered = false
        focusRingType = .exterior
        toolTip = title
        attributedTitle = NSAttributedString(string: title.replacingOccurrences(of: "\n", with: " "), attributes: [
            .font: NSFont.systemFont(ofSize: Readability.shared.text(13), weight: selected ? .bold : .medium),
            .foregroundColor: ink
        ])
        setAccessibilityLabel(selected ? "\(title), selected tab" : "\(title), tab")
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    var onDrag: ((NSEvent, CGPoint, Bool) -> Void)?
    private var start: CGPoint?
    private var dragging = false { didSet { needsDisplay = true } }
    private var grabOffset: CGPoint = .zero

    override func mouseDown(with event: NSEvent) {
        start = event.locationInWindow
        grabOffset = convert(event.locationInWindow, from: nil)
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, dragging || abs(event.locationInWindow.x - start.x) >= 5 else { return }
        if !dragging {
            NSCursor.closedHand.set()
            dragging = true
        }
        onDrag?(event, grabOffset, false)
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        start = nil
        if dragging {
            dragging = false
            NSCursor.arrow.set()
            onDrag?(event, grabOffset, true)
        }
        else if visibleRect.contains(convert(event.locationInWindow, from: nil)) { performClick(nil) }
    }

    func fitTitleToTab() {
        let label = attributedTitle
        let width = DividerTabs.tabWidth - 2 * Self.labelInset
        guard label.size().width > width, label.length > 0 else { return }
        let ellipsis = NSAttributedString(string: "…", attributes: label.attributes(at: label.length - 1, effectiveRange: nil))
        let boundaries = label.string.indices.map { $0.utf16Offset(in: label.string) }
        var low = 0, high = boundaries.count - 1
        var fitted = ellipsis
        while low <= high {
            let mid = (low + high) / 2
            let prefix = NSMutableAttributedString(attributedString:
                label.attributedSubstring(from: NSRange(location: 0, length: boundaries[mid])))
            prefix.append(ellipsis)
            if prefix.size().width <= width {
                fitted = prefix
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        attributedTitle = fitted
    }

    private var hovered = false { didSet { needsDisplay = true } }
    override func mouseEntered(with event:NSEvent) { hovered = true }
    override func mouseExited(with event:NSEvent) { hovered = false }
    override func draw(_ dirtyRect: NSRect) {
        if hovered && !selected && !dragging {
            accent.withAlphaComponent(0.24).setFill()
            NSBezierPath(roundedRect:bounds.insetBy(dx:3,dy:4),xRadius:7,yRadius:7).fill()
        }
        if dragging {
            let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 9, yRadius: 9)
            accent.withAlphaComponent(0.22).setFill()
            border.fill()
            accent.setStroke()
            border.lineWidth = 3
            border.stroke()
        }
        let label = attributedTitle
        let size = label.size()
        let textArea = bounds.insetBy(dx: Self.labelInset, dy: 0)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: textArea).addClip()
        label.draw(at: CGPoint(x: textArea.midX - size.width / 2, y: textArea.midY - size.height / 2))
        NSGraphicsContext.restoreGraphicsState()
    }
}

private final class TabScroller: NSScroller {
    override class var isCompatibleWithOverlayScrollers: Bool { true }

    override func drawKnob() {
        let knob = rect(for: .knob)
        guard !knob.isEmpty else { return }
        // Keep the standard overlay hit area and draw a slimmer thumb within it.
        let thickness: CGFloat = 2
        let thumb = CGRect(x: knob.minX, y: knob.midY - thickness / 2,
                           width: knob.width, height: thickness)
        NSColor.labelColor.withAlphaComponent(0.46).setFill()
        NSBezierPath(roundedRect: thumb, xRadius: thickness / 2, yRadius: thickness / 2).fill()
    }

    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {}
}

final class DividerTabs: NSView {
    static let height = ModuleStacks.tabHeight
    static let tabWidth: CGFloat = 110
    private static let railInset: CGFloat = 26
    private static let addGap: CGFloat = 4
    private static let addWidth: CGFloat = 28
    /// Adds a module to the stack. It follows the last tab, or waits at the right end when the tabs scroll.
    let addButton = PanelButton()
    private let scroll = NSScrollView()
    private let document = NSView()
    private var tabs: [ModuleStackTab] = []
    private var buttons: [DividerTabButton] = []
    private var revealSelection = false
    private var previousViewportWidth: CGFloat = 0
    var onStripChanged: (() -> Void)?
    var positionLocked = false {
        didSet {
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
        }
    }
    /// Room at the right end for the full-screen clock.
    var clockSpace: CGFloat = 0 { didSet { if oldValue != clockSpace { needsLayout = true } } }
    private let gap: CGFloat = 6
    var onMove: ((UUID, Int) -> Void)?
    var onSelect: ((UUID) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.horizontalScroller = TabScroller(frame: .zero)
        scroll.documentView = document
        addSubview(scroll)
        addButton.image = NSImage(systemSymbolName: "plus", accessibilityDescription: "Add Module to Stack")
        addButton.imagePosition = .imageOnly
        addButton.isBordered = false
        addButton.toolTip = "Add Module to Stack"
        addButton.setAccessibilityLabel("Add Module to Stack")
        addSubview(addButton)
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(refreshStrip),
            name: NSView.boundsDidChangeNotification, object: scroll.contentView)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    @objc private func refreshStrip() {
        needsDisplay = true
        onStripChanged?()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        if NSApp.currentEvent?.type == .scrollWheel { return hit }
        // The scroll view and its document normally consume clicks in the empty strip.
        if hit === document || hit === scroll.contentView || hit === scroll { return self }
        return hit
    }

    override func mouseDown(with event: NSEvent) {
        guard !positionLocked else { return }
        PanelDrag.move(window, event: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        // ModuleSurface clips the strip and the background to one continuous curve.
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSColor.labelColor.withAlphaComponent(0.105).setFill()
        let rail = NSBezierPath(rect: bounds)
        if let opening = selectedOpening {
            rail.append(NSBezierPath(cgPath: opening))
            rail.windingRule = .evenOdd
        }
        rail.fill()
        if !positionLocked {
            NSColor.labelColor.withAlphaComponent(0.52).setFill()
            for center in [Self.railInset / 2, bounds.maxX - Self.railInset / 2] {
                for x in [-2, 2] {
                    for y in [-4, 0, 4] {
                        let dot = CGRect(x: center + CGFloat(x) - 1, y: bounds.midY + CGFloat(y) - 1,
                                         width: 2, height: 2)
                        NSBezierPath(ovalIn: dot).fill()
                    }
                }
            }
        }
    }

    // Both the strip tint and the premium veneer reveal the same background as the toolbar.
    var selectedOpening: CGPath? {
        selectedOutline?.intersection(tabViewport)
    }

    var tabViewport: CGPath { CGPath(rect: scroll.frame, transform: nil) }

    var selectedOutline: CGPath? {
        guard !isHidden, let index = tabs.firstIndex(where: { $0.selected }),
              buttons.indices.contains(index) else { return nil }
        let rect = convert(buttons[index].bounds, from: buttons[index])
        return CGPath(roundedRect: rect.union(rect.offsetBy(dx: 0, dy: -10)),
                             cornerWidth: 10, cornerHeight: 10, transform: nil)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        guard !positionLocked else { return }
        for x in [bounds.minX, bounds.maxX - Self.railInset] {
            addCursorRect(CGRect(x: x, y: bounds.minY, width: Self.railInset, height: bounds.height),
                          cursor: .openHand)
        }
    }

    func matchViewport(of previous: DividerTabs) {
        layoutSubtreeIfNeeded()
        let clip = scroll.contentView
        var viewport = clip.bounds
        viewport.origin.x = previous.scroll.contentView.bounds.minX
        clip.scroll(to: clip.constrainBoundsRect(viewport).origin)
        if let index = tabs.firstIndex(where: { $0.selected }) {
            document.scrollToVisible(buttons[index].frame)
        }
        scroll.reflectScrolledClipView(clip)
    }

    func show(_ entries: [ModuleStackTab]) {
        guard entries != tabs else { return }
        tabs = entries
        renderTabs()
    }

    func refreshReadability() {
        if !tabs.isEmpty { renderTabs() }
    }

    private func renderTabs() {
        buttons.forEach { $0.removeFromSuperview() }
        // The entire strip sits on the selected module's background.
        let theme = tabs.first(where: { $0.selected })?.theme
        let active: NSColor = theme?.accent ?? .controlAccentColor
        let fade: CGFloat = Readability.shared.opacity(0.80)
        let inactive: NSColor = theme?.isMac == true ? Readability.shared.quietText : NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return (dark ? NSColor.white : NSColor.black).withAlphaComponent(fade)
        }
        buttons = tabs.enumerated().map { index, entry in
            let ink = entry.selected ? active : inactive
            let button = DividerTabButton(title: entry.name, ink: ink, selected: entry.selected,
                                          target: self, action: #selector(selectModule(_:)))
            if let icon = entry.image.flatMap({ NSImage(data:$0) }) ?? entry.symbol.flatMap({ NSImage(systemSymbolName:$0,accessibilityDescription:nil) }) {
                if entry.image != nil {
                    let scale = 14 / max(1, icon.size.width, icon.size.height)
                    icon.size = CGSize(width:icon.size.width * scale,height:icon.size.height * scale)
                }
                let attachment = NSTextAttachment()
                attachment.image = icon
                let text = NSMutableAttributedString(attachment: attachment)
                text.append(NSAttributedString(string:" "))
                text.append(button.attributedTitle)
                text.addAttribute(.foregroundColor,value:ink,range:NSRange(location:0,length:text.length))
                button.attributedTitle = text
            }
            button.fitTitleToTab()
            button.tag = index
            button.wantsLayer = true
            button.accent = active
            button.onDrag = { [weak self] event, grab, ended in
                self?.trackTab(index, event: event, grab: grab, ended: ended)
            }
            document.addSubview(button)
            return button
        }
        revealSelection = true
        needsLayout = true
    }

    private func trackTab(_ source: Int, event: NSEvent, grab: CGPoint, ended: Bool) {
        guard buttons.indices.contains(source) else { return }
        if !ended { document.autoscroll(with: event) }
        let point = document.convert(event.locationInWindow, from: nil)
        let stride = Self.tabWidth + gap
        let target = document.visibleRect.insetBy(dx: -16, dy: -16).contains(point)
            ? min(buttons.count - 1, max(0, Int(point.x / stride))) : source
        for (index, button) in buttons.enumerated() {
            let slot = index == source ? target :
                (index > source && index <= target ? index - 1 :
                    (index < source && index >= target ? index + 1 : index))
            button.frame.origin.x = CGFloat(ended ? index : slot) * stride
            if source == index {
                if !ended { button.frame.origin.x = point.x - grab.x }
                button.layer?.zPosition = ended ? 0 : 2
                button.alphaValue = ended ? 1 : 0.94
            }
        }
        refreshStrip()
        if ended && target != source { onMove?(tabs[source].id, target) }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshStrip()
    }

    override func layout() {
        super.layout()
        let addSpace = Self.addGap + Self.addWidth
        scroll.frame = CGRect(x: Self.railInset, y: 0,
                              width: max(0, bounds.width - Self.railInset - max(Self.railInset, clockSpace) - addSpace), height: bounds.height)
        var x: CGFloat = 0
        let available = scroll.contentView.bounds.width
        let width = Self.tabWidth
        for button in buttons {
            button.frame = CGRect(x: x, y: 0, width: width, height: 33)
            x += width + gap
        }
        // Centered on the tab titles, which sit below the middle of the strip.
        addButton.frame = CGRect(x: scroll.frame.minX + min(max(0, x - gap), scroll.frame.width) + Self.addGap,
                                 y: 2, width: Self.addWidth, height: 29)
        document.setFrameSize(CGSize(width: max(available, x - gap), height: bounds.height))
        if previousViewportWidth != available {
            previousViewportWidth = available
            revealSelection = true
        }
        if revealSelection, let index = tabs.firstIndex(where: \.selected) {
            document.scrollToVisible(buttons[index].frame)
            revealSelection = false
        }
        refreshStrip()
    }

    @objc private func selectModule(_ sender: NSButton) {
        if tabs.indices.contains(sender.tag) { onSelect?(tabs[sender.tag].id) }
    }
}
