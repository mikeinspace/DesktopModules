import SwiftUI

/// Follows the pointer across a whole window for a view inside an enlarged card. macOS can keep sending a view's own
/// pointer events only where the card would be at its usual size, so the view must check each position itself.
@MainActor
final class WindowPointerTracking {
    private(set) var area: NSTrackingArea?
    private weak var tracked: NSView?

    /// Sends the pointer events of the owner's window to the owner. Safe to call again whenever the window may have changed.
    func follow(_ owner: NSView) {
        let content: NSView? = owner.window?.contentView
        guard content !== tracked || area == nil else { return }
        stop()
        guard let content else { return }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                                  owner: owner)
        content.addTrackingArea(area)
        self.area = area
        tracked = content
    }

    func stop() {
        if let area { tracked?.removeTrackingArea(area) }
        area = nil
        tracked = nil
    }
}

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
        private var visibility: NSKeyValueObservation?
        private let windowTracking = WindowPointerTracking()

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            windowTracking.follow(self)
            if trackingAreas.isEmpty {
                addTrackingArea(NSTrackingArea(rect: .zero,
                    options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                    owner: self))
            }
        }

        // Keep clicks, right-clicks and drags on the SwiftUI photo and its buttons.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func mouseEntered(with event: NSEvent) { refresh() }
        override func mouseExited(with event: NSEvent) { refresh() }
        override func mouseMoved(with event: NSEvent) { refresh() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            windowTracking.follow(self)
            // Hiding the window reports no exit, so its controls would still show when it returns.
            visibility = window?.observe(\.isVisible) { [weak self] window, _ in
                MainActor.assumeIsolated { if !window.isVisible { self?.leave() } }
            }
            if window == nil { leave() }
        }

        /// The photo went away from under the pointer.
        private func leave() {
            stopWatching()
            guard inside else { return }
            inside = false
            // Not during the update that removes or hides this view. The pointer may be back by then.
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
        func refresh() {
            let now = pointerInside()
            if now { startWatching() } else { stopWatching() }
            guard now != inside else { return }
            inside = now
            changed?(now)
        }

        /// A second exit may not follow a false one, and scrolling an enlarged card away from a still pointer may send none,
        /// so check until the pointer really leaves.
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

        /// Whether pointer events from the whole window reach this view.
        var followsWindow: Bool {
            guard let area = windowTracking.area, let content = window?.contentView else { return false }
            return area.owner === self && content.trackingAreas.contains(area)
        }

        /// Hides a window under a pointer that never reports leaving, then shows it again.
        static func checkHiddenWindow() {
            let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 40, height: 40), styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.alphaValue = 0
            let view = TrackingView(frame: CGRect(x: 0, y: 0, width: 40, height: 40))
            var changes: [Bool] = []
            view.pointerInside = { true }
            view.changed = { changes.append($0) }
            panel.contentView?.addSubview(view)
            panel.orderFrontRegardless()
            view.refresh()
            precondition(changes == [true])
            panel.orderOut(nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            precondition(!view.inside && changes == [true, false])
            panel.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            precondition(!view.inside && changes == [true, false])
            panel.close()
        }
    }
}
