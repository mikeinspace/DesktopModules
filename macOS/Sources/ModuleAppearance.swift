import AppKit
import ImageIO
import UniformTypeIdentifiers

struct ModuleBackground: Codable, Equatable {
    enum Style: String, CaseIterable, Codable {
        case solid = "Solid"
        case verticalGradient = "Vertical Gradient"
        case diagonalGradient = "Diagonal Gradient"
        case pinstripes = "Pinstripes"
        case dots = "Dots"
        case image = "Image"

        var isGradient: Bool { self == .verticalGradient || self == .diagonalGradient }
    }

    struct Color: Codable, Equatable {
        private let red: CGFloat
        private let green: CGFloat
        private let blue: CGFloat

        init?(_ color: NSColor) {
            guard let rgb = color.usingColorSpace(.sRGB) else { return nil }
            red = min(max(rgb.redComponent, 0), 1)
            green = min(max(rgb.greenComponent, 0), 1)
            blue = min(max(rgb.blueComponent, 0), 1)
        }

        init(hex: UInt32) {
            red = CGFloat((hex >> 16) & 0xff) / 255
            green = CGFloat((hex >> 8) & 0xff) / 255
            blue = CGFloat(hex & 0xff) / 255
        }

        var appKitColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }

        var prefersLightText: Bool {
            func linear(_ component: CGFloat) -> CGFloat {
                component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
            }
            let luminance = 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
            return luminance < 0.179
        }
    }

    var color: Color?
    var transparency = 0
    var style: Style?
    var gradientStrength: Int?
    var imageData: Data?
    var theme: ModuleTheme?
    var resolvedStyle: Style { style ?? .solid }
    var strength: Int { min(max(gradientStrength ?? 24, 0), 100) }
    var percentage: Int { min(max(transparency, 0), 100) }
    var opacity: CGFloat { CGFloat(100 - percentage) / 100 }

    mutating func applyTheme(_ selected: ModuleTheme) {
        theme = selected
        color = selected.color
        style = selected.style
        if selected.style.isGradient { gradientStrength = 100 }
    }

    func gradientColors(startingAt fill: NSColor, defaultEnd: NSColor) -> [NSColor] {
        let stops = theme?.gradientStops ?? []
        let accentColors = stops.isEmpty ? [defaultEnd] : stops.map(\.appKitColor)
        return [fill] + accentColors.map { fill.blended(withFraction: CGFloat(strength) / 100, of: $0) ?? fill }
    }
}

enum ModuleTheme: String, CaseIterable, Codable {
    case vaporwave = "Vaporwave"
    case deepOcean = "Deep Ocean"
    case matcha = "Matcha"
    case terracotta = "Terracotta"
    case graphite = "Graphite"
    case macOS = "macOS"

    var textColor: NSColor? { self == .vaporwave ? ModuleBackground.Color(hex: 0xc0ff60).appKitColor : nil }

    var scratchpadColors: (paper: UInt32, header: UInt32, text: UInt32) {
        switch self {
        case .vaporwave: (0x261641, 0x382057, 0xc0ff60)
        case .deepOcean: (0xd9f1f4, 0xbee4eb, 0x163941)
        case .matcha: (0xf2f5d8, 0xe6edbd, 0x2b3a22)
        case .terracotta: (0xffeadc, 0xf7cbb4, 0x482720)
        case .macOS: (0xfff9e4, 0xfff9e4, 0x24201b)
        case .graphite: (0x373b47, 0x454b59, 0xf3f5fb)
        }
    }

    var style: ModuleBackground.Style {
        switch self {
        case .vaporwave, .deepOcean, .terracotta: .diagonalGradient
        case .matcha: .pinstripes
        case .graphite: .dots
        case .macOS: .solid
        }
    }

    var color: ModuleBackground.Color {
        switch self {
        case .vaporwave: .init(hex: 0x263882)
        case .deepOcean: .init(hex: 0x132a49)
        case .matcha: .init(hex: 0xdce8be)
        case .terracotta: .init(hex: 0xf5dfc7)
        case .macOS: .init(hex: 0xe6edf6)
        case .graphite: .init(hex: 0x292c35)
        }
    }

    var gradientStops: [ModuleBackground.Color] {
        switch self {
        case .vaporwave: [.init(hex: 0x4e277f), .init(hex: 0x903568)]
        case .deepOcean: [.init(hex: 0x126270)]
        case .terracotta: [.init(hex: 0xe79d82)]
        case .matcha, .graphite, .macOS: []
        }
    }

    var patternColor: NSColor? {
        switch self {
        case .matcha: ModuleBackground.Color(hex: 0x98ad7b).appKitColor.withAlphaComponent(0.28)
        case .graphite: ModuleBackground.Color(hex: 0xafb9c4).appKitColor.withAlphaComponent(0.25)
        default: nil
        }
    }

    var swatch: NSImage {
        NSImage(size: CGSize(width: 25, height: 15), flipped: false) { bounds in
            NSBezierPath(roundedRect: bounds, xRadius: 3, yRadius: 3).addClip()
            let base = color.appKitColor
            if self == .macOS {
                base.setFill()
                bounds.fill()
                NSColor.darkGray.setFill()
                bounds.divided(atDistance: bounds.width / 2, from: .maxXEdge).slice.fill()
            } else if let gradient = NSGradient(colors: [base] + gradientStops.map(\.appKitColor)), style.isGradient {
                gradient.draw(in: bounds, angle: -35)
            } else {
                base.setFill()
                bounds.fill()
                patternColor?.setFill()
                for x in stride(from: CGFloat(4), to: bounds.width, by: 5) {
                    if style == .pinstripes {
                        CGRect(x: x, y: 0, width: 1, height: bounds.height).fill()
                    } else {
                        for y in stride(from: CGFloat(3), to: bounds.height, by: 5) {
                            NSBezierPath(ovalIn: CGRect(x: x, y: y, width: 1.3, height: 1.3)).fill()
                        }
                    }
                }
            }
            return true
        }
    }
}

struct ModuleIconSize: Equatable {
    static let range = 60...160
    static let standard = ModuleIconSize()

    let percentage: Int

    init(_ percentage: Int = 100) {
        self.percentage = min(max(percentage, Self.range.lowerBound), Self.range.upperBound)
    }

    private var scale: CGFloat { CGFloat(percentage) / 100 }
    var previewHeight: CGFloat { (70 * scale).rounded() }
    var thumbnailSize: CGSize { CGSize(width: max(62, previewHeight + 9), height: previewHeight + 31) }
    var listIconSize: CGFloat { (19 * scale).rounded() }
    var listRowHeight: CGFloat { max(23, listIconSize + 10) }
}

private final class ColorWellOutline: NSView {
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let outline = bounds.insetBy(dx: 0.75, dy: 0.75)
        NSColor.labelColor.withAlphaComponent(0.55).setStroke()
        let border = NSBezierPath(roundedRect: outline, xRadius: outline.height / 2, yRadius: outline.height / 2)
        border.lineWidth = 1.25
        border.stroke()
    }
}

final class ModuleAppearanceEditor: NSObject, NSWindowDelegate {
    private let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 350, height: 287),
                                styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
    private let colorWell = NSColorWell(style: .minimal)
    private let colorOutline = ColorWellOutline()
    private let themePicker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let stylePicker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let gradientSlider = NSSlider(value: 24, minValue: 0, maxValue: 100, target: nil, action: nil)
    private let gradientValue = NSTextField(labelWithString: "")
    private let imageButton = NSButton(title: "Choose Image…", target: nil, action: nil)
    private let removeImageButton = NSButton(title: "Remove", target: nil, action: nil)
    private let transparencySlider = NSSlider(value: 0, minValue: 0, maxValue: 100, target: nil, action: nil)
    private let iconSizeSlider = NSSlider(value: Double(ModuleIconSize.standard.percentage),
                                         minValue: Double(ModuleIconSize.range.lowerBound),
                                         maxValue: Double(ModuleIconSize.range.upperBound),
                                         target: nil, action: nil)
    private let transparencyValue = NSTextField(labelWithString: "")
    private let iconSizeValue = NSTextField(labelWithString: "")
    private let onChange: (ModuleBackground, ModuleIconSize) -> Void
    private var settings = ModuleBackground()
    private var iconSize = ModuleIconSize.standard

    init(onChange: @escaping (ModuleBackground, ModuleIconSize) -> Void) {
        self.onChange = onChange
        super.init()
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.moveToActiveSpace, .ignoresCycle]

        let content = NSView()
        panel.contentView = content
        let themeLabel = NSTextField(labelWithString: "Theme")
        let colorLabel = NSTextField(labelWithString: "Background color")
        let styleLabel = NSTextField(labelWithString: "Background style")
        let gradientLabel = NSTextField(labelWithString: "Gradient strength")
        let imageLabel = NSTextField(labelWithString: "Background image")
        imageButton.target = self
        imageButton.action = #selector(chooseImage)
        removeImageButton.target = self
        removeImageButton.action = #selector(removeImage)
        removeImageButton.setAccessibilityLabel("Remove background image")
        let transparencyLabel = NSTextField(labelWithString: "Transparency")
        let iconSizeLabel = NSTextField(labelWithString: "Icon size")
        colorWell.supportsAlpha = false
        colorWell.target = self
        colorWell.action = #selector(changeColor)
        colorWell.setAccessibilityLabel(colorLabel.stringValue)
        colorWell.translatesAutoresizingMaskIntoConstraints = false
        colorOutline.addSubview(colorWell)
        themePicker.addItem(withTitle: "Custom")
        for theme in ModuleTheme.allCases {
            themePicker.addItem(withTitle: theme.rawValue)
            themePicker.lastItem?.image = theme.swatch
        }
        themePicker.target = self
        themePicker.action = #selector(changeTheme)
        themePicker.setAccessibilityLabel(themeLabel.stringValue)
        stylePicker.addItems(withTitles: ModuleBackground.Style.allCases.map(\.rawValue))
        stylePicker.target = self
        stylePicker.action = #selector(changeStyle)
        stylePicker.setAccessibilityLabel(styleLabel.stringValue)
        for (slider, label, action) in [
            (gradientSlider, gradientLabel, #selector(changeGradient)),
            (transparencySlider, transparencyLabel, #selector(changeTransparency)),
            (iconSizeSlider, iconSizeLabel, #selector(changeIconSize))
        ] {
            slider.isContinuous = true
            slider.target = self
            slider.action = action
            slider.setAccessibilityLabel(label.stringValue)
        }
        for value in [gradientValue, transparencyValue, iconSizeValue] {
            value.alignment = .right
            value.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            value.textColor = .secondaryLabelColor
        }

        let reset = NSButton(title: "Reset", target: self, action: #selector(resetSettings))
        let done = NSButton(title: "Done", target: self, action: #selector(close))
        done.keyEquivalent = "\r"
        panel.defaultButtonCell = done.cell as? NSButtonCell
        for view in [themeLabel, themePicker, colorLabel, styleLabel, stylePicker, transparencyLabel, iconSizeLabel, colorOutline, transparencySlider,
                     iconSizeSlider, transparencyValue, iconSizeValue, gradientLabel, gradientSlider, gradientValue,
                     imageLabel, imageButton, removeImageButton, reset, done] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            themeLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            themeLabel.centerYAnchor.constraint(equalTo: themePicker.centerYAnchor),
            themePicker.topAnchor.constraint(equalTo: content.topAnchor, constant: 15),
            themePicker.leadingAnchor.constraint(equalTo: stylePicker.leadingAnchor),
            themePicker.trailingAnchor.constraint(equalTo: stylePicker.trailingAnchor),
            colorLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            colorLabel.centerYAnchor.constraint(equalTo: colorOutline.centerYAnchor),
            colorOutline.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            colorOutline.topAnchor.constraint(equalTo: themePicker.bottomAnchor, constant: 9),
            colorOutline.widthAnchor.constraint(equalToConstant: 52),
            colorOutline.heightAnchor.constraint(equalToConstant: 24),
            styleLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            styleLabel.centerYAnchor.constraint(equalTo: stylePicker.centerYAnchor),
            stylePicker.topAnchor.constraint(equalTo: colorOutline.bottomAnchor, constant: 8),
            stylePicker.leadingAnchor.constraint(equalTo: transparencySlider.leadingAnchor),
            stylePicker.trailingAnchor.constraint(equalTo: colorOutline.trailingAnchor),
            colorWell.leadingAnchor.constraint(equalTo: colorOutline.leadingAnchor, constant: 1.5),
            colorWell.trailingAnchor.constraint(equalTo: colorOutline.trailingAnchor, constant: -1.5),
            colorWell.topAnchor.constraint(equalTo: colorOutline.topAnchor, constant: 1.5),
            colorWell.bottomAnchor.constraint(equalTo: colorOutline.bottomAnchor, constant: -1.5),
            gradientLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            gradientLabel.centerYAnchor.constraint(equalTo: gradientSlider.centerYAnchor),
            gradientSlider.topAnchor.constraint(equalTo: stylePicker.bottomAnchor, constant: 11),
            gradientSlider.leadingAnchor.constraint(equalTo: transparencySlider.leadingAnchor),
            gradientSlider.trailingAnchor.constraint(equalTo: transparencySlider.trailingAnchor),
            gradientValue.centerYAnchor.constraint(equalTo: gradientSlider.centerYAnchor),
            gradientValue.trailingAnchor.constraint(equalTo: transparencyValue.trailingAnchor),
            gradientValue.widthAnchor.constraint(equalTo: transparencyValue.widthAnchor),
            imageLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            imageLabel.centerYAnchor.constraint(equalTo: imageButton.centerYAnchor),
            imageButton.topAnchor.constraint(equalTo: gradientSlider.bottomAnchor, constant: 10),
            imageButton.leadingAnchor.constraint(equalTo: stylePicker.leadingAnchor),
            removeImageButton.trailingAnchor.constraint(equalTo: stylePicker.trailingAnchor),
            removeImageButton.centerYAnchor.constraint(equalTo: imageButton.centerYAnchor),
            removeImageButton.leadingAnchor.constraint(greaterThanOrEqualTo: imageButton.trailingAnchor, constant: 4),
            transparencyLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            transparencyLabel.centerYAnchor.constraint(equalTo: transparencySlider.centerYAnchor),
            transparencySlider.topAnchor.constraint(equalTo: imageButton.bottomAnchor, constant: 10),
            transparencySlider.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 135),
            transparencySlider.trailingAnchor.constraint(equalTo: transparencyValue.leadingAnchor, constant: -9),
            transparencyValue.centerYAnchor.constraint(equalTo: transparencySlider.centerYAnchor),
            transparencyValue.trailingAnchor.constraint(equalTo: colorOutline.trailingAnchor),
            transparencyValue.widthAnchor.constraint(equalToConstant: 40),
            iconSizeLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            iconSizeLabel.centerYAnchor.constraint(equalTo: iconSizeSlider.centerYAnchor),
            iconSizeSlider.topAnchor.constraint(equalTo: transparencySlider.bottomAnchor, constant: 12),
            iconSizeSlider.leadingAnchor.constraint(equalTo: transparencySlider.leadingAnchor),
            iconSizeSlider.trailingAnchor.constraint(equalTo: transparencySlider.trailingAnchor),
            iconSizeValue.centerYAnchor.constraint(equalTo: iconSizeSlider.centerYAnchor),
            iconSizeValue.trailingAnchor.constraint(equalTo: transparencyValue.trailingAnchor),
            iconSizeValue.widthAnchor.constraint(equalTo: transparencyValue.widthAnchor),
            reset.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            reset.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -13),
            done.trailingAnchor.constraint(equalTo: colorOutline.trailingAnchor),
            done.centerYAnchor.constraint(equalTo: reset.centerYAnchor)
        ])
    }

    func show(for module: DesktopModule, beside window: NSWindow) {
        settings = module.background ?? ModuleBackground()
        iconSize = module.iconSize
        syncControls()
        panel.title = "\(module.name) Appearance"
        if !panel.isVisible, let bounds = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
            let width = panel.frame.width
            let height = panel.frame.height
            let right = window.frame.maxX + 12
            let left = window.frame.minX - width - 12
            let x = right + width <= bounds.maxX ? right : max(bounds.minX, left)
            let y = min(max(window.frame.maxY - height, bounds.minY), bounds.maxY - height)
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    @objc func close() { panel.close() }

    func windowWillClose(_ notification: Notification) { colorWell.deactivate() }

    private func syncControls() {
        colorWell.color = settings.color?.appKitColor ?? .windowBackgroundColor
        themePicker.selectItem(withTitle: settings.theme?.rawValue ?? "Custom")
        stylePicker.selectItem(withTitle: settings.resolvedStyle.rawValue)
        gradientSlider.integerValue = settings.strength
        gradientSlider.isEnabled = settings.resolvedStyle.isGradient
        removeImageButton.isEnabled = settings.imageData != nil
        transparencySlider.integerValue = settings.percentage
        iconSizeSlider.integerValue = iconSize.percentage
        updatePercentages()
    }

    private func updatePercentages() {
        gradientValue.stringValue = "\(settings.strength)%"
        transparencyValue.stringValue = "\(settings.percentage)%"
        iconSizeValue.stringValue = "\(iconSize.percentage)%"
    }

    @objc private func changeColor() {
        guard let selected = ModuleBackground.Color(colorWell.color), settings.color != selected else { return }
        settings.color = selected
        settings.theme = nil
        themePicker.selectItem(withTitle: "Custom")
        onChange(settings, iconSize)
    }

    @objc private func changeTheme() {
        let selected = themePicker.titleOfSelectedItem.flatMap(ModuleTheme.init(rawValue:))
        guard selected != settings.theme else { return }
        if let selected { settings.applyTheme(selected) }
        else { settings.theme = nil }
        syncControls()
        onChange(settings, iconSize)
    }

    @objc private func changeTransparency() {
        let newValue = Int(transparencySlider.doubleValue.rounded())
        guard newValue != settings.transparency else { return }
        settings.transparency = newValue
        updatePercentages()
        onChange(settings, iconSize)
    }

    @objc private func changeStyle() {
        guard let title = stylePicker.selectedItem?.title,
              let style = ModuleBackground.Style(rawValue: title), style != settings.resolvedStyle else { return }
        if style == .image && settings.imageData == nil {
            syncControls()
            chooseImage()
            return
        }
        settings.style = style == .solid ? nil : style
        settings.theme = nil
        syncControls()
        onChange(settings, iconSize)
    }

    @objc private func changeGradient() {
        let value = Int(gradientSlider.doubleValue.rounded())
        guard value != settings.strength else { return }
        settings.gradientStrength = value
        updatePercentages()
        onChange(settings, iconSize)
    }

    @objc private func chooseImage() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.image]
        picker.prompt = "Choose"
        picker.beginSheetModal(for: panel) { [weak self] result in
            guard let self, result == .OK, let url = picker.url else { return }
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 1440
                  ] as CFDictionary),
                  let data = NSBitmapImageRep(cgImage: thumbnail).representation(using: .jpeg, properties: [.compressionFactor: 0.82]) else {
                let alert = NSAlert()
                alert.messageText = "Couldn’t use this background image"
                alert.informativeText = "Choose an image that macOS can open."
                alert.beginSheetModal(for: self.panel)
                return
            }
            self.settings.imageData = data
            self.settings.style = .image
            self.settings.theme = nil
            self.syncControls()
            self.onChange(self.settings, self.iconSize)
        }
    }

    @objc private func removeImage() {
        settings.imageData = nil
        if settings.resolvedStyle == .image { settings.style = nil }
        syncControls()
        onChange(settings, iconSize)
    }

    @objc private func changeIconSize() {
        let newValue = ModuleIconSize(Int(iconSizeSlider.doubleValue.rounded()))
        guard newValue != iconSize else { return }
        iconSize = newValue
        updatePercentages()
        onChange(settings, iconSize)
    }

    @objc private func resetSettings() {
        settings = ModuleBackground()
        iconSize = .standard
        syncControls()
        onChange(settings, iconSize)
    }
}
