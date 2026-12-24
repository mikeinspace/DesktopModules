import AppKit
import Quartz

func isQuickLookKey(_ event: NSEvent) -> Bool {
    event.type == .keyDown
        && event.charactersIgnoringModifiers == " "
        && event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty
}

final class DesktopPanel: NSPanel, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    private var previewURL: URL?
    var onCycleStack: ((Int) -> Bool)?
    var onCardEvent: ((NSEvent) -> Bool)?
    var onToggleFullScreen: (() -> Void)?
    var onEscape: (() -> Bool)?
    /// Tab shows focus outlines and a click hides them again.
    var onKeyboardNavigation: ((Bool) -> Void)?
    /// The focus moved from the cards or files to one of the panel's own buttons.
    var onButtonFocus: (() -> Void)?
    var keyboardNavigating = false {
        didSet { if oldValue != keyboardNavigating { onKeyboardNavigation?(keyboardNavigating) } }
    }

    override var canBecomeKey: Bool { !KeyboardReturn.isUnderway }
    override var canBecomeMain: Bool { false }

    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        let accepted = super.makeFirstResponder(responder)
        if accepted, keyboardNavigating, responder is KeyStopButton { onButtonFocus?() }
        return accepted
    }

    override func sendEvent(_ event: NSEvent) {
        let flags = event.heldModifiers
        if event.type == .keyDown, event.keyCode == 48, flags == .control || flags == [.control, .shift],
           onCycleStack?(flags.contains(.shift) ? -1 : 1) == true { return }
        if event.type == .keyDown || event.type == .leftMouseDown, onCardEvent?(event) == true { return }
        // Esc first cancels unfinished input-method text, as it does in any text view.
        if event.type == .keyDown, event.keyCode == 53, flags.isEmpty,
           (firstResponder as? NSTextView)?.hasMarkedText() != true, onEscape?() == true { return }
        if [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) { keyboardNavigating = false }
        if event.type == .keyDown, event.keyCode == KeyCode.tab, !keyboardNavigating,
           flags.isEmpty || flags == .shift, (firstResponder as? NSTextView)?.isFieldEditor != false {
            keyboardNavigating = true
            // Cards add their Tab stops on the next pass, so let them appear before the focus moves.
            DispatchQueue.main.async { [weak self] in self?.deliver(event) }
            return
        }
        super.sendEvent(event)
    }

    private func deliver(_ event: NSEvent) { super.sendEvent(event) }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection([.control, .shift, .command, .option]) == [.control, .command],
           event.charactersIgnoringModifiers?.lowercased() == "f", let onToggleFullScreen {
            if !event.isARepeat { onToggleFullScreen() }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// The system's own pace grows with distance, which is too slow for a whole display.
    override func animationResizeTime(_ newFrame: NSRect) -> TimeInterval { 0.24 }

    func toggleQuickLook(for url: URL) {
        guard let preview = QLPreviewPanel.shared() else { return }
        if preview.isVisible, preview.currentController as? DesktopPanel === self, previewURL == url {
            preview.close()
            return
        }

        previewURL = url
        NSApp.activate()
        makeKey()
        preview.updateController()
        if preview.currentController as? DesktopPanel === self { preview.reloadData() }
        preview.makeKeyAndOrderFront(nil)
    }

    func dismissQuickLook() {
        if QLPreviewPanel.sharedPreviewPanelExists(), let preview = QLPreviewPanel.shared(),
           preview.currentController as? DesktopPanel === self {
            preview.close()
            previewURL = nil
            preview.updateController()
        }
        previewURL = nil
    }

    override func close() {
        dismissQuickLook()
        super.close()
    }

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { previewURL != nil }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = self
        panel.delegate = self
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        panel.dataSource = nil
        panel.delegate = nil
        previewURL = nil
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { previewURL == nil ? 0 : 1 }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        guard index == 0, let previewURL else { return nil }
        return previewURL as NSURL
    }

    func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        guard let event, isQuickLookKey(event) else { return false }
        if !event.isARepeat { panel.close() }
        return true
    }
}
