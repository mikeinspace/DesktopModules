import AppKit

private final class DividerTabButton: NSButton {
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
        attributedTitle = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: selected ? .bold : .medium),
            .foregroundColor: ink
        ])
        (cell as? NSButtonCell)?.lineBreakMode = .byTruncatingTail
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
        super.draw(dirtyRect)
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
    private static let colors: [(fill: UInt32, ink: UInt32, edge: UInt32)] = [
        (0x183c74, 0xf6faff, 0x5e8bc0), (0xf3c34e, 0x2e2308, 0xffe199), (0x754e45, 0xfff4ee, 0xb38b79),
        (0xef943f, 0x2f220b, 0xffbd78), (0xbad46c, 0x202a0d, 0xe2f4ac)
    ]
    private let scroll = NSScrollView()
    private let document = NSView()
    private var tabs: [ModuleStackTab] = []
    private var buttons: [NSButton] = []
    private var revealSelection = false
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
        buttons.forEach { $0.removeFromSuperview() }
        buttons = entries.enumerated().map { index, entry in
            let color = Self.colors[index % Self.colors.count]
            let button = DividerTabButton(title: entry.name,
                ink: ModuleBackground.Color(hex: color.ink).appKitColor,
                fill: ModuleBackground.Color(hex: color.fill).appKitColor,
                edge: ModuleBackground.Color(hex: color.edge).appKitColor,
                selected: entry.selected, target: self, action: #selector(selectModule(_:)))
            button.tag = index
            document.addSubview(button)
            return button
        }
        revealSelection = true
        needsLayout = true
    }

    override func layout() {
        super.layout()
        scroll.frame = bounds
        var x: CGFloat = 0
        let available = scroll.contentView.bounds.width
        let count = CGFloat(max(1, buttons.count))
        let gap: CGFloat = 4
        let width = max(54, (available - (count - 1) * gap) / count)
        for (index, button) in buttons.enumerated() {
            let selected = tabs[index].selected
            button.frame = CGRect(x: x, y: 0, width: width, height: selected ? Self.height : 34)
            x += width + gap
        }
        document.setFrameSize(CGSize(width: max(available, x - gap), height: bounds.height))
        if revealSelection, let index = tabs.firstIndex(where: \.selected) {
            document.scrollToVisible(buttons[index].frame)
            revealSelection = false
        }
    }

    @objc private func selectModule(_ sender: NSButton) {
        if tabs.indices.contains(sender.tag) { onSelect?(tabs[sender.tag].id) }
    }
}
