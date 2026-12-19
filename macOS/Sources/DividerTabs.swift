import AppKit

private final class DividerTabButton: NSButton {
    var accent = NSColor.controlAccentColor
    private static let labelInset: CGFloat = 10

    init(title: String, ink: NSColor, selected: Bool, target: AnyObject, action: Selector) {
        super.init(frame: .zero)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.mouseEnteredAndExited,.inVisibleRect],owner:self,userInfo:nil))
        self.target = target
        self.action = action
        isBordered = false
        focusRingType = .exterior
        toolTip = title
        let label = title.count > 10 ? String(title.prefix(10)) + "…" : title
        let weight: NSFont.Weight = selected ? .bold : .medium
        let font = NSFont.systemFont(ofSize: 13, weight: weight)
        let labelWidth = (label as NSString).size(withAttributes: [.font: font]).width
        let availableWidth = DividerTabs.tabWidth - 2 * Self.labelInset
        let size = labelWidth > availableWidth ? font.pointSize * availableWidth / labelWidth : font.pointSize
        attributedTitle = NSAttributedString(string: label, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: ink
        ])
        setAccessibilityLabel(selected ? "\(title), selected tab" : "\(title), tab")
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    var onDrag: ((NSEvent, Bool) -> Void)?
    private var start: CGPoint?
    private var dragging = false { didSet { needsDisplay = true } }
    var dragDistance: CGFloat = 0

    override func mouseDown(with event: NSEvent) {
        start = event.locationInWindow
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, dragging || abs(event.locationInWindow.x - start.x) >= 5 else { return }
        if !dragging {
            NSCursor.closedHand.push()
            dragging = true
        }
        dragDistance = event.locationInWindow.x - start.x
        onDrag?(event, false)
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        start = nil
        if dragging {
            dragging = false
            NSCursor.pop()
            onDrag?(event, true)
        }
        else if bounds.contains(convert(event.locationInWindow, from: nil)) { performClick(nil) }
    }

    private var hovered = false { didSet { needsDisplay = true } }
    override func mouseEntered(with event:NSEvent) { hovered = true }
    override func mouseExited(with event:NSEvent) { hovered = false }
    override func draw(_ dirtyRect: NSRect) {
        if hovered && !dragging {
            accent.withAlphaComponent(0.1).setFill()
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
        let scale = min(1, textArea.width / max(1,size.width))
        let transform = NSAffineTransform()
        transform.translateX(by:textArea.midX,yBy:textArea.midY)
        transform.scale(by:scale)
        transform.concat()
        label.draw(at: CGPoint(x:-size.width/2,y:-size.height/2))
        NSGraphicsContext.restoreGraphicsState()
    }
}

final class DividerTabs: NSView {
    static let height = ModuleStacks.tabHeight
    static let tabWidth: CGFloat = 110
    private let scroll = NSScrollView()
    private let document = NSView()
    private var tabs: [ModuleStackTab] = []
    private var buttons: [DividerTabButton] = []
    private var revealSelection = false
    private var previousViewportWidth: CGFloat = 0
    var positionLocked = false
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
        scroll.documentView = document
        addSubview(scroll)
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(refreshStrip),
            name: NSView.boundsDidChangeNotification, object: scroll.contentView)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    @objc private func refreshStrip() {
        needsDisplay = true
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
        bounds.fill()
        if let index = tabs.firstIndex(where: { $0.selected }), buttons.indices.contains(index) {
            let button = buttons[index]
            let rect = convert(button.bounds, from: button)
            NSBezierPath(rect: scroll.frame).addClip()
            let opening = NSBezierPath(roundedRect: rect.union(rect.offsetBy(dx: 0, dy: -10)),
                                       xRadius: 10, yRadius: 10)
            opening.addClip()
            if let theme = tabs[index].theme, theme.usesSlabTexture {
                theme.accent.setFill()
                bounds.fill()
            } else {
                bounds.fill(using: .clear)
            }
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

    private func renderTabs() {
        buttons.forEach { $0.removeFromSuperview() }
        // The entire strip sits on the selected module's background.
        let theme = tabs.first(where: { $0.selected })?.theme
        let active: NSColor = theme?.accent ?? .controlAccentColor
        let inactive: NSColor = theme?.isMac == true ? .secondaryLabelColor : NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return (dark ? NSColor.white : NSColor.black).withAlphaComponent(0.80)
        }
        let selectedInk: NSColor = theme?.usesSlabTexture == true ? .black : active
        buttons = tabs.enumerated().map { index, entry in
            let ink = entry.selected ? selectedInk : inactive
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
            button.tag = index
            button.wantsLayer = true
            button.accent = active
            button.onDrag = { [weak self] event, ended in
                self?.trackTab(index, event: event, ended: ended)
            }
            document.addSubview(button)
            return button
        }
        revealSelection = true
        needsLayout = true
    }

    private func trackTab(_ source: Int, event: NSEvent, ended: Bool) {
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
                if !ended { button.frame.origin.x = CGFloat(source) * stride + button.dragDistance }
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
        scroll.frame = bounds.insetBy(dx: 26, dy: 0)
        refreshStrip()
        var x: CGFloat = 0
        let available = scroll.contentView.bounds.width
        let width = Self.tabWidth
        for button in buttons {
            button.frame = CGRect(x: x, y: 0, width: width, height: 33)
            x += width + gap
        }
        document.setFrameSize(CGSize(width: max(available, x - gap), height: bounds.height))
        if previousViewportWidth != available {
            previousViewportWidth = available
            revealSelection = true
        }
        if revealSelection, let index = tabs.firstIndex(where: \.selected) {
            document.scrollToVisible(buttons[index].frame)
            revealSelection = false
        }
    }

    @objc private func selectModule(_ sender: NSButton) {
        if tabs.indices.contains(sender.tag) { onSelect?(tabs[sender.tag].id) }
    }
}
