#if os(macOS)
import AppKit
#endif
import SwiftUI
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
    /// Kept as text so a layout still loads if it names a sample this version doesn't have.
    var sampleName: String?
    var sample: BackgroundSample? { sampleName.flatMap(BackgroundSample.init(rawValue:)) }
    struct Look: Codable, Equatable {
        var color: Color?
        var theme: ModuleTheme?
    }
    /// The color and theme a sample replaced, to put back when the sample is no longer showing.
    var lookBeforeSample: Look?
    var showsSample: Bool { resolvedStyle == .image && sample != nil }
    var selectionAccent: NSColor {
        if let theme { return theme.accent }
        guard let color else { return .secondaryLabelColor }
        return color.appKitColor.blended(withFraction: 0.4, of: color.prefersLightText ? .white : .black) ?? color.appKitColor
    }
    var resolvedStyle: Style { style ?? .solid }
    var strength: Int { min(max(gradientStrength ?? 24, 0), 100) }
    var percentage: Int { min(max(transparency, 0), 100) }
    var opacity: CGFloat { CGFloat(100 - percentage) / 100 }

    mutating func applyTheme(_ selected: ModuleTheme) {
        theme = selected
        lookBeforeSample = nil
        color = selected.color
        style = selected.style
        if selected.style.isGradient { gradientStrength = 100 }
    }

    /// Keeps the owner's own image, so they can switch back to it.
    mutating func useSample(_ selected: BackgroundSample) {
        if !showsSample { lookBeforeSample = Look(color: color, theme: theme) }
        sampleName = selected.rawValue
        color = selected.color
        theme = nil
        style = .image
    }

    mutating func useOwnImage(_ data: Data) {
        restoreLook()
        imageData = data
        sampleName = nil
        style = .image
    }

    /// Returns to the last image when choosing the image style, or starts with the first sample.
    mutating func useStyle(_ selected: Style) {
        guard selected != resolvedStyle else { return }
        if selected == .image, let sample = sample ?? (imageData == nil ? BackgroundSample.allCases.first : nil) {
            useSample(sample)
            return
        }
        restoreLook()
        style = selected == .solid ? nil : selected
    }

    private mutating func restoreLook() {
        guard showsSample, let look = lookBeforeSample else { return }
        color = look.color
        theme = look.theme
        lookBeforeSample = nil
    }

    mutating func removeOwnImage() {
        imageData = nil
        if resolvedStyle == .image && sample == nil { style = nil }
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
    case pine = "Pine"
    case wisteria = "Wisteria"
    case merlot = "Merlot"
    case walnut = "Walnut"
    case verdeAlpi = "Verde Alpi"
    case leather = "Leather"
    case goldLeaf = "Gold Leaf"
    case crushedVelvet = "Crushed Velvet"
    case damascusSteel = "Damascus Steel"
    case abalone = "Abalone"
    case petriDish = "Petri Dish"
    case honey = "Honey"
    case riso = "Riso"
    case departures = "Departures"
    case aqua = "Aqua"
    case classic = "Classic"
    case workbench = "Workbench"
    case pocket = "Pocket"
    case macOS = "macOS"
    case macOSDark = "macOS Dark"

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        if name == "Forgery Bureau" { self = .wisteria; return }
        if name == "Graphite" { self = .macOSDark; return }
        guard let theme = Self(rawValue: name) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown module theme: \(name)")
        }
        self = theme
    }

    var isMac: Bool { self == .macOS || self == .macOSDark }

    var textColor: NSColor? {
        let hex: UInt32? = switch self {
        case .riso: ThemeCraft.navy
        case .departures: ThemeCraft.cream
        case .aqua: 0x1b1f24
        case .classic: 0x000000
        case .workbench: 0xffffff
        case .pocket: ThemeCraft.lcdDark
        case .walnut: 0xffefd5
        case .goldLeaf: 0x2a1a0c
        case .crushedVelvet: 0xfff1ee
        case .damascusSteel: 0xf1f5f8
        case .vaporwave: 0xc0ff60
        default: nil
        }
        return hex.map { ModuleBackground.Color(hex: $0).appKitColor }
    }

    var accent: NSColor {
        if self == .macOS {
            return NSColor(name: nil) { appearance in
                let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                return ModuleBackground.Color(hex: dark ? 0xD0D4D9 : 0x505D70).appKitColor
            }
        }
        let hex: UInt32 = switch self {
        case .vaporwave: 0xC0FF60
        case .deepOcean: 0x63E4DA
        case .matcha: 0x42662D
        case .terracotta: 0x913A24
        case .pine: 0x78E5B1
        case .wisteria: 0x5B419E
        case .merlot: 0xFFA5BC
        case .walnut: 0xd9af69
        case .verdeAlpi: 0xb7dec6
        case .leather: 0xe3ad81
        case .goldLeaf: 0x7a2216
        case .crushedVelvet: 0xf0c98a
        case .damascusSteel: 0x8fcaf7
        case .abalone: 0xff8778
        case .petriDish: 0x972248
        case .honey: 0x895006
        case .riso: 0xc2214a
        case .departures: ThemeCraft.signal
        case .aqua: 0x1f6ad0
        case .classic: 0x000000
        case .workbench: 0xffb04a
        case .pocket: 0x204820
        case .macOS, .macOSDark: 0xD0D4D9
        }
        return ModuleBackground.Color(hex: hex).appKitColor
    }

    var scratchpadColors: (paper: UInt32, header: UInt32, text: UInt32) {
        switch self {
        case .vaporwave: (0x261641, 0x382057, 0xc0ff60)
        case .deepOcean: (0xd9f1f4, 0xbee4eb, 0x163941)
        case .matcha: (0xf2f5d8, 0xe6edbd, 0x2b3a22)
        case .terracotta: (0xffeadc, 0xf7cbb4, 0x482720)
        case .pine: (0x244b44, 0x1c413a, 0xe6fff2)
        case .wisteria: (0xf2f0ff, 0xdcd7ff, 0x322858)
        case .merlot: (0x50253d, 0x42192f, 0xffedf2)
        case .walnut: (0xf6e6cb,0xe9d3ad,0x3c291b)
        case .verdeAlpi: (0xc4d7c6,0xb0c9b6,0x193328)
        case .leather: (0xe8d6bd,0xdcc4a7,0x382719)
        case .goldLeaf: (0xfffaee, 0xf1e4c4, 0x3a2412)
        case .crushedVelvet: (0xf8e8e4, 0xecd1cd, 0x3d1018)
        case .damascusSteel: (0xe6eaee, 0xd0d7dd, 0x1f262d)
        case .abalone: (0x193d42,0x275356,0xeefdfa)
        case .petriDish: (0xf8ebbd,0xe9d79a,0x332c15)
        case .honey: (0xfff7da, 0xfce9b0, 0x493719)
        case .riso: (0xfbf8ef, 0xefe7d5, ThemeCraft.navy)
        case .departures: (0x0f1012, 0x25272b, ThemeCraft.cream)
        case .aqua: (0xffffff, 0xe6eaef, 0x1b1f24)
        case .classic: (0xffffff, 0xffffff, 0x000000)
        case .workbench: (0xffffff, 0xdbe6f2, ThemeCraft.amigaBlue)
        case .pocket: (0xa9c832, 0x8bac0f, ThemeCraft.lcdDark)
        case .macOS: (0xf5f5f6, 0xf5f5f6, 0x17202b)
        case .macOSDark: (0x393647, 0x393647, 0xffffff)
        }
    }

    /// Checkboxes and links on the theme's paper. Panels darker than their paper need a deeper accent there.
    var scratchpadAccent: NSColor {
        let hex: UInt32? = switch self {
        case .leather: scratchpadColors.text
        case .verdeAlpi: 0x325e47
        case .walnut: 0x815d29
        case .deepOcean: 0x126270
        case .crushedVelvet: 0x9b2136
        case .damascusSteel: 0x2b6a9e
        default: nil
        }
        return hex.map { ModuleBackground.Color(hex: $0).appKitColor } ?? accent
    }

    var style: ModuleBackground.Style {
        switch self {
        case .vaporwave, .deepOcean, .terracotta, .pine, .wisteria, .merlot, .honey, .walnut, .verdeAlpi, .leather, .goldLeaf, .crushedVelvet, .damascusSteel, .abalone, .petriDish, .riso, .departures, .aqua: .diagonalGradient
        case .matcha: .pinstripes
        case .macOS, .macOSDark, .classic, .workbench, .pocket: .solid
        }
    }

    var color: ModuleBackground.Color {
        switch self {
        case .vaporwave: .init(hex: 0x263882)
        case .deepOcean: .init(hex: 0x132a49)
        case .matcha: .init(hex: 0xdce8be)
        case .terracotta: .init(hex: 0xf5dfc7)
        case .pine: .init(hex: 0x0c302f)
        case .wisteria: .init(hex: 0xe8e4ff)
        case .merlot: .init(hex: 0x32172d)
        case .walnut: .init(hex: 0x271b16)
        case .verdeAlpi: .init(hex: 0x0a2118)
        case .leather: .init(hex: 0x241a16)
        case .goldLeaf: .init(hex: 0xf5edda)
        case .crushedVelvet: .init(hex: 0x260910)
        case .damascusSteel: .init(hex: 0x191c20)
        case .abalone: .init(hex: 0x103033)
        case .petriDish: .init(hex: 0xffedbb)
        case .honey: .init(hex: 0xffedbc)
        case .riso: .init(hex: 0xf6f1e5)
        case .departures: .init(hex: 0x2a2c30)
        case .aqua: .init(hex: 0xf4f6f8)
        case .classic: .init(hex: 0xe6e6e6)
        case .workbench: .init(hex: ThemeCraft.amigaBlue)
        case .pocket: .init(hex: ThemeCraft.lcd)
        case .macOSDark: .init(hex: 0x23213c)
        case .macOS: .init(hex: 0xeff0f1)
        }
    }

    var gradientStops: [ModuleBackground.Color] {
        switch self {
        case .vaporwave: [.init(hex: 0x4e277f), .init(hex: 0x903568)]
        case .deepOcean: [.init(hex: 0x126270)]
        case .terracotta: [.init(hex: 0xe79d82)]
        case .pine: [.init(hex: 0x28614e)]
        case .wisteria: [.init(hex: 0xbbbff1)]
        case .merlot: [.init(hex: 0x792d48)]
        case .walnut: [.init(hex: 0x412c21)]
        case .verdeAlpi: [.init(hex: 0x1b392d)]
        case .leather: [.init(hex: 0x3a2a22)]
        case .goldLeaf: [.init(hex: 0xdccba3)]
        case .crushedVelvet: [.init(hex: 0x48131e)]
        case .damascusSteel: [.init(hex: 0x343b43)]
        case .abalone: [.init(hex: 0x235456)]
        case .petriDish: [.init(hex: 0xe4ce95)]
        case .honey: [.init(hex: 0xeac373)]
        case .riso: [.init(hex: 0xe9e1cf)]
        case .departures: [.init(hex: 0x1b1c1f)]
        case .aqua: [.init(hex: 0xdfe5ec)]
        case .matcha, .macOS, .macOSDark, .classic, .workbench, .pocket: []
        }
    }

    var patternColor: NSColor? {
        switch self {
        case .matcha: ModuleBackground.Color(hex: 0x98ad7b).appKitColor.withAlphaComponent(0.28)
        default: nil
        }
    }

    #if os(macOS)
    var swatch: NSImage {
        NSImage(size: CGSize(width: 25, height: 15), flipped: false) { bounds in
            NSBezierPath(roundedRect: bounds, xRadius: 3, yRadius: 3).addClip()
            let base = color.appKitColor
            if hasBusyMaterial, let headerTexture {
                // The panel color alone would not suggest gold, velvet or steel.
                headerTexture.draw(in: bounds, from: CGRect(x: 0, y: 0, width: bounds.width * 8, height: bounds.height * 8),
                                   operation: .copy, fraction: 1)
            } else if self == .macOS {
                base.setFill()
                bounds.fill()
                NSColor.darkGray.setFill()
                bounds.divided(atDistance: bounds.width / 2, from: .maxXEdge).slice.fill()
            } else if self == .macOSDark {
                base.setFill()
                bounds.fill()
            } else if let gradient = NSGradient(colors: [base] + gradientStops.map(\.appKitColor)), style.isGradient {
                gradient.draw(in: bounds, angle: -35)
                if craft == .riso {
                    NSGraphicsContext.current?.compositingOperation = .multiply
                    for (x, ink) in [(CGFloat(4), ThemeCraft.pink), (10, ThemeCraft.teal)] {
                        ModuleBackground.Color(hex: ink).appKitColor.setFill()
                        NSBezierPath(ovalIn: CGRect(x: x, y: 2, width: 11, height: 11)).fill()
                    }
                } else if craft == .departures {
                    accent.setFill()
                    CGRect(x: 5, y: 3, width: 6, height: 9).fill()
                    CGRect(x: 14, y: 3, width: 6, height: 9).fill()
                    base.setFill()
                    CGRect(x: 0, y: 7, width: bounds.width, height: 1).fill()
                }
                if craft == .aqua {
                    NSGradient(colors: [.white, accent, .white])?.draw(in: NSBezierPath(ovalIn: CGRect(x: 7, y: 2, width: 11, height: 11)), angle: -90)
                }
            } else if let craft {
                base.setFill()
                bounds.fill()
                if craft == .classic {
                    NSColor.black.setFill()
                    for y in stride(from: CGFloat(3), to: 13, by: 2) { CGRect(x: 3, y: y, width: 19, height: 1).fill() }
                } else if craft == .workbench {
                    NSColor.white.setFill()
                    CGRect(x: 4, y: 3, width: 11, height: 9).fill()
                    accent.setFill()
                    CGRect(x: 11, y: 5, width: 10, height: 7).fill()
                } else {
                    for (x, ink) in [(CGFloat(4), ThemeCraft.lcdDark), (10, ThemeCraft.lcdMid), (16, ThemeCraft.lcdLight)] {
                        ModuleBackground.Color(hex: ink).appKitColor.setFill()
                        CGRect(x: x, y: 5, width: 5, height: 5).fill()
                    }
                }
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
    #endif
}

#if os(macOS)
struct ModuleIconSize: Equatable {
    static let range = 60...160
    static let standard = ModuleIconSize()

    let percentage: Int

    init(_ percentage: Int = 100) {
        self.percentage = min(max(percentage, Self.range.lowerBound), Self.range.upperBound)
    }

    private var scale: CGFloat { CGFloat(percentage) / 100 }
    /// Icons grow with the height of the display a module fills, past the sizes offered for the desktop.
    func enlarged(for height: CGFloat) -> ModuleIconSize {
        let growth = min(max(1.4 * height / 900, 1.4), 2.4)
        return ModuleIconSize(enlarged: min(Int((CGFloat(percentage) * growth).rounded()), Self.largest))
    }
    static let largest = 240
    private init(enlarged percentage: Int) { self.percentage = percentage }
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
    private lazy var done = NSButton(title: "Done", target: self, action: #selector(close))
    private let colorWell = NSColorWell(style: .minimal)
    private let colorOutline = ColorWellOutline()
    private let gallery = NSPopover()
    private let themePicker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let stylePicker = NSButton(title: "", target: nil, action: nil)
    private let stylePopover = NSPopover()
    private let gradientSlider = NSSlider(value: 24, minValue: 0, maxValue: 100, target: nil, action: nil)
    private let gradientValue = NSTextField(labelWithString: "")
    private let sampleGrid = NSHostingView(rootView: BackgroundSampleGrid(choose: { _ in }))
    private lazy var sampleGridHeight = sampleGrid.heightAnchor.constraint(equalToConstant: 0)
    private var ownThumbnail: CGImage?
    private var ownThumbnailData: Data?
    private let imageLabel = NSTextField(labelWithString: "Background image")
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
    private var backgroundRows: [NSView] = []
    private var gradientRow: [NSView] = []
    private var imageRow: [NSView] = []
    private var rowSpacing: [NSLayoutConstraint] = []
    private var backgroundEditable: Bool { settings.theme?.isMac != true }
    private var settings = ModuleBackground()
    private var iconSize = ModuleIconSize.standard

    init(showIconSize: Bool = true, onChange: @escaping (ModuleBackground, ModuleIconSize) -> Void) {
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
        sampleGrid.sizingOptions = []
        backgroundRows = [colorLabel, colorOutline, styleLabel, stylePicker]
        gradientRow = [gradientLabel, gradientSlider, gradientValue]
        imageRow = [imageLabel, imageButton, removeImageButton]
        imageButton.target = self
        imageButton.action = #selector(chooseImage)
        removeImageButton.target = self
        removeImageButton.action = #selector(removeImage)
        removeImageButton.setAccessibilityLabel("Remove your background image")
        let transparencyLabel = NSTextField(labelWithString: "Transparency")
        let iconSizeLabel = NSTextField(labelWithString: "Icon size")
        for view in [iconSizeLabel, iconSizeSlider, iconSizeValue] as [NSView] { view.isHidden = !showIconSize }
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
        themePicker.menu?.addItem(.separator())
        themePicker.addItem(withTitle:"Browse Gallery…")
        themePicker.target = self
        themePicker.action = #selector(changeTheme)
        themePicker.setAccessibilityLabel(themeLabel.stringValue)
        stylePicker.bezelStyle = .rounded
        stylePicker.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
        stylePicker.imagePosition = .imageTrailing
        stylePicker.target = self
        stylePicker.action = #selector(showStyles)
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
        done.keyEquivalent = "\r"
        panel.defaultButtonCell = done.cell as? NSButtonCell
        for view in [themeLabel, themePicker, colorLabel, styleLabel, stylePicker, transparencyLabel, iconSizeLabel, colorOutline, transparencySlider,
                     iconSizeSlider, transparencyValue, iconSizeValue, gradientLabel, gradientSlider, gradientValue,
                     imageLabel, sampleGrid, imageButton, removeImageButton, reset, done] as [NSView] {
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
            sampleGrid.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor, constant: -BackgroundSampleGrid.outset),
            sampleGrid.trailingAnchor.constraint(equalTo: colorOutline.trailingAnchor, constant: BackgroundSampleGrid.outset),
            sampleGridHeight,
            removeImageButton.trailingAnchor.constraint(equalTo: stylePicker.trailingAnchor),
            removeImageButton.centerYAnchor.constraint(equalTo: imageButton.centerYAnchor),
            removeImageButton.leadingAnchor.constraint(greaterThanOrEqualTo: imageButton.trailingAnchor, constant: 4),
            transparencyLabel.leadingAnchor.constraint(equalTo: colorLabel.leadingAnchor),
            transparencyLabel.centerYAnchor.constraint(equalTo: transparencySlider.centerYAnchor),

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
            reset.topAnchor.constraint(equalTo: showIconSize ? iconSizeSlider.bottomAnchor : transparencySlider.bottomAnchor, constant: 16),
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

    func windowWillClose(_ notification: Notification) { gallery.close(); stylePopover.close(); colorWell.deactivate() }

    private func arrangeRows() {
        let gradient = backgroundEditable && settings.resolvedStyle.isGradient
        let samples = backgroundEditable && settings.resolvedStyle == .image
        let image = samples || backgroundEditable && settings.imageData != nil
        backgroundRows.forEach { $0.isHidden = !backgroundEditable }
        gradientRow.forEach { $0.isHidden = !gradient }
        imageRow.forEach { $0.isHidden = !image }
        removeImageButton.isHidden = !image || settings.imageData == nil
        sampleGrid.isHidden = !samples
        sampleGridHeight.constant = BackgroundSampleGrid.height(ownImage: settings.imageData != nil)
        NSLayoutConstraint.deactivate(rowSpacing)
        let afterStyle = gradient ? gradientSlider.bottomAnchor : stylePicker.bottomAnchor
        let last = backgroundEditable ? (image ? imageButton.bottomAnchor : afterStyle) : themePicker.bottomAnchor
        rowSpacing = [transparencySlider.topAnchor.constraint(equalTo: last, constant: 12)]
        if samples {
            rowSpacing += [
                imageLabel.topAnchor.constraint(equalTo: afterStyle, constant: 12),
                sampleGrid.topAnchor.constraint(equalTo: imageLabel.bottomAnchor, constant: 8 - BackgroundSampleGrid.outset),
                imageButton.topAnchor.constraint(equalTo: sampleGrid.bottomAnchor, constant: 10 - BackgroundSampleGrid.outset),
                imageButton.leadingAnchor.constraint(equalTo: imageLabel.leadingAnchor)
            ]
        } else {
            rowSpacing += [
                imageLabel.centerYAnchor.constraint(equalTo: imageButton.centerYAnchor),
                imageButton.topAnchor.constraint(equalTo: afterStyle, constant: 10),
                imageButton.leadingAnchor.constraint(equalTo: stylePicker.leadingAnchor)
            ]
        }
        NSLayoutConstraint.activate(rowSpacing)
        guard let content = panel.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let height = ceil(content.bounds.maxY - done.frame.minY + 13)
        var frame = panel.frame
        let top = frame.maxY
        frame.size.height = panel.frameRect(forContentRect: NSRect(x: 0, y: 0, width: content.bounds.width, height: height)).height
        frame.origin.y = top - frame.height
        if let screen = panel.screen { frame.origin.y = max(screen.visibleFrame.minY, frame.minY) }
        panel.setFrame(frame, display: panel.isVisible)
    }

    private func syncControls() {
        let editable = backgroundEditable
        if !editable { colorWell.deactivate() }
        for control in [colorWell, stylePicker, imageButton] as [NSControl] {
            control.isEnabled = editable
        }
        updateSamples()
        arrangeRows()
        colorWell.color = settings.color?.appKitColor ?? .windowBackgroundColor
        themePicker.selectItem(withTitle: settings.theme?.rawValue ?? "Custom")
        stylePicker.title = settings.resolvedStyle.rawValue
        stylePicker.bezelColor = settings.selectionAccent
        gradientSlider.integerValue = settings.strength
        gradientSlider.isEnabled = editable && settings.resolvedStyle.isGradient
        removeImageButton.isEnabled = editable && settings.imageData != nil
        transparencySlider.integerValue = settings.percentage
        iconSizeSlider.integerValue = iconSize.percentage
        updatePercentages()
    }

    private func updateSamples() {
        if ownThumbnailData != settings.imageData {
            ownThumbnailData = settings.imageData
            ownThumbnail = settings.imageData.flatMap(BackgroundSample.thumbnail(of:))
        }
        sampleGrid.rootView = BackgroundSampleGrid(selected: settings.sample, ownImage: ownThumbnail) { [weak self] sample in
            self?.chooseSample(sample)
        }
    }

    private func chooseSample(_ sample: BackgroundSample?) {
        guard backgroundEditable else { return }
        if let sample { settings.useSample(sample) }
        else if let own = settings.imageData { settings.useOwnImage(own) }
        syncControls()
        onChange(settings, iconSize)
    }

    private func updatePercentages() {
        gradientValue.stringValue = "\(settings.strength)%"
        transparencyValue.stringValue = "\(settings.percentage)%"
        iconSizeValue.stringValue = "\(iconSize.percentage)%"
    }

    @objc private func changeColor() {
        guard backgroundEditable else { return }
        guard let selected = ModuleBackground.Color(colorWell.color), settings.color != selected else { return }
        settings.color = selected
        settings.theme = nil
        syncControls()
        onChange(settings, iconSize)
    }

    @objc private func changeTheme() {
        if themePicker.titleOfSelectedItem == "Browse Gallery…" {
            syncControls()
            gallery.behavior = .transient
            gallery.contentViewController = NSHostingController(rootView: ThemeGallery(selected:settings.theme) { [weak self] theme in
                guard let self else { return }
                gallery.close()
                themePicker.selectItem(withTitle:theme.rawValue)
                changeTheme()
            })
            gallery.show(relativeTo:themePicker.bounds,of:themePicker,preferredEdge:.maxY)
            return
        }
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

    @objc private func showStyles() {
        guard backgroundEditable else { return }
        let accent = settings.selectionAccent
        let foreground: SwiftUI.Color = ModuleBackground.Color(accent)?.prefersLightText == true ? .white : .black
        let choices = VStack(alignment: .leading, spacing: 2) {
            ForEach(ModuleBackground.Style.allCases, id: \.self) { [weak self] style in
                let selected = style == self?.settings.resolvedStyle
                Button {
                    guard let self else { return }
                    self.stylePopover.close()
                    self.stylePopover.contentViewController = nil
                    self.changeStyle(style)
                } label: {
                    HStack {
                        Text(style.rawValue)
                        Spacer()
                        if selected { Image(systemName: "checkmark") }
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .foregroundStyle(selected ? foreground : .primary)
                    .background(selected ? SwiftUI.Color(nsColor: accent) : .clear, in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                 .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(5).frame(width: 176)
        stylePopover.behavior = .transient
        stylePopover.contentViewController = NSHostingController(rootView: choices)
        stylePopover.show(relativeTo: stylePicker.bounds, of: stylePicker, preferredEdge: .maxY)
    }

    private func changeStyle(_ style: ModuleBackground.Style) {
        guard backgroundEditable else { return }
        guard style != settings.resolvedStyle else { return }
        settings.useStyle(style)
        syncControls()
        onChange(settings, iconSize)
    }

    @objc private func changeGradient() {
        guard backgroundEditable else { return }
        let value = Int(gradientSlider.doubleValue.rounded())
        guard value != settings.strength else { return }
        settings.gradientStrength = value
        updatePercentages()
        onChange(settings, iconSize)
    }

    @objc private func chooseImage() {
        guard backgroundEditable else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.image]
        picker.prompt = "Choose"
        picker.beginSheetModal(for: panel) { [weak self] result in
            guard let self, self.backgroundEditable, result == .OK, let url = picker.url else { return }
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
            self.settings.useOwnImage(data)
            self.syncControls()
            self.onChange(self.settings, self.iconSize)
        }
    }

    @objc private func removeImage() {
        guard backgroundEditable else { return }
        settings.removeOwnImage()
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
#endif
