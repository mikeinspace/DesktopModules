import SwiftUI

// The Island can remain non-key while the user works in another app.
struct PhotoHoverArea: NSViewRepresentable {
    @Binding var inside: Bool

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.changed = { inside = $0 }
        return view
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.changed = { inside = $0 }
    }

    final class TrackingView: NSView {
        var changed: ((Bool) -> Void)?

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if trackingAreas.isEmpty {
                addTrackingArea(NSTrackingArea(rect: .zero,
                    options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                    owner: self))
            }
        }

        // Keep clicks, right-clicks and drags on the SwiftUI photo and its buttons.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func mouseEntered(with event: NSEvent) { changed?(true) }
        override func mouseExited(with event: NSEvent) { changed?(false) }
        override func mouseMoved(with event: NSEvent) { changed?(true) }
    }
}
