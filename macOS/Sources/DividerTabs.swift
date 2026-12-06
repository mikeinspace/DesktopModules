import AppKit

private final class DividerTabButton: NSButton {
    private static let labelInset: CGFloat = 10
    private let ink: NSColor
    private let fill: NSColor
    private let edge: NSColor
    private let selected: Bool

    init(title: String, ink: NSColor, fill: NSColor, edge: NSColor, selected: Bool, target: AnyObject, action: Selector) {
        self.ink = ink
        self.fill = fill
        self.edge = edge
        self.selected = selected
        super.init(frame: .zero)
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

    override func draw(_ dirtyRect: NSRect) {
        let horizontal = bounds.insetBy(dx: 0.5, dy: 0)
        let top = isFlipped ? bounds.minY + 0.5 : bounds.maxY - 0.5
        let bottom = isFlipped ? bounds.maxY : bounds.minY
        let radius: CGFloat = 10
        let shoulder = top + (isFlipped ? radius : -radius)
        let left = horizontal.minX
        let right = horizontal.maxX
        let shape = NSBezierPath()
        shape.move(to: CGPoint(x: left, y: bottom))
        shape.line(to: CGPoint(x: left, y: shoulder))
        shape.curve(to: CGPoint(x: left + radius, y: top), controlPoint1: CGPoint(x: left, y: top),
                    controlPoint2: CGPoint(x: left + radius * 0.45, y: top))
        shape.line(to: CGPoint(x: right - radius, y: top))
        shape.curve(to: CGPoint(x: right, y: shoulder), controlPoint1: CGPoint(x: right - radius * 0.45, y: top),
                    controlPoint2: CGPoint(x: right, y: top))
        shape.line(to: CGPoint(x: right, y: bottom))
        fill.setFill()
        shape.fill()
        edge.setStroke()
        shape.lineWidth = 1
        shape.stroke()
        let label = attributedTitle
        let size = label.size()
        let textArea = bounds.insetBy(dx: Self.labelInset, dy: 0)
        let offset: CGFloat = selected ? (isFlipped ? -1 : 1) : 0
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: textArea).addClip()
        label.draw(at: CGPoint(x: textArea.midX - size.width / 2, y: textArea.midY - size.height / 2 + offset))
        NSGraphicsContext.restoreGraphicsState()
        if selected {
            ink.setFill()
            let y = isFlipped ? bottom - 6 : bottom + 4
            NSBezierPath(roundedRect: CGRect(x: bounds.midX - 6.5, y: y, width: 13, height: 2),
                         xRadius: 1, yRadius: 1).fill()
        }
    }
}

final class DividerTabs: NSView {
    static let height = ModuleStacks.tabHeight
    static let tabWidth: CGFloat = 110
    private let scroll = NSScrollView()
    private let document = NSView()
    private var tabs: [ModuleStackTab] = []
    private var buttons: [NSButton] = []
    private var revealSelection = false
    private var previousViewportWidth: CGFloat = 0
    var onSelect: ((UUID) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = document
        addSubview(scroll)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    func show(_ entries: [ModuleStackTab]) {
        guard entries != tabs else { return }
        tabs = entries
        renderTabs()
    }

    private func renderTabs() {
        var systemFill = NSColor.windowBackgroundColor
        NSApp.effectiveAppearance.performAsCurrentDrawingAppearance {
            systemFill = NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? .white
        }
        buttons.forEach { $0.removeFromSuperview() }
        buttons = tabs.enumerated().map { index, entry in
            let fill = entry.color?.appKitColor ?? systemFill
            let dark = ModuleBackground.Color(fill)?.prefersLightText == true
            let ink = entry.theme?.textColor ?? (dark ? .white : .black)
            let edge = fill.blended(withFraction: 0.33, of: dark ? .white : .black) ?? ink
            let button = DividerTabButton(title: entry.name,
                ink: ink, fill: fill, edge: edge,
                selected: entry.selected, target: self, action: #selector(selectModule(_:)))
            button.tag = index
            document.addSubview(button)
            return button
        }
        revealSelection = true
        needsLayout = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        if tabs.contains(where: { $0.color == nil }) { renderTabs() }
    }

    override func layout() {
        super.layout()
        scroll.frame = bounds
        var x: CGFloat = 0
        let available = scroll.contentView.bounds.width
        let gap: CGFloat = 4
        let width = Self.tabWidth
        for (index, button) in buttons.enumerated() {
            let selected = tabs[index].selected
            button.frame = CGRect(x: x, y: 0, width: width, height: selected ? Self.height : 34)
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
