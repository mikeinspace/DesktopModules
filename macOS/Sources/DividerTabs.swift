import AppKit

final class DividerTabs: NSView {
    static let height = ModuleStacks.tabHeight
    private static let colors: [(fill: UInt32, ink: UInt32)] = [
        (0x183c74, 0xf6faff), (0xf3c34e, 0x2e2308), (0x754e45, 0xfff4ee),
        (0xef943f, 0x2f220b), (0xbad46c, 0x202a0d)
    ]
    private let scroll = NSScrollView()
    private let document = NSView()
    private let add = NSButton()
    private var tabs: [ModuleStackTab] = []
    private var buttons: [NSButton] = []
    private var revealSelection = false
    var onSelect: ((UUID) -> Void)?
    var onAdd: ((NSButton) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = document
        add.image = NSImage(systemSymbolName: "plus", accessibilityDescription: "Add Module to Stack")
        add.isBordered = false
        add.contentTintColor = .white
        add.wantsLayer = true
        add.layer?.cornerRadius = 6
        add.layer?.backgroundColor = ModuleBackground.Color(hex: 0x2d3544).appKitColor.cgColor
        add.target = self
        add.action = #selector(addModule)
        add.toolTip = "Add Module to Stack"
        add.setAccessibilityLabel("Add Module to Stack")
        addSubview(scroll)
        addSubview(add)
    }

    required init?(coder: NSCoder) { fatalError("Programmatic view") }

    func show(_ entries: [ModuleStackTab], canAdd: Bool) {
        add.isEnabled = canAdd
        add.alphaValue = canAdd ? 1 : 0.55
        guard entries != tabs else { return }
        tabs = entries
        buttons.forEach { $0.removeFromSuperview() }
        buttons = entries.enumerated().map { index, entry in
            let color = Self.colors[index % Self.colors.count]
            let button = NSButton(title: entry.name, target: self, action: #selector(selectModule(_:)))
            button.isBordered = false
            button.tag = index
            button.toolTip = entry.name
            button.setAccessibilityLabel(entry.selected ? "\(entry.name), selected tab" : "\(entry.name), tab")
            button.attributedTitle = NSAttributedString(string: entry.name, attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: entry.selected ? .bold : .medium),
                .foregroundColor: ModuleBackground.Color(hex: color.ink).appKitColor
            ])
            (button.cell as? NSButtonCell)?.lineBreakMode = .byTruncatingTail
            button.wantsLayer = true
            button.layer?.cornerRadius = 7
            button.layer?.cornerCurve = .continuous
            button.layer?.backgroundColor = ModuleBackground.Color(hex: color.fill).appKitColor.cgColor
            button.layer?.borderWidth = entry.selected ? 1.5 : 0.5
            button.layer?.borderColor = NSColor.white.withAlphaComponent(entry.selected ? 0.78 : 0.35).cgColor
            document.addSubview(button)
            return button
        }
        revealSelection = true
        needsLayout = true
    }

    override func layout() {
        super.layout()
        add.frame = CGRect(x: bounds.maxX - 24, y: 2, width: 24, height: 26)
        scroll.frame = CGRect(x: 0, y: 0, width: max(0, bounds.width - 29), height: bounds.height)
        var x: CGFloat = 0
        let available = scroll.contentView.bounds.width
        let count = CGFloat(max(1, buttons.count))
        let average = (available - (count - 1) * 3) / count
        for (index, button) in buttons.enumerated() {
            let selected = tabs[index].selected
            let natural = min(132, max(49, ceil(button.attributedTitle.size().width) + 19))
            let width = min(natural, max(49, average))
            button.frame = CGRect(x: x, y: 0, width: width, height: selected ? 31 : 26)
            x += width + 3
        }
        document.setFrameSize(CGSize(width: max(available, x - 3), height: bounds.height))
        if revealSelection, let index = tabs.firstIndex(where: \.selected) {
            document.scrollToVisible(buttons[index].frame)
            revealSelection = false
        }
    }

    @objc private func selectModule(_ sender: NSButton) {
        if tabs.indices.contains(sender.tag) { onSelect?(tabs[sender.tag].id) }
    }

    @objc private func addModule() { onAdd?(add) }
}
