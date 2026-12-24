import AppKit
import QuickLookThumbnailing

final class ModuleSurface: NSView {
    private var background = ModuleBackground()
    private var glass: MacGlassView?
    private let backdrop = CALayer()
    private let gradient = CAGradientLayer()
    private let pattern = CAShapeLayer()
    private let photo = CALayer()
    private let headerTexture = CALayer()
    private let cameraTexture = CALayer()
    private var veneerTiles: [CALayer] = []
    private static let bandEdge: CGFloat = 2
    /// How far a textured theme's title band reaches down from the top of the panel.
    static let bandHeight = DividerTabs.height - bandEdge
    private let veneerMask = CAShapeLayer()
    weak var tabStrip: DividerTabs?
    /// Shows where a card would land. A point is in the window, and `reordering` means the card comes from this module.
    var cardDragged: ((ModuleCard, _ point: NSPoint, _ reordering: Bool) -> Bool)?
    var cardDragEnded: (() -> Void)?
    var cardDropped: ((ModuleCard, _ point: NSPoint, _ reordering: Bool) -> Bool)?

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let card = ModuleCard.dragged(in: sender) else { return [] }
        let reordering = isReordering(sender)
        let operation: NSDragOperation = reordering ? .move : .copy
        guard sender.draggingSourceOperationMask.contains(operation),
              cardDragged?(card, sender.draggingLocation, reordering) == true else {
            cardDragEnded?()
            return []
        }
        return operation
    }

    private func isReordering(_ sender: NSDraggingInfo) -> Bool {
        window != nil && (sender.draggingSource as? NSView)?.window === window
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { cardDragEnded?() }

    override func draggingEnded(_ sender: NSDraggingInfo) { cardDragEnded?() }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        cardDragEnded?()
        let reordering = isReordering(sender)
        guard sender.draggingSourceOperationMask.contains(reordering ? .move : .copy),
              let card = ModuleCard.dragged(in: sender) else { return false }
        return cardDropped?(card, sender.draggingLocation, reordering) == true
    }

    /// A panel that fills the display has square corners.
    var fillsScreen = false { didSet { if oldValue != fillsScreen { needsDisplay = true } } }
    /// The height beside a camera housing. The background covers it and nothing else is placed there.
    var topInset: CGFloat = 0 { didSet { if oldValue != topInset { needsDisplay = true } } }
    var onResize: ((CGSize) -> Void)?
    override func layout() {
        super.layout()
        glass?.frame = bounds
    }

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size {
            onResize?(newSize)
            needsDisplay = true
        }
        super.setFrameSize(newSize)
    }

    func applyBackground(_ settings: ModuleBackground) {
        if background.imageData != settings.imageData || background.sample != settings.sample {
            if let sample = settings.sample { photo.contents = sample.image }
            else { photo.contents = settings.imageData.flatMap { NSBitmapImageRep(data: $0)?.cgImage } }
        }
        background = settings
        let native = settings.theme?.isMac == true
        if native {
            if glass == nil {
                let effect = MacGlassView(frame: bounds)
                addSubview(effect, positioned: .below, relativeTo: nil)
                glass = effect
                needsLayout = true
            }
            glass?.alphaValue = settings.opacity
        } else {
            glass?.removeFromSuperview()
            glass = nil
        }
        appearance = settings.theme == .macOSDark ? NSAppearance(named: .darkAqua) : native ? nil : settings.color.flatMap { NSAppearance(named: $0.prefersLightText ? .darkAqua : .aqua) }
        needsDisplay = true
    }

    /// Exposes the same tinted backing around the selected tab as along the bottom of the veneer.
    /// The tab face itself still opens directly onto the toolbar.
    static func bandOpening(for strip: DividerTabs) -> CGPath? {
        guard let tab = strip.selectedOutline else { return nil }
        let edge = tab.copy(strokingWithWidth: 2 * bandEdge, lineCap: .round, lineJoin: .round, miterLimit: 1)
        // The first and last tabs touch the ends of the strip, so leave room for their edges.
        let viewport = strip.tabViewport.boundingBox.insetBy(dx: -bandEdge, dy: 0)
        return tab.union(edge).intersection(CGPath(rect: viewport, transform: nil))
    }

    override var wantsUpdateLayer: Bool { true }
    override var isOpaque: Bool { false }

    override func updateLayer() {
        guard let layer else { return }
        let outlined = Readability.shared.strong && !fillsScreen
        layer.borderWidth = outlined ? 2 : 0
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer.borderColor = outlined ? (background.theme?.textColor ?? .labelColor).cgColor : nil
        }
        layer.cornerRadius = fillsScreen ? 0 : CGFloat(min(32,max(0,UserDefaults.standard.object(forKey:"PanelRadius") as? Int ?? 22)))
        if backdrop.superlayer == nil {
            layer.insertSublayer(backdrop, at: 0)
            layer.cornerCurve = .continuous
            layer.masksToBounds = true
            backdrop.addSublayer(gradient)
            backdrop.addSublayer(pattern)
            backdrop.addSublayer(photo)
            backdrop.addSublayer(headerTexture)
            backdrop.addSublayer(cameraTexture)
            photo.contentsGravity = .resizeAspectFill
            photo.opacity = 0.48
            backdrop.allowsGroupOpacity = true
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.isHidden = glass != nil
        backdrop.frame = layer.bounds
        gradient.frame = backdrop.bounds
        pattern.frame = backdrop.bounds
        photo.frame = backdrop.bounds
        let headerHeight = min(Self.bandHeight, backdrop.bounds.height)
        // A veneer runs on up past the camera. A drawn title strip keeps its height and stays below it.
        let slab = background.theme?.usesSlabTexture == true
        let rise = slab && background.theme?.drawsTitleStrip == false ? topInset : 0
        headerTexture.frame = CGRect(x: 0, y: backdrop.bounds.height - topInset - headerHeight,
                                     width: backdrop.bounds.width, height: headerHeight + rise)
        if background.theme?.usesSlabTexture == true, let veneer = background.theme?.panelTexture {
            headerTexture.backgroundColor = nil
            headerTexture.contents = nil
            headerTexture.masksToBounds = true
            let tiles = PremiumTextureGrid.tiles(in: headerTexture.bounds.size, imageSize: veneer.size)
            while veneerTiles.count > tiles.count { veneerTiles.removeLast().removeFromSuperlayer() }
            while veneerTiles.count < tiles.count {
                let layer = CALayer()
                layer.contentsGravity = .resize
                headerTexture.addSublayer(layer)
                veneerTiles.append(layer)
            }
            for (layer, tile) in zip(veneerTiles, tiles) {
                layer.contents = veneer
                layer.bounds = CGRect(origin: .zero, size: tile.rect.size)
                layer.position = CGPoint(x: tile.rect.midX, y: headerTexture.bounds.height - tile.rect.midY)
                layer.setAffineTransform(CGAffineTransform(scaleX: tile.mirrorX ? -1 : 1,
                                                           y: tile.mirrorY ? -1 : 1))
            }
        } else {
            veneerTiles.forEach { $0.removeFromSuperlayer() }
            veneerTiles.removeAll()
            headerTexture.contents = nil
            headerTexture.backgroundColor = background.theme?.headerTexture.map { NSColor(patternImage: $0).cgColor }
        }
        // A repeating pattern is as tall as the band, so its reflection meets it without a seam.
        cameraTexture.isHidden = topInset == 0 || slab
        cameraTexture.backgroundColor = cameraTexture.isHidden ? nil : headerTexture.backgroundColor
        cameraTexture.bounds = headerTexture.bounds
        cameraTexture.position = CGPoint(x: headerTexture.frame.midX, y: headerTexture.frame.maxY + headerTexture.bounds.height / 2)
        cameraTexture.setAffineTransform(CGAffineTransform(scaleX: 1, y: -1))
        if background.theme?.usesSlabTexture == true, let tabStrip, let opening = Self.bandOpening(for: tabStrip) {
            let origin = tabStrip.convert(.zero as CGPoint, to: self)
            let shift = CGAffineTransform(translationX: origin.x - headerTexture.frame.minX,
                                          y: origin.y - headerTexture.frame.minY)
            let mask = CGMutablePath()
            mask.addRect(headerTexture.bounds)
            mask.addPath(opening, transform: shift)
            veneerMask.frame = headerTexture.bounds
            veneerMask.fillRule = .evenOdd
            veneerMask.path = mask
            headerTexture.mask = veneerMask
        } else {
            headerTexture.mask = nil
        }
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
        CATransaction.commit()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

private final class ThumbnailFrame: NSView {
    private var hovered = false { didSet { needsDisplay = true } }
    override init(frame:CGRect) {
        super.init(frame:frame)
        addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeAlways,.mouseEnteredAndExited,.inVisibleRect],owner:self,userInfo:nil))
    }
    required init?(coder:NSCoder) { fatalError("Programmatic view") }
    override func mouseEntered(with event:NSEvent) { hovered = true }
    override func mouseExited(with event:NSEvent) { hovered = false }
    var isSelected = false { didSet { needsDisplay = true } }
    var ink = NSColor.labelColor { didSet { needsDisplay = true } }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = isSelected || hovered ? ink.withAlphaComponent(isSelected ? (Readability.shared.strong ? 0.3 : 0.15) : 0.08).cgColor : nil
        layer?.borderColor = isSelected ? ink.cgColor : nil
        layer?.borderWidth = isSelected ? (Readability.shared.strong ? 3 : 2) : 0
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

final class ModuleThumbnail: NSCollectionViewItem {
    static let reuseIdentifier = NSUserInterfaceItemIdentifier("module-thumbnail")
    private let preview = FilePreviewView()
    private lazy var previewHeight = preview.heightAnchor.constraint(equalToConstant: ModuleIconSize.standard.previewHeight)
    private let filename = NSTextField(labelWithString: "")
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
        preview.resetPreview()
    }

    func applySize(_ size: ModuleIconSize) {
        _ = view
        previewHeight.constant = size.previewHeight
        filename.font = .systemFont(ofSize: Readability.shared.text(11))
    }

    func applyTheme(_ theme: ModuleTheme?, accent: NSColor? = nil) {
        _ = view
        let ink = theme?.textColor ?? .labelColor
        filename.textColor = ink
        (view as? ThumbnailFrame)?.ink = accent ?? theme?.accent ?? .controlAccentColor
    }

    func show(_ url: URL, details: FileDetails, scale: CGFloat) {
        _ = view
        if filename.stringValue != details.name { filename.stringValue = details.name }
        view.toolTip = url.path
        preview.show(url, details: details, scale: scale)
    }
}

/// Both file views use the same Quick Look cache and show a system icon while loading.
final class FilePreviewView: NSImageView {
    private static let maximumPreviewHeight = ModuleIconSize(ModuleIconSize.range.upperBound).previewHeight

    private static let thumbnails: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 240
        return cache
    }()

    private var request: QLThumbnailGenerator.Request?
    private var thumbnailKey: NSString?

    deinit { if let request { QLThumbnailGenerator.shared.cancel(request) } }

    func resetPreview() {
        if let request { QLThumbnailGenerator.shared.cancel(request) }
        request = nil
        thumbnailKey = nil
        image = nil
    }

    func show(_ url: URL, details: FileDetails, scale: CGFloat) {
        let modified = details.modified?.timeIntervalSinceReferenceDate ?? 0
        let bytes = details.bytes ?? 0
        let key = "\(url.absoluteString)|\(scale)|\(modified)|\(bytes)" as NSString
        guard key != thumbnailKey else { return }
        resetPreview()
        thumbnailKey = key
        if let cached = Self.thumbnails.object(forKey: key) {
            image = cached
            return
        }
        image = NSWorkspace.shared.icon(forFile: url.path)
        guard details.isDirectory == false else { return }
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
                self.image = image
            }
        }
    }
}
