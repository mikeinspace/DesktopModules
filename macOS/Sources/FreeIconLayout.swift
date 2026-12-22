import AppKit

final class FreeIconLayout: NSCollectionViewLayout {
    var itemSize = ModuleIconSize.standard.thumbnailSize
    var positions: [CGPoint?] = []
    /// Icons past the right edge take free slots until there's room again, instead of stacking up at the edge.
    var movesOverflow = false
    private var attributes: [NSCollectionViewLayoutAttributes] = []
    private var extent = CGSize.zero

    override func prepare() {
        super.prepare()
        guard let grid = collectionView else { return }
        let viewport = grid.enclosingScrollView?.contentView.bounds.size ?? grid.bounds.size
        let width = max(1, viewport.width)
        let padding: CGFloat = 4
        let strideX = itemSize.width + padding
        let strideY = itemSize.height + padding
        let columns = max(1, Int((width - padding) / strideX))
        let size = CGSize(width: min(itemSize.width, max(1, width - 2 * padding)), height: itemSize.height)
        let lastX = max(padding, width - size.width - padding)
        // A scroll bar can take a little width. That only nudges icons at the edge.
        let overflowX = lastX + NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        let count = grid.numberOfSections == 0 ? 0 : grid.numberOfItems(inSection: 0)
        var frames = (0..<count).map { item -> CGRect? in
            guard positions.indices.contains(item), let point = positions[item],
                  !movesOverflow || point.x <= overflowX else { return nil }
            return CGRect(origin: CGPoint(x: min(max(point.x, padding), lastX), y: max(padding, point.y)), size: size)
        }
        let placed = frames.compactMap { $0 }
        var nextSlot = 0
        for item in frames.indices where frames[item] == nil {
            var frame: CGRect
            repeat {
                frame = CGRect(origin: CGPoint(x: padding + CGFloat(nextSlot % columns) * strideX,
                                               y: padding + CGFloat(nextSlot / columns) * strideY), size: size)
                nextSlot += 1
            } while placed.contains(where: { $0.intersects(frame) })
            frames[item] = frame
        }
        attributes = frames.enumerated().map { item, frame in
            let attr = NSCollectionViewLayoutAttributes(forItemWith: IndexPath(item: item, section: 0))
            attr.frame = frame ?? .zero
            attr.zIndex = item
            return attr
        }
        extent = CGSize(width: width, height: max(viewport.height, (attributes.map { $0.frame.maxY }.max() ?? 0) + padding))
    }

    override var collectionViewContentSize: NSSize { extent }

    override func layoutAttributesForElements(in rect: NSRect) -> [NSCollectionViewLayoutAttributes] {
        attributes.filter { $0.frame.intersects(rect) }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> NSCollectionViewLayoutAttributes? {
        indexPath.section == 0 && attributes.indices.contains(indexPath.item) ? attributes[indexPath.item] : nil
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: NSRect) -> Bool {
        newBounds.width != extent.width
    }
}
