import AppKit
import Combine

/// A removed module or a deleted note that can still come back.
struct RemovedItem: Codable, Identifiable {
    struct ModuleNote: Codable {
        let note: ScratchpadNote
        let owner: UUID
        let ownerName: String
    }
    struct IslandNote: Codable, Equatable {
        let text: String
        let bold: Bool
    }

    var id = UUID()
    let removed: Date
    // One of these three is set.
    var module: DesktopModule?
    /// The other tabs in the removed module's stack.
    var stackmates: [UUID]?
    var moduleNote: ModuleNote?
    var islandNote: IslandNote?

    var title: String {
        if let module { return module.name }
        var note = moduleNote?.note ?? ScratchpadNote()
        if let islandNote { note.text = islandNote.text }
        return note.caption
    }

    var detail: String {
        let format = DateFormatter()
        format.dateStyle = .medium
        format.timeStyle = .short
        format.doesRelativeDateFormatting = true
        format.formattingContext = .middleOfSentence
        let when = format.string(from: removed)
        if let module { return (module.isCardOnly ? "Card module" : "Module") + ", removed " + when }
        if let moduleNote { return "Note from " + moduleNote.ownerName + ", deleted " + when }
        return "Island note, deleted " + when
    }
}

/// The last few removed modules and deleted notes. They stay on this Mac, apart from the layout and its backups.
@MainActor
final class RecentlyRemoved: ObservableObject {
    static let shared = RecentlyRemoved(file: ModuleStorage().file.deletingLastPathComponent()
        .appendingPathComponent("recently-removed.json"))
    static let limit = 10
    static let lifetime: TimeInterval = 30 * 86400
    /// How long an Undo notice stays on the desktop.
    static let noticeTime: TimeInterval = 12

    @Published private(set) var items: [RemovedItem]
    private let file: URL

    init(file: URL) {
        self.file = file
        items = (try? JSONDecoder().decode([RemovedItem].self, from: Data(contentsOf: file))) ?? []
    }

    func add(_ item: RemovedItem) {
        items = Array(([item] + items).prefix(Self.limit))
        prune(at: item.removed)
        save()
    }

    /// Takes an item off the list to put it back. Nil if it has already gone.
    func take(_ id: UUID) -> RemovedItem? {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return nil }
        let item = items.remove(at: index)
        save()
        return item
    }

    func clear() {
        items = []
        save()
    }

    /// Forgets what has expired, here and on disk.
    func prune(at now: Date = Date()) {
        let kept = items.filter { now.timeIntervalSince($0.removed) < Self.lifetime }
        guard kept.count != items.count else { return }
        items = kept
        save()
    }

    private func save() {
        do {
            if items.isEmpty {
                if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
                return
            }
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(items).write(to: file, options: .atomic)
        } catch { NSLog("Could not save recently removed items: %@", error.localizedDescription) }
    }
}

/// Says for a few seconds what just happened to a module, with a way to undo it.
@MainActor
final class UndoNotice {
    /// The removed item it can bring back, if any.
    let item: UUID?
    private let panel: NSPanel
    private let undo: () -> Void
    private let closed: () -> Void
    private var timer: Timer?

    /// Sits in the middle of `frame` at the module's level, so it never covers other apps.
    init(item: UUID? = nil, message text: String, maxWidth: CGFloat = 320, frame: CGRect, level: NSWindow.Level, behavior: NSWindow.CollectionBehavior,
         undo: @escaping () -> Void, closed: @escaping () -> Void) {
        self.item = item
        self.undo = undo
        self.closed = closed
        let width = min(max(frame.width - 32, 210), maxWidth)
        let place = CGRect(x: (frame.midX - width / 2).rounded(), y: (frame.midY - 22).rounded(), width: width, height: 44)
        panel = NSPanel(contentRect: place, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = level
        panel.collectionBehavior = behavior

        let message = NSTextField(labelWithString: text)
        message.font = .systemFont(ofSize: 13)
        message.lineBreakMode = .byTruncatingTail
        message.toolTip = message.stringValue
        message.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        message.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let button = NSButton(title: "Undo", target: self, action: #selector(bringBack))
        button.bezelStyle = .rounded
        button.bezelColor = .controlAccentColor
        button.setContentHuggingPriority(.required, for: .horizontal)
        let row = NoticeSurface(views: [message, button])
        row.distribution = .fill
        row.wantsLayer = true
        row.edgeInsets = NSEdgeInsets(top: 6, left: 13, bottom: 6, right: 9)
        panel.contentView = row
        panel.orderFrontRegardless()
        NSAccessibility.post(element: row, notification: .announcementRequested,
                             userInfo: [.announcement: message.stringValue + ". Undo is available.",
                                        .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        timer = Timer.scheduledTimer(withTimeInterval: RecentlyRemoved.noticeTime, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    @objc private func bringBack() {
        close()
        undo()
    }

    func close() {
        timer?.invalidate()
        timer = nil
        panel.close()
        closed()
    }
}

/// Follows light and dark mode while it is showing.
final class NoticeSurface: NSStackView {
    var cornerRadius: CGFloat = 10
    override var wantsUpdateLayer: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = cornerRadius
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }
}
