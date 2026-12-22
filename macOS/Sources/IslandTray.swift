import AppKit
import ImageIO
import QuickLook
import QuickLookThumbnailing

extension Notification.Name {
    static let previewTraySelection = Notification.Name("PreviewTraySelection")
}
import UniformTypeIdentifiers
import SwiftUI

struct IslandTrayView: View {
    @Environment(\.islandAccent) private var islandAccent
    let files: [FileLink]
    @Environment(\.themeCraft) private var craft
    let horizontalInset: CGFloat
    let remove: (FileLink) -> Void
    let keepOpen: () -> Void
    @AppStorage("TrayGrid") private var grid = false
    @AppStorage("TrayPins") private var pins = ""
    @State private var selected = Set<UUID>()
    @State private var preview: URL?
    private var chosen: [URL] { files.filter { selected.contains($0.id) }.map(\.url) }
    private var ordered: [FileLink] {
        files.filter { pins.contains($0.id.uuidString) } + files.filter { !pins.contains($0.id.uuidString) }
    }

    private func pin(_ file: FileLink) {
        let key = file.id.uuidString
        pins = pins.contains(key) ? pins.replacingOccurrences(of: key, with: "") : pins + key
    }

    private func previewItem() {
        keepOpen()
        preview = chosen.first ?? ordered.first?.url
    }

    private var toolbar: some View {
        HStack {
            Picker("View", selection: $grid) {
                Image(systemName: "list.bullet").tag(false).accessibilityLabel("List")
                Image(systemName: "square.grid.2x2").tag(true).accessibilityLabel("Grid")
            }.pickerStyle(.segmented).labelsHidden().fixedSize()
            Text(selected.isEmpty ? "Select files, then drag an icon" : "\(chosen.count) selected").font(.caption).foregroundStyle(.secondary)
            Spacer()
            if !selected.isEmpty {
                Button("Deselect") { selected.removeAll() }
                ShareLink(items: chosen) { Label("Share", systemImage: "square.and.arrow.up") }
                Button("AirDrop") { NSSharingService(named: .sendViaAirDrop)?.perform(withItems: chosen) }
            }
            Button { previewItem() } label: { Label("Quick Look", systemImage: "eye") }
        }.controlSize(.small).padding(.horizontal, horizontalInset).padding(.top, 10)
    }
    @State private var exportError: String?

    var body: some View {
        Group {
            if files.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "tray").font(.title2)
                    Text("Drop files or folders here")
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 6) {
                    toolbar
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: grid ? 142 : 400))], spacing: 6) {
                            ForEach(ordered) { file in
                                row(for: file)
                                    .padding(6)
                                    .background(selected.contains(file.id) ? islandAccent.opacity(0.18) : .primary.opacity(0.04),
                                                in: RoundedRectangle(cornerRadius: 9))
                            }
                        }.padding(.horizontal, horizontalInset).padding(.bottom, 10)
                    }
                }
                .quickLookPreview($preview)
                .onReceive(NotificationCenter.default.publisher(for: .previewTraySelection)) { _ in previewItem() }
            }
        }
        .alert("Couldn’t export the tray item", isPresented: Binding(
            get: { exportError != nil }, set: { if !$0 { exportError = nil } }
        )) {
            Button("OK", role: .cancel) { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
    }

    private func row(for file: FileLink) -> some View {
        let url = file.url
        let type = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType
        let active = selected.contains(file.id)
        let pinned = pins.contains(file.id.uuidString)
        let layout = grid ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            IslandTrayDragIcon(url: url, urls: active ? chosen : [url], large: grid) {
                keepOpen()
                if active { selected.remove(file.id) } else { selected.insert(file.id) }
            }.frame(width: grid ? 96 : 24, height: grid ? 67 : 24).help(url.path)
            Button {
                keepOpen()
                if active { selected.remove(file.id) } else { selected.insert(file.id) }
            } label: {
                Label(url.lastPathComponent, systemImage: active ? "checkmark.circle.fill" : "circle")
                    .lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain).help(url.path).accessibilityAddTraits(active ? .isSelected : [])
            HStack(spacing: 9) {
            Button { pin(file) } label: {
                Image(systemName: pinned ? "pin.fill" : "pin").foregroundStyle(pinned ? islandAccent : Color.secondary)
            }.accessibilityLabel(pinned ? "Unpin" : "Pin")
            Menu {
                Button("Save Copy…") { export(url) }
                if type?.conforms(to: .image) == true {
                    Button("Export as PNG…") { export(url, as: .png) }
                    Button("Export as JPEG…") { export(url, as: .jpeg) }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .tint(craft?.ink ?? .primary)
            .fixedSize()
            .accessibilityLabel("Export \(url.lastPathComponent)")
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            } label: {
                Image(systemName: "arrow.up.forward.app")
            }
            .help("Show in Finder")
            .accessibilityLabel("Show \(url.lastPathComponent) in Finder")
            Button {
                selected.remove(file.id)
                if pinned { pin(file) }
                remove(file)
            } label: {
                Image(systemName: "xmark")
            }
            .help("Remove from Tray")
            .accessibilityLabel("Remove \(url.lastPathComponent) from Tray")
        }
        .buttonStyle(.borderless)
        }
    }

    private func export(_ source: URL, as type: UTType? = nil) {
        let panel = NSSavePanel()
        panel.title = type == nil ? "Save Copy" : "Export Image"
        panel.canCreateDirectories = true
        if let type {
            panel.allowedContentTypes = [type]
            panel.nameFieldStringValue = source.deletingPathExtension().lastPathComponent
                + "." + (type == .jpeg ? "jpg" : "png")
        } else {
            panel.nameFieldStringValue = source.lastPathComponent
        }
        NSApp.activate()
        panel.begin { response in
            guard response == .OK, let destination = panel.url else { return }
            let replaceExisting = FileManager.default.fileExists(atPath: destination.path)
            Task { @MainActor in
                do {
                    try await Task.detached(priority: .userInitiated) {
                        try TrayExport.write(source, to: destination, as: type, replaceExisting: replaceExisting)
                    }.value
                } catch {
                    exportError = error.localizedDescription
                }
            }
        }
    }

}

private struct IslandTrayDragIcon: NSViewRepresentable {
    let url: URL
    let urls: [URL]
    let large: Bool
    let click: () -> Void

    func makeNSView(context: Context) -> TrayDragView { TrayDragView() }

    func updateNSView(_ view: TrayDragView, context: Context) {
        view.urls = urls
        view.click = click
        guard url != view.url || large != view.large else { return }
        view.url = url
        view.large = large
        view.imageScaling = .scaleProportionallyUpOrDown
        view.image = NSWorkspace.shared.icon(forFile: url.path)
        if large {
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 96, height: 67),
                                                       scale: 2, representationTypes: .thumbnail)
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak view] result, _ in
                DispatchQueue.main.async {
                    if let view, view.url == url, view.large, let result { view.image = result.nsImage }
                }
            }
        }
        view.toolTip = "Drag to copy \(url.lastPathComponent)"
    }
}

private final class TrayDragView: NSImageView, NSDraggingSource {
    var url: URL?
    var urls: [URL] = []
    var large = false
    var click: (() -> Void)?
    private var dragging = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) { dragging = false }
    override func mouseUp(with event: NSEvent) { if !dragging { click?() } }

    override func mouseDragged(with event: NSEvent) {
        guard let url, let image, FileManager.default.fileExists(atPath: url.path) else { return }
        let items = urls.filter { FileManager.default.fileExists(atPath: $0.path) }.map { source in
            let item = NSDraggingItem(pasteboardWriter: source as NSURL)
            item.setDraggingFrame(bounds, contents: source == url ? image : NSWorkspace.shared.icon(forFile: source.path))
            return item
        }
        guard !items.isEmpty else { return }
        dragging = true
        beginDraggingSession(with: items, event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext)
        -> NSDragOperation { .copy }
}


enum TrayExport {
    static func write(_ source: URL, to destination: URL, as type: UTType?, replaceExisting: Bool) throws {
        let manager = FileManager.default
        let original = source.standardizedFileURL.resolvingSymlinksInPath()
        let target = destination.standardizedFileURL.resolvingSymlinksInPath()
        guard original != target, !target.pathComponents.starts(with: original.pathComponents) else {
            throw CocoaError(.fileWriteFileExists)
        }

        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".DesktopModules-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: temporary, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: temporary) }
        let staged = temporary.appendingPathComponent(destination.lastPathComponent)
        if let type {
            guard let input = CGImageSourceCreateWithURL(source as CFURL, nil),
                  CGImageSourceGetCount(input) > 0,
                  let output = CGImageDestinationCreateWithURL(staged as CFURL, type.identifier as CFString, 1, nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            CGImageDestinationAddImageFromSource(output, input, 0, nil)
            guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
        } else {
            try manager.copyItem(at: source, to: staged)
        }
        if replaceExisting && manager.fileExists(atPath: destination.path) {
            try staged.withUnsafeFileSystemRepresentation { source in
                try destination.withUnsafeFileSystemRepresentation { target in
                    guard let source, let target else { throw CocoaError(.fileWriteInvalidFileName) }
                    guard rename(source, target) == 0 else {
                        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
                    }
                }
            }
        } else {
            try manager.moveItem(at: staged, to: destination)
        }
    }
}
