import SwiftUI

// Store displacement as a fraction of the available crop on each side.
// A wider card can then reuse the same position without exposing an edge.
struct PhotoCrop {
    let limit: CGSize

    init(image: CGSize, frame: CGSize) {
        guard image.width > 0, image.height > 0 else { limit = .zero; return }
        let scale = max(frame.width / image.width, frame.height / image.height)
        limit = CGSize(width: max(0, (image.width * scale - frame.width) / 2),
                       height: max(0, (image.height * scale - frame.height) / 2))
    }

    func position(from saved: CGSize, drag: CGSize) -> CGSize {
        func shift(_ value: CGFloat, _ delta: CGFloat, _ extent: CGFloat) -> CGFloat {
            extent > 0.001 ? min(1, max(-1, value + delta / extent)) : value
        }
        return CGSize(width: shift(saved.width, drag.width, limit.width),
                      height: shift(saved.height, drag.height, limit.height))
    }

    func offset(_ position: CGSize) -> CGSize {
        CGSize(width: position.width * limit.width, height: position.height * limit.height)
    }
}
