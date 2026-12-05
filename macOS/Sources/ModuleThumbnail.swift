import AppKit
import QuickLookThumbnailing

final class ModuleSurface: NSView {
    private var background = ModuleBackground()
    var onResize: ((CGSize) -> Void)?

    override func setFrameSize(_ newSize: NSSize) {
        if newSize != frame.size { onResize?(newSize) }
        super.setFrameSize(newSize)
    }

    func applyBackground(_ settings: ModuleBackground) {
        background = settings
        appearance = settings.color.flatMap { NSAppearance(named: $0.prefersLightText ? .darkAqua : .aqua) }
        needsDisplay = true
    }

    override var wantsUpdateLayer: Bool { true }
    override var isOpaque: Bool { false }

    override func updateLayer() {
        let fill = background.color?.appKitColor ?? .windowBackgroundColor
        layer?.backgroundColor = fill.withAlphaComponent(background.opacity).cgColor
        let border = NSColor.separatorColor
        layer?.borderColor = border.withAlphaComponent(border.alphaComponent * background.opacity).cgColor
        layer?.borderWidth = 0.5
        layer?.cornerRadius = 18
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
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
        view = NSView(frame: CGRect(origin: .zero, size: ModuleIconSize.standard.thumbnailSize))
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
        view.layer?.backgroundColor = isSelected
            ? NSColor.selectedContentBackgroundColor.withAlphaComponent(0.26).cgColor : nil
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
