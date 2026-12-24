import AppKit
import SwiftUI

private final class FinderPanel: NSPanel {
    var onOpen: (() -> Void)?
    override var canBecomeKey: Bool { true }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Return and the keypad's Enter.
        if event.modifierFlags.intersection([.control, .shift, .command, .option]) == .command, [36, 76].contains(event.keyCode) {
            if !event.isARepeat { onOpen?() }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// The Find a File bar. It takes the keyboard without bringing the rest of the app forward.
@MainActor
final class FileFinder: NSObject, ObservableObject, NSWindowDelegate, NSTextFieldDelegate {
    enum Action { case show, open }

    static let size = CGSize(width: 620, height: 362)
    @Published private(set) var results: [ModuleSearch.Result] = []
    @Published private(set) var selection = 0
    @Published private(set) var searching = false
    private(set) var query = ""
    let field = NSTextField()
    private let show: (ModuleSearch.Result) -> Void
    private let open: (ModuleSearch.Result) -> Void
    private var sources: [ModuleSearch.Source] = []
    private let queue = OperationQueue()
    private var search: BlockOperation?
    /// A key pressed before its results arrive acts on them, not on the list it replaces.
    private var waiting: Action?
    private var panel: FinderPanel?

    init(show: @escaping (ModuleSearch.Result) -> Void, open: @escaping (ModuleSearch.Result) -> Void) {
        self.show = show
        self.open = open
        super.init()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInitiated
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 21)
        field.textColor = .white
        field.cell?.isScrollable = true
        field.cell?.usesSingleLineMode = true
        field.placeholderAttributedString = NSAttributedString(string: "File or folder name", attributes: [
            .font: NSFont.systemFont(ofSize: 21), .foregroundColor: NSColor.white.withAlphaComponent(0.6)])
        field.setAccessibilityLabel("File or folder name")
        field.delegate = self
    }

    var isShown: Bool { panel?.isVisible == true }

    var status: String {
        if searching { return "Searching…" }
        if results.count == ModuleSearch.limit { return "First \(results.count) matches" }
        return results.count == 1 ? "1 match" : "\(results.count) matches"
    }

    func present(_ sources: [ModuleSearch.Source]) {
        begin(sources)
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let pointer = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main {
            let area = screen.visibleFrame
            panel.setFrameOrigin(CGPoint(x: (area.midX - Self.size.width / 2).rounded(),
                                         y: (area.maxY - Self.size.height - area.height * 0.14).rounded()))
        }
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.makeFirstResponder(field)
    }

    func close() {
        search?.cancel()
        search = nil
        searching = false
        waiting = nil
        panel?.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) { if isShown { close() } }

    private func begin(_ sources: [ModuleSearch.Source]) {
        self.sources = sources
        results = []
        field.stringValue = ""
        update()
    }

    private func makePanel() -> FinderPanel {
        let panel = FinderPanel(contentRect: CGRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        panel.title = "Find a File"
        panel.delegate = self
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.onOpen = { [weak self] in self?.act(.open) }
        panel.contentView = NSHostingView(rootView: FileFinderView(finder: self))
        // The field joins the bar when it is laid out. Until then it can't take the keyboard.
        panel.contentView?.layoutSubtreeIfNeeded()
        return panel
    }

    // MARK: Typing and keys

    func controlTextDidChange(_ notification: Notification) { update() }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(NSResponder.moveUp(_:)): move(by: -1)
        case #selector(NSResponder.moveDown(_:)): move(by: 1)
        case #selector(NSResponder.scrollPageUp(_:)), #selector(NSResponder.pageUp(_:)): move(by: -7)
        case #selector(NSResponder.scrollPageDown(_:)), #selector(NSResponder.pageDown(_:)): move(by: 7)
        case #selector(NSResponder.insertNewline(_:)): act(.show)
        case #selector(NSResponder.cancelOperation(_:)): close()
        case #selector(NSResponder.insertTab(_:)), #selector(NSResponder.insertBacktab(_:)): break
        default: return false
        }
        return true
    }

    private func move(by step: Int) {
        guard !results.isEmpty else { return }
        selection = min(max(selection + step, 0), results.count - 1)
        let result = results[selection]
        NSAccessibility.post(element: panel ?? field, notification: .announcementRequested, userInfo: [
            .announcement: "\(result.url.lastPathComponent), \(result.place)",
            .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    func click(_ index: Int, count: Int) {
        guard results.indices.contains(index) else { return }
        selection = index
        if count == 2 { act(.show) }
    }

    func act(_ action: Action) {
        if searching { waiting = action; return }
        guard results.indices.contains(selection) else { return }
        let result = results[selection]
        close()
        switch action {
        case .show: show(result)
        case .open: open(result)
        }
    }

    // MARK: Searching

    private func update() {
        search?.cancel()
        waiting = nil
        searching = true
        query = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = query
        let sources = sources
        let job = BlockOperation()
        job.addExecutionBlock { [weak self, weak job] in
            guard let job else { return }
            let found = ModuleSearch.find(in: sources, matching: query) { job.isCancelled }
            DispatchQueue.main.async { [weak self, weak job] in
                guard let self, let job, self.search === job, !job.isCancelled else { return }
                self.finish(found)
            }
        }
        search = job
        queue.addOperation(job)
    }

    private func finish(_ found: [ModuleSearch.Result]) {
        search = nil
        results = found
        selection = 0
        searching = false
        if let action = waiting {
            waiting = nil
            act(action)
        }
    }

    /// Drives the real search and key handling with temporary files, without showing the bar.
    static func check() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("finder-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["Cloud.png", "Cloudbreak.jpg", "Rain cloud.svg", "Notes.txt"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        var shown: [String] = []
        var opened: [String] = []
        let finder = FileFinder(show: { shown.append($0.url.lastPathComponent) }, open: { opened.append($0.url.lastPathComponent) })
        func press(_ command: Selector) { precondition(finder.control(finder.field, textView: NSTextView(), doCommandBy: command)) }
        func settle() {
            let deadline = Date().addingTimeInterval(5)
            while finder.searching, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
            precondition(!finder.searching)
        }
        // The field can take the keyboard the first time the bar opens.
        let bar = finder.makePanel()
        precondition(finder.field.window === bar && bar.makeFirstResponder(finder.field))
        finder.begin([.init(moduleID: UUID(), module: "Weather", folder: folder, shortcuts: [])])
        settle()
        precondition(finder.results.count == 4 && finder.status == "4 matches")
        finder.field.stringValue = " cloud "
        finder.update()
        settle()
        precondition(finder.results.map(\.url.lastPathComponent) == ["Cloud.png", "Cloudbreak.jpg", "Rain cloud.svg"])
        press(#selector(NSResponder.moveUp(_:)))
        precondition(finder.selection == 0)
        for _ in 0..<5 { press(#selector(NSResponder.moveDown(_:))) }
        precondition(finder.selection == 2)
        press(#selector(NSResponder.insertNewline(_:)))
        precondition(shown == ["Rain cloud.svg"])
        finder.field.stringValue = "notes"
        finder.update()
        finder.act(.open)
        precondition(opened.isEmpty)
        settle()
        precondition(opened == ["Notes.txt"])
        finder.field.stringValue = "nothing"
        finder.update()
        settle()
        finder.act(.show)
        precondition(finder.results.isEmpty && shown.count == 1)
    }
}

private struct FinderField: NSViewRepresentable {
    let field: NSTextField
    func makeNSView(context: Context) -> NSTextField { field }
    func updateNSView(_ view: NSTextField, context: Context) {}
}

/// Reads the icon away from the main thread, since the file may be on a slow drive.
private struct FinderIcon: View {
    let url: URL
    @State private var icon: NSImage?

    var body: some View {
        Group {
            if let icon { Image(nsImage: icon).resizable().interpolation(.high) } else { Color.clear }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
        .task(id: url) {
            let path = url.path
            icon = await Task.detached { NSWorkspace.shared.icon(forFile: path) }.value
        }
    }
}

/// Gives its content the width it asks for, up to a limit.
private struct CappedWidth: Layout {
    let limit: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = min(proposal.width ?? limit, limit)
        return subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: proposal.height)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct FileFinderView: View {
    @ObservedObject var finder: FileFinder
    private static let soft = Color(red: 0.84, green: 0.83, blue: 0.89)
    private static let fill = Color(red: 0x23 / 255.0, green: 0x21 / 255.0, blue: 0x3c / 255.0)
    private static let selected = Color(red: 0x5f / 255.0, green: 0x56 / 255.0, blue: 0xa8 / 255.0)
    private static let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)

    var body: some View {
        VStack(spacing: 0) {
            header
            Color.white.opacity(0.16).frame(height: 1)
            list.frame(height: 261)
            footer
        }
        .frame(width: FileFinder.size.width, height: FileFinder.size.height)
        .foregroundStyle(.white)
        .background(Self.fill)
        .clipShape(Self.shape)
        .overlay { Self.shape.strokeBorder(Color.white.opacity(0.2), lineWidth: 1) }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").font(.system(size: 19, weight: .medium)).foregroundStyle(Self.soft)
                .accessibilityHidden(true)
            FinderField(field: finder.field).frame(height: 27)
        }
        .padding(.horizontal, 19)
        .frame(height: 59)
    }

    private var list: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(finder.results.indices, id: \.self) { index in row(index) }
                }
                .padding(.horizontal, 8)
            }
            // Outside the scroll view, so it shows exactly seven rows and never part of one.
            .padding(.vertical, 8)
            .overlay(alignment: .topLeading) { empty }
            .onChange(of: finder.selection) { _, selection in reader.scrollTo(selection) }
            .onChange(of: finder.searching) { _, searching in
                if !searching, !finder.results.isEmpty { reader.scrollTo(0) }
            }
        }
    }

    @ViewBuilder private var empty: some View {
        if finder.results.isEmpty, !finder.searching {
            Text("No matching files in your modules").font(.system(size: 13)).foregroundStyle(Self.soft).padding(19)
        }
    }

    @ViewBuilder private func row(_ index: Int) -> some View {
        if finder.results.indices.contains(index) {
            let result = finder.results[index]
            let isSelected = index == finder.selection
            HStack(spacing: 10) {
                FinderIcon(url: result.url)
                Text(highlighted(result.url.lastPathComponent)).font(.system(size: 13.5)).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 12)
                CappedWidth(limit: 250) { place(result, isSelected: isSelected) }.layoutPriority(1)
            }
            .padding(.horizontal, 11)
            .frame(height: 35)
            .background(isSelected ? Self.selected : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { finder.click(index, count: NSApp.currentEvent?.clickCount ?? 1) }
            .help(result.url.path)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { finder.click(index, count: 2) }
        }
    }

    private func place(_ result: ModuleSearch.Result, isSelected: Bool) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2.5).fill(Color(nsColor: result.tint))
                .overlay { RoundedRectangle(cornerRadius: 2.5).strokeBorder(Color.white.opacity(isSelected ? 0.9 : 0.35), lineWidth: isSelected ? 1 : 0.5) }
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(result.place).font(.system(size: 12)).lineLimit(1).truncationMode(.middle)
                .foregroundStyle(isSelected ? Color.white : Self.soft)
        }
    }

    private func highlighted(_ name: String) -> AttributedString {
        var text = AttributedString(name)
        if !finder.query.isEmpty, let match = text.range(of: finder.query, options: [.caseInsensitive, .diacriticInsensitive]) {
            text[match].font = .system(size: 13.5, weight: .bold)
        }
        return text
    }

    private var footer: some View {
        HStack(spacing: 17) {
            Text(finder.status).foregroundStyle(Self.soft)
            Spacer()
            action("Show in Module", key: "↩", weight: .semibold) { finder.act(.show) }
            action("Open", key: "⌘↩", weight: .regular) { finder.act(.open) }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 19)
        .frame(height: 41)
        .background(Color.black.opacity(0.24))
    }

    private func action(_ title: String, key: String, weight: Font.Weight, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: 7) {
                Text(title).fontWeight(weight)
                Text(key).font(.system(size: 11)).baselineOffset(-1).fixedSize().padding(.horizontal, 5).frame(minWidth: 18, minHeight: 18)
                    .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))
                    .accessibilityHidden(true)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(finder.results.isEmpty)
    }
}
