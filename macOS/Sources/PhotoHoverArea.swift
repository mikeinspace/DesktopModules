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
        /// Whether the pointer is over the photo. The self-test supplies its own answer.
        lazy var pointerInside: () -> Bool = { [weak self] in self?.containsPointer == true }
        private(set) var inside = false
        private var watch: Timer?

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
        override func mouseEntered(with event: NSEvent) { refresh() }
        override func mouseExited(with event: NSEvent) { refresh(exited: true) }
        override func mouseMoved(with event: NSEvent) { refresh() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window == nil else { return }
            stopWatching()
            guard inside else { return }
            inside = false
            // Not during the view update that removes this view. The pointer may be back by then.
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.inside else { return }
                self.changed?(false)
            }
        }

        private var containsPointer: Bool {
            guard let window, window.isVisible else { return false }
            return visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        }

        /// macOS can report that the pointer left when it only moved onto a button over the photo.
        /// Hiding the controls then would put it back on the photo and show them again, without end.
        func refresh(exited: Bool = false) {
            let now = pointerInside()
            if !now { stopWatching() } else if exited { startWatching() }
            guard now != inside else { return }
            inside = now
            changed?(now)
        }

        /// A second exit may not follow a false one, so check until the pointer really leaves.
        private func startWatching() {
            guard watch == nil else { return }
            let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                self.refresh()
            }
            RunLoop.main.add(timer, forMode: .common)
            watch = timer
        }

        private func stopWatching() {
            watch?.invalidate()
            watch = nil
        }
    }
}
