import AppKit
import QuickLookThumbnailing

final class ModuleSurface: NSView {
    private var background = ModuleBackground()
    private var glass: MacGlassView?
    private let backdrop = CALayer()
    private let outline = CALayer()
    private let gradient = CAGradientLayer()
    private let pattern = CAShapeLayer()
    private let photo = CALayer()
    var onResize: ((CGSize) -> Void)?
    var tabStripHeight: CGFloat = 0 {
        didSet { if oldValue != tabStripHeight { needsDisplay = true } }
    }

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size {
            onResize?(newSize)
            needsDisplay = true
        }
        super.setFrameSize(newSize)
    }

    func applyBackground(_ settings: ModuleBackground) {
        if background.imageData != settings.imageData {
            photo.contents = settings.imageData.flatMap { NSBitmapImageRep(data: $0)?.cgImage }
        }
        background = settings
        let native = settings.theme == .macOS
        if native {
            if glass == nil {
                let effect = MacGlassView(frame: bounds)
                effect.autoresizingMask = [.width, .height]
                effect.layer?.cornerRadius = 22
                effect.layer?.cornerCurve = .continuous
                effect.layer?.masksToBounds = true
                effect.layer?.borderWidth = 0.75
                effect.layer?.borderColor = NSColor.white.withAlphaComponent(0.36).cgColor
                addSubview(effect, positioned: .below, relativeTo: nil)
                glass = effect
            }
            glass?.alphaValue = settings.opacity
        } else {
            glass?.removeFromSuperview()
            glass = nil
        }
        appearance = native ? nil : settings.color.flatMap { NSAppearance(named: $0.prefersLightText ? .darkAqua : .aqua) }
        needsDisplay = true
    }

    override var wantsUpdateLayer: Bool { true }
    override var isOpaque: Bool { false }

    override func updateLayer() {
        guard let layer else { return }
        if backdrop.superlayer == nil {
            layer.insertSublayer(backdrop, at: 0)
            layer.insertSublayer(outline, above: backdrop)
            backdrop.addSublayer(gradient)
            backdrop.addSublayer(pattern)
            backdrop.addSublayer(photo)
            photo.contentsGravity = .resizeAspectFill
            photo.opacity = 0.48
            backdrop.masksToBounds = true
            backdrop.allowsGroupOpacity = true
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.isHidden = glass != nil
        outline.isHidden = glass != nil
        var body = layer.bounds
        body.size.height = max(0, body.height - tabStripHeight)
        backdrop.frame = body
        gradient.frame = backdrop.bounds
        pattern.frame = backdrop.bounds
        photo.frame = backdrop.bounds
        backdrop.opacity = Float(background.opacity)
        let fill = (background.color?.appKitColor ?? .windowBackgroundColor).usingColorSpace(.sRGB) ?? .windowBackgroundColor
        let shade: NSColor = ModuleBackground.Color(fill)?.prefersLightText == true ? .white : .black
        backdrop.backgroundColor = fill.cgColor
        gradient.isHidden = true
        pattern.isHidden = true
        photo.isHidden = true
        switch background.resolvedStyle {
        case .solid:
            break
        case .verticalGradient, .diagonalGradient:
            let diagonal = background.resolvedStyle == .diagonalGradient
            gradient.startPoint = CGPoint(x: diagonal ? 0 : 0.5, y: 1)
            gradient.endPoint = CGPoint(x: diagonal ? 1 : 0.5, y: 0)
            let endpointShade: NSColor = shade == .white ? .black : .white
            gradient.colors = background.gradientColors(startingAt: fill, defaultEnd: endpointShade).map(\.cgColor)
            gradient.locations = background.theme == .vaporwave ? [0, 0.42, 1] : nil
            gradient.isHidden = false
        case .image:
            let baseShade: NSColor = shade == .white ? .black : .white
            backdrop.backgroundColor = (fill.blended(withFraction: 0.65, of: baseShade) ?? fill).cgColor
            photo.isHidden = false
        case .pinstripes, .dots:
            let pinstripes = background.resolvedStyle == .pinstripes
            let path = CGMutablePath()
            if pinstripes {
                for x in stride(from: CGFloat(8), to: pattern.bounds.width, by: 9) {
                    path.addRect(CGRect(x: x, y: 0, width: 1, height: pattern.bounds.height))
                }
            } else {
                for y in stride(from: CGFloat(7), to: pattern.bounds.height, by: 12) {
                    for x in stride(from: CGFloat(7), to: pattern.bounds.width, by: 12) {
                        path.addEllipse(in: CGRect(x: x, y: y, width: 1.6, height: 1.6))
                    }
                }
            }
            pattern.path = path
            pattern.fillColor = (background.theme?.patternColor ?? shade.withAlphaComponent(pinstripes ? 0.12 : 0.19)).cgColor
            pattern.isHidden = false
        }
        let border = NSColor.separatorColor
        outline.frame = body
        outline.borderColor = border.withAlphaComponent(border.alphaComponent * background.opacity).cgColor
        outline.borderWidth = tabStripHeight == 0 ? 0.5 : 1
        outline.cornerRadius = tabStripHeight == 0 ? 18 : 15
        outline.cornerCurve = .continuous
        backdrop.cornerRadius = outline.cornerRadius
        backdrop.cornerCurve = .continuous
        CATransaction.commit()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

private final class ThumbnailFrame: NSView {
    var native = false
    var isSelected = false { didSet { needsDisplay = true } }
    var ink = NSColor.labelColor { didSet { needsDisplay = true } }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = native && isSelected ? ink.withAlphaComponent(0.15).cgColor : nil
        layer?.borderColor = isSelected ? ink.cgColor : nil
        layer?.borderWidth = isSelected ? 2 : 0
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

final class ModuleThumbnail: NSCollectionViewItem {
    static let reuseIdentifier = NSUserInterfaceItemIdentifier("module-thumbnail")
    private static let maximumPreviewHeight = ModuleIconSize(ModuleIconSize.range.upperBound).previewHeight

    private static let thumbnails: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 240
        return cache
    }()

    private let preview = NSImageView()
    private lazy var previewHeight = preview.heightAnchor.constraint(equalToConstant: ModuleIconSize.standard.previewHeight)
    private let filename = NSTextField(labelWithString: "")
    private var request: QLThumbnailGenerator.Request?
    private var thumbnailKey: NSString?

    override func loadView() {
        view = ThumbnailFrame(frame: CGRect(origin: .zero, size: ModuleIconSize.standard.thumbnailSize))
        view.wantsLayer = true
        view.layer?.cornerRadius = 9
        view.layer?.cornerCurve = .continuous
        preview.imageScaling = .scaleProportionallyUpOrDown
        filename.font = .systemFont(ofSize: 11)
        filename.alignment = .center
        filename.lineBreakMode = .byTruncatingMiddle
        for subview in [preview, filename] as [NSView] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            preview.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            preview.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            previewHeight,
            filename.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 6),
            filename.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            filename.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3)
        ])
        imageView = preview
        textField = filename
        updateHighlight()
    }

    override var isSelected: Bool {
        didSet { if isViewLoaded { updateHighlight() } }
    }

    private func updateHighlight() {
        (view as? ThumbnailFrame)?.isSelected = isSelected
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        cancelThumbnail()
        thumbnailKey = nil
    }

    deinit { cancelThumbnail() }

    private func cancelThumbnail() {
        if let request { QLThumbnailGenerator.shared.cancel(request) }
        request = nil
    }

    func applySize(_ size: ModuleIconSize) {
        _ = view
        previewHeight.constant = size.previewHeight
    }

    func applyTheme(_ theme: ModuleTheme?) {
        _ = view
        let ink = theme?.textColor ?? .labelColor
        filename.textColor = ink
        (view as? ThumbnailFrame)?.native = theme == .macOS
        (view as? ThumbnailFrame)?.ink = theme == .macOS ? .controlAccentColor : ink
    }

    func show(_ url: URL, scale: CGFloat) {
        _ = view
        filename.stringValue = FileManager.default.displayName(atPath: url.path)
        view.toolTip = url.path
        let metadata = try? url.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey])
        let modified = metadata?.contentModificationDate?.timeIntervalSinceReferenceDate ?? 0
        let bytes = metadata?.fileSize ?? 0
        let key = "\(url.absoluteString)|\(scale)|\(modified)|\(bytes)" as NSString
        guard key != thumbnailKey else { return }
        cancelThumbnail()
        thumbnailKey = key
        if let cached = Self.thumbnails.object(forKey: key) {
            preview.image = cached
            return
        }
        preview.image = NSWorkspace.shared.icon(forFile: url.path)
        guard let metadata, metadata.isDirectory == false else { return }
        let size = CGSize(width: Self.maximumPreviewHeight, height: Self.maximumPreviewHeight)
        let request = QLThumbnailGenerator.Request(fileAt: url, size: size,
                                                    scale: scale, representationTypes: [.thumbnail, .lowQualityThumbnail])
        self.request = request
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] representation, _ in
            DispatchQueue.main.async {
                guard let self, self.request === request else { return }
                self.request = nil
                guard let representation else { return }
                let image = representation.nsImage
                Self.thumbnails.setObject(image, forKey: key)
                self.preview.image = image
            }
        }
    }
}
