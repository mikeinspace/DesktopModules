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

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.control, .shift, .command, .option])
        if event.type == .keyDown, event.keyCode == 48, flags == .control || flags == [.control, .shift],
           onCycleStack?(flags.contains(.shift) ? -1 : 1) == true { return }
        if event.type == .keyDown || event.type == .leftMouseDown, onCardEvent?(event) == true { return }
        // Esc first cancels unfinished input-method text, as it does in any text view.
        if event.type == .keyDown, event.keyCode == 53, flags.isEmpty,
           (firstResponder as? NSTextView)?.hasMarkedText() != true, onEscape?() == true { return }
        super.sendEvent(event)
    }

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
