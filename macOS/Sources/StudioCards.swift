import ImageIO
import SwiftUI
import UniformTypeIdentifiers

extension Notification.Name {
    static let studioCapture = Notification.Name("StudioCapture")
    static let studioCapturing = Notification.Name("StudioCapturing")
}

private struct StationeryInk: ViewModifier {
    @Environment(\.macAccent) private var macAccent
    let module: IslandDashboardModule

    @ViewBuilder func body(content: Content) -> some View {
        if macAccent == nil && CardArtwork.stationery(module) {
            content.environment(\.colorScheme, .light)
                .foregroundStyle(CardArtwork.color(0x302531))
                .tint(CardArtwork.color(module == .reminders ? 0x62329a : 0xa22a21))
        } else {
            content
        }
    }
}

struct UtilityCard: View {
    let module: IslandDashboardModule
    let now: Date
    let keepOpen: () -> Void
    let interaction: (Bool) -> Void
    var body: some View {
        Group {
            switch module {
            case .calendar, .reminders: AgendaCard(tasks: module == .reminders, now: now, keepOpen: keepOpen)
            case .internet: InternetCard()
            case .monitor: MetricsCard()
            case .launch, .downloads: FileShelf(module: module, now: now, keepOpen: keepOpen, interaction: interaction)
            case .stocks: StockCard(keepOpen: keepOpen)
            case .convert: ConverterCard(keepOpen: keepOpen)
            case .capture: CaptureCard()
            case .packages, .habits: TrackerCard(packages: module == .packages, now: now, keepOpen: keepOpen)
            default: EmptyView()
            }
        }
        .modifier(StationeryInk(module: module))
        .font(.system(size: 12, design: .rounded)).controlSize(.small)
        .padding(.horizontal, module == .reminders ? 0 : 10).padding(.bottom, module == .reminders ? 10 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

enum SlideshowStep {
    case wait, start, advance
    static let interval: TimeInterval = 20

    static func at(_ time: TimeInterval, deadline: TimeInterval, active: Bool) -> Self {
        guard active else { return .wait }
        // Allow one timer tick of skew between the dashboard and a manual advance.
        guard deadline > 0, deadline <= time + interval + 1 else { return .start }
        return time >= deadline ? .advance : .wait
    }
}

struct FileShelf: View {
    let module: IslandDashboardModule
    let now: Date
    let keepOpen: () -> Void
    let interaction: (Bool) -> Void
    var photoHovered = false
    @AppStorage("ShelfLaunch") private var launch = Data()
    @AppStorage("ShelfPhotos") private var photos = Data()
    @State private var downloads: [URL] = []
    private struct Slide {
        let photo: FileLink
        let image: NSImage
    }
    @State private var slide: Slide?
    @State private var outgoing: Slide?
    @State private var opacity = 1.0
    @AppStorage("ShelfPhotoPaused") private var paused = false
    @AppStorage("ShelfPhotoDeadline") private var photoDeadline = 0.0
    @AppStorage("ShelfPhotoSelection") private var selection = ""
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var issue = ""
    private var links: [FileLink] {
        (try? JSONDecoder().decode([FileLink].self, from: module == .launch ? launch : photos)) ?? []
    }
    private func save(_ values: [FileLink]) {
        guard let data = try? JSONEncoder().encode(values) else { return }
        if module == .launch { launch = data } else { photos = data }
    }
    private func add() {
        keepOpen()
        NSApp.activate()
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = module == .launch
        if module == .photos { panel.allowedContentTypes = [.image] }
        guard panel.runModal() == .OK else { return }
        let existing = links
        if module == .photos { restartSlideshow() }
        save(
            existing
                + panel.urls.filter { url in !existing.contains(where: { $0.url == url }) }.map {
                    FileLink(url: $0)
                })
    }
    @AppStorage("ShelfPhotoPositions") private var positions = Data()
    @GestureState private var photoDrag: CGSize?
    @State private var loadingPhoto = false
    @Environment(\.macAccent) private var macAccent
    @Environment(\.cardExtraHeight) private var extra
    private var downloadInk: Color {
        if macAccent != nil { return .primary }
        return darkDownloads ? .white : CardArtwork.color(0x123d6a)
    }

    private var downloadPaper: Color {
        if macAccent != nil { return .primary.opacity(0.06) }
        return darkDownloads ? .black.opacity(0.22) : CardArtwork.color(0xf5fbff)
    }

    private var darkDownloads: Bool { CardLayout.override(.downloads) != nil }

    private func open(_ url: URL) {
        if !NSWorkspace.shared.open(url) {
            let alert = NSAlert()
            alert.messageText = "Couldn’t open " + url.lastPathComponent
            alert.runModal()
        }
    }

    var body: some View {
        Group {
            switch module {
            case .downloads: downloadList
            case .photos: photoFrame
            default: launcher
            }
        }.buttonStyle(.card)
    }

    private func downloadIcon(_ file: URL) -> some View {
        let type = UTType(filenameExtension: file.pathExtension) ?? .data
        let icon: (String, UInt32)
        if file.hasDirectoryPath { icon = ("folder.fill", 0x257dc9) }
        else if type.conforms(to: .image) { icon = ("photo.fill", 0x237f67) }
        else if type.conforms(to: .pdf) { icon = ("doc.richtext.fill", 0xbc4047) }
        else if type.conforms(to: .archive) { icon = ("archivebox.fill", 0xb06c22) }
        else if type.conforms(to: .audio) { icon = ("music.note", 0x99458c) }
        else if type.conforms(to: .movie) { icon = ("film.fill", 0x7549a9) }
        else { icon = ("doc.text.fill", 0x396daa) }
        return Image(systemName: icon.0).font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white).frame(width: 17, height: 17)
            .background(CardArtwork.color(icon.1), in: RoundedRectangle(cornerRadius: 4))
            .accessibilityHidden(true)
    }

    private var downloadList: some View {
        VStack(spacing: 0) {
            if downloads.isEmpty {
                Button { open(.downloadsDirectory) } label: {
                    VStack(spacing: 5) {
                        Image(systemName: "arrow.down.circle.fill").font(.system(size: 26))
                        Text(issue.isEmpty ? "Open Downloads" : issue)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                }
            } else {
                ForEach(downloads, id: \.self) { file in
                    HStack(spacing: 4) {
                        Button { open(file) } label: {
                            HStack(spacing: 5) {
                                downloadIcon(file)
                                Text(file.lastPathComponent).font(.system(size: 11, weight: .medium))
                                    .lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 0)
                            }.contentShape(Rectangle())
                        }.help(file.path)
                        Button { NSWorkspace.shared.activateFileViewerSelecting([file]) } label: {
                            Image(systemName: "magnifyingglass").font(.system(size: 11, weight: .semibold))
                                .frame(width: 20, height: 22).contentShape(Rectangle())
                        }.help("Show in Finder").accessibilityLabel("Show in Finder")
                    }
                    .frame(height: 23)
                    .overlay(alignment: .bottom) {
                        if file != downloads.last { Rectangle().fill(.primary.opacity(0.12)).frame(height: 1) }
                    }
                }
            }
        }
        .padding(.horizontal, 7).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(downloadInk)
        .background(downloadPaper,
                    in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
        .contextMenu { Button("Open Downloads") { open(.downloadsDirectory) } }
        .task(id: Int(now.timeIntervalSince1970) / 10) {
            do {
                let fresh = try await Task.detached(priority: .utility) { () throws -> [URL] in
                    let urls = try FileManager.default.contentsOfDirectory(
                        at: .downloadsDirectory, includingPropertiesForKeys: [.contentModificationDateKey],
                        options: .skipsHiddenFiles)
                    return urls.filter { !["download", "crdownload", "part"].contains($0.pathExtension) }
                        .map {
                            (
                                $0,
                                (try? $0.resourceValues(forKeys: [.contentModificationDateKey])
                                    .contentModificationDate) ?? .distantPast
                            )
                        }
                        .sorted { $0.1 > $1.1 }.prefix(4).map(\.0)
                }.value
                guard !Task.isCancelled else { return }
                downloads = fresh
                issue = ""
            } catch { downloads = []; issue = "Allow Downloads access in Privacy & Security." }
        }
    }

    private var photoPositions: [String: CGSize] {
        (try? JSONDecoder().decode([String: CGSize].self, from: positions)) ?? [:]
    }

    private func setPosition(_ position: CGSize?, for photo: FileLink) {
        var saved = photoPositions
        saved[photo.id.uuidString] = position
        if let data = try? JSONEncoder().encode(saved) { positions = data }
    }

    private func framedPhoto(_ item: Slide, interactive: Bool) -> some View {
        let photo = item.photo
        let image = item.image
        let saved = photoPositions[photo.id.uuidString] ?? .zero
        return GeometryReader { proxy in
            let crop = PhotoCrop(image: image.size, frame: proxy.size)
            Image(nsImage: image).resizable().scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .offset(crop.offset(interactive ? photoDrag ?? saved : saved))
                .frame(width: proxy.size.width, height: proxy.size.height)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 2)
                    .updating($photoDrag) { value, state, _ in
                        state = crop.position(from: saved, drag: value.translation)
                    }
                    .onEnded { value in
                        setPosition(crop.position(from: saved, drag: value.translation), for: photo)
                    })
        }
    }

    private var photoFrame: some View {
        let photos = links
        let count = photos.count
        let index = photos.firstIndex { $0.id.uuidString == selection } ?? 0
        return Group {
            if photos.isEmpty {
                VStack(spacing: 6) {
                    SamplePrint().frame(width: 64, height: 62).rotationEffect(.degrees(-7))
                    Text("Right-click to add photos")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .contextMenu { Button("Add Photos…", action: add) }
            } else {
                let current = photos[index]
                Color.black.opacity(0.22).overlay {
                    if let outgoing {
                        framedPhoto(outgoing, interactive: false).allowsHitTesting(false)
                    }
                    if let slide {
                        framedPhoto(slide, interactive: true)
                            .opacity(opacity)
                            .allowsHitTesting(slide.photo.id == current.id)
                    } else if loadingPhoto {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Photo unavailable").font(.system(size: 11)).foregroundStyle(.black)
                    }
                }
                .clipped()
                .contentShape(Rectangle())
                .overlay {
                    if count > 1 && photoHovered && photoDrag == nil {
                        photoControls(photos, index: index)
                    }
                }
                .accessibilityLabel(current.url.lastPathComponent)
                .onChange(of: photoDrag != nil) {
                    interaction(photoDrag != nil)
                    if photoDrag == nil { restartSlideshow() }
                }
                .onDisappear { if photoDrag != nil { interaction(false) } }
                .task(id: current.id) { await loadPhoto(current) }
                .onChange(of: now, initial: true) {
                    switch SlideshowStep.at(now.timeIntervalSince1970, deadline: photoDeadline,
                                            active: count > 1 && !paused && photoDrag == nil) {
                    case .wait: break
                    case .start: restartSlideshow()
                    case .advance:
                        selection = photos[(index + 1) % count].id.uuidString
                        restartSlideshow()
                    }
                }
                .contextMenu {
                    Button("Add Photos…", action: add)
                    if count > 1 {
                        Button(paused ? "Play Slideshow" : "Pause Slideshow") {
                            paused.toggle()
                            restartSlideshow()
                        }
                    }
                    Divider()
                    Button("Center Photo") { setPosition(nil, for: current) }
                    Button("Remove from Frame") {
                        setPosition(nil, for: current)
                        selection = count > 1 ? photos[(index + 1) % count].id.uuidString : ""
                        restartSlideshow()
                        save(photos.filter { $0.id != current.id })
                    }
                }
            }
        }
    }

    // Keep the deadline across dashboard closures. Advance only once on return.
    private func restartSlideshow() {
        photoDeadline = Date().timeIntervalSince1970 + SlideshowStep.interval
    }

    private func photoControls(_ photos: [FileLink], index: Int) -> some View {
        let count = photos.count
        return HStack(spacing: 0) {
            ForEach([-1, 1], id: \.self) { step in
                if step == 1 { Spacer(minLength: 0) }
                let label = step < 0 ? "Previous photo" : "Next photo"
                Button {
                    selection = photos[(index + count + step) % count].id.uuidString
                    restartSlideshow()
                } label: {
                    Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(.black.opacity(0.48), in: Circle())
                        .contentShape(Circle())
                }.help(label).accessibilityLabel(label)
            }
        }.padding(.horizontal, 8)
    }

    private func loadPhoto(_ current: FileLink) async {
        // Keep the old photo and its crop visible while the next thumbnail decodes.
        loadingPhoto = true
        let url = current.url
        let result = await Task.detached(priority: .utility) { () -> CGImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                return nil
            }
            return CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: 920,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                ] as CFDictionary)
        }.value
        guard !Task.isCancelled else { return }
        loadingPhoto = false
        let next = result.map { Slide(photo: current, image: NSImage(cgImage: $0, size: .zero)) }
        let dissolve = motion && !reduced && slide != nil && next != nil && slide?.photo.id != current.id
        outgoing = dissolve ? slide : nil
        slide = next
        opacity = dissolve ? 0 : 1
        guard dissolve else { return }
        // Fade the new image over an opaque background so the frame never flashes through.
        do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
        withAnimation(.easeInOut(duration: 0.55)) { opacity = 1 }
        do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
        outgoing = nil
    }

    private func addWebsite() {
        keepOpen()
        if let text = studioPrompt("Add Website", placeholder: "https://example.com"),
            let url = URL(string: text.contains("://") ? text : "https://" + text),
            url.scheme == "https", let host = url.host
        {
            let folder = FileManager.default.urls(
                for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
                    "Desktop Modules/Launch Links")
            let file = folder.appendingPathComponent(host + ".webloc")
            do {
                try FileManager.default.createDirectory(
                    at: folder, withIntermediateDirectories: true)
                let data = try PropertyListSerialization.data(
                    fromPropertyList: ["URL": url.absoluteString], format: .xml, options: 0)
                let target =
                    FileManager.default.fileExists(atPath: file.path)
                    ? folder.appendingPathComponent(host + "-" + UUID().uuidString + ".webloc")
                    : file
                try data.write(to: target, options: .withoutOverwriting)
                save(links + [FileLink(url: target)])
            } catch { NSAlert(error: error).runModal() }
        }
    }

    private var launcher: some View {
        let shortcuts = links
        return Group {
            if shortcuts.isEmpty {
                HStack(spacing: 6) {
                    launcherTile("Apps & files", icon: "plus", color: 0xffbc88, action: add)
                    launcherTile("Website", icon: "globe", color: 0xa1ddff, action: addWebsite)
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 5)], spacing: 4) {
                        ForEach(shortcuts) { item in
                            let url = item.url
                            let web = url.pathExtension.lowercased() == "webloc"
                            let title = url.deletingPathExtension().lastPathComponent
                            Button { open(url) } label: {
                                VStack(spacing: 1) {
                                    if web {
                                        Image(systemName: "globe").font(.system(size: 21))
                                            .foregroundStyle(macAccent ?? CardArtwork.color(0xa1ddff)).frame(height: 29 + extra / 4)
                                    } else {
                                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                            .resizable().frame(width: 29 + extra / 4, height: 29 + extra / 4)
                                    }
                                    Text(title).font(.system(size: 11, weight: .medium)).minimumScaleFactor(0.8)
                                        .lineLimit(1).truncationMode(.tail).padding(.horizontal, 2)
                                }.frame(maxWidth: .infinity, minHeight: 47 + extra / 2)
                                    .background(.primary.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                            }.help(title).contextMenu {
                                Button("Remove from Quick Launch") { save(shortcuts.filter { $0.id != item.id }) }
                            }
                        }
                        Menu {
                            Button("Add apps, folders or files…", action: add)
                            Button("Add website…", action: addWebsite)
                        } label: {
                            Image(systemName: "plus.circle.fill").font(.title3.bold())
                                .frame(maxWidth: .infinity, minHeight: 47 + extra / 2)
                                .background(.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                            .help("Add shortcut").accessibilityLabel("Add shortcut")
                    }
                    .padding(.top, extra / 3)
                }
            }
        }
    }

    private func launcherTile(_ title: String, icon: String, color: UInt32, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(CardArtwork.color(0x251f39)).frame(width: 36, height: 36)
                    .background(CardArtwork.color(color), in: RoundedRectangle(cornerRadius: 11))
                Text(title).font(.system(size: 11, weight: .semibold))
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.primary.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.14)))
                .contentShape(Rectangle())
        }.help(icon == "plus" ? "Add apps, folders or files" : "Add website")
    }
}

private struct SamplePrint: View {
    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(Path(bounds), with: .linearGradient(Gradient(colors: [
                CardArtwork.color(0xd77c88), CardArtwork.color(0xffd796)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.8)))
            context.fill(Path(ellipseIn: CGRect(x: 43, y: 9, width: 16, height: 16)), with: .color(.white.opacity(0.9)))
            for layer in 0...1 {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: 62))
                for x in 0...70 {
                    let offset = CGFloat(layer) * 14
                    let y = 32 + offset + sin((CGFloat(x) + offset) / 10) * 8
                    path.addLine(to: CGPoint(x: CGFloat(x), y: y))
                }
                path.addLine(to: CGPoint(x: 70, y: 62))
                path.closeSubpath()
                context.fill(path, with: .color(CardArtwork.color(layer == 0 ? 0x83577b : 0x32345c)))
            }
        }.clipped().padding(4).padding(.bottom, 5)
            .background(CardArtwork.color(0xfff8eb), in: RoundedRectangle(cornerRadius: 2))
            .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
            .accessibilityHidden(true)
    }
}

struct CaptureCard: View {
    @State private var status = "Screenshots go to Tray"
    @State private var busy = false
    func capture(_ mode: String) {
        guard !busy else { return }
        busy = true
        let dir = URL.picturesDirectory.appendingPathComponent("Desktop Modules")
        let file = dir.appendingPathComponent(
            "Capture \(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(4)).png")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments =
            ["-x"] + (mode == "Screen" ? ["-m"] : mode == "Window" ? ["-i", "-w"] : ["-i", "-s"]) + [file.path]
        func finish(_ ok: Bool) {
            NotificationCenter.default.post(name: .studioCapturing, object: false)
            busy = false
            status = ok ? "Saved in Pictures" : "Cancelled or permission needed"
            if ok { NotificationCenter.default.post(name: .studioCapture, object: file) }
        }
        NotificationCenter.default.post(name: .studioCapturing, object: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                p.terminationHandler = { process in
                    DispatchQueue.main.async {
                        finish(process.terminationStatus == 0 && FileManager.default.fileExists(atPath: file.path))
                    }
                }
                try p.run()
            } catch { finish(false) }
        }
    }
    var body: some View {
        VStack(spacing: 6) {
            VStack(spacing: 4) {
                perforations
                HStack(spacing: 4) {
                    ForEach(["Screen", "Window", "Selection"], id: \.self) { item in
                        Button {
                            capture(item)
                        } label: {
                            VStack {
                                Image(
                                    systemName: item == "Screen"
                                        ? "display" : item == "Window" ? "macwindow" : "viewfinder"
                                ).font(.title2)
                                Text(item).font(.system(size: 11, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity, minHeight: 49)
                            .foregroundStyle(CardArtwork.color(0x291d25))
                            .background(CardArtwork.color(item == "Screen" ? 0xffd581 : item == "Window" ? 0xff9978 : 0xdabafa),
                                        in: RoundedRectangle(cornerRadius: 3))
                        }.buttonStyle(.card).disabled(busy)
                    }
                }
                perforations
            }
            .padding(4)
            .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))
            Text(status).fadedText(0.85).font(.system(size: 11))
                .lineLimit(1).minimumScaleFactor(0.85)
        }
    }

    private var perforations: some View {
        Canvas { context, size in
            let count = max(1, Int(size.width / 11))
            let step = size.width / CGFloat(count)
            for i in 0..<count {
                let rect = CGRect(x: step * (CGFloat(i) + 0.5) - 3, y: 0, width: 6, height: 4)
                context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(.white.opacity(0.5)))
            }
        }.frame(height: 4).accessibilityHidden(true)
    }
}

struct TrackedItem: Codable, Identifiable {
    var id = UUID()
    var name: String
    var dates: [String] = []
    var url: URL?
    var expected: Date?
    var stage = 0
    var tracker: String?
    var updateLabel: String?
    static func day(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
    func streak(_ now: Date) -> Int {
        let days = Set(dates)
        var day = now
        if !days.contains(Self.day(day)) { day = Calendar.current.date(byAdding: .day, value: -1, to: day) ?? day }
        var n = 0
        while days.contains(Self.day(day)), n < days.count {
            n += 1
            guard let previous = Calendar.current.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return n
    }
}

struct TrackerCard: View {
    @ObservedObject private var updates = DeliveryUpdates.shared
    let packages: Bool
    let now: Date
    let keepOpen: () -> Void
    @AppStorage private var data: Data
    init(packages: Bool, now: Date, keepOpen: @escaping () -> Void) {
        self.packages = packages
        self.now = now
        self.keepOpen = keepOpen
        _data = AppStorage(wrappedValue: Data(), packages ? "Shipments" : "Habits")
    }
    private var items: [TrackedItem] { (try? JSONDecoder().decode([TrackedItem].self, from: data)) ?? [] }
    private func save(_ items: [TrackedItem]) {
        if let result = try? JSONEncoder().encode(items) { data = result }
    }
    private let stages = ["Ordered", "Shipped", "In transit", "Out for delivery", "Delivered"]
    private func add(tracked: Bool = false) {
        keepOpen()
        guard
            let name = studioPrompt(
                packages ? "Track a Package" : "New Habit", placeholder: packages ? "Order name" : "Daily goal"),
            !name.isEmpty
        else { return }
        var item = TrackedItem(name: name)
        if tracked {
            if !updates.connected { updates.connect() }
            guard updates.connected, let id = studioPrompt("EasyPost tracker ID", placeholder: "trk_…"),
                id.range(of: "^trk_[a-zA-Z0-9]+$", options: .regularExpression) != nil
            else { return }
            item.tracker = id
            item.updateLabel = "Awaiting update"
        } else if packages {
            guard let link = studioPrompt("Carrier tracking link (optional)", placeholder: "https://…") else {
                return
            }
            if !link.isEmpty, let url = URL(string: link), url.scheme == "https" { item.url = url }
            let alert = NSAlert()
            alert.messageText = "Expected delivery"
            let picker = NSDatePicker()
            picker.datePickerElements = .yearMonthDay
            picker.dateValue = Date()
            picker.sizeToFit()
            alert.accessoryView = picker
            alert.addButton(withTitle: "Set Date")
            alert.addButton(withTitle: "Unknown")
            if alert.runModal() == .alertFirstButtonReturn { item.expected = picker.dateValue }
        }
        save(items + [item])
    }
    private func week(_ habits: [TrackedItem]) -> some View {
        HStack(spacing: 4) {
            ForEach(-6...0, id: \.self) { offset in
                let date = Calendar.current.date(byAdding: .day, value: offset, to: now) ?? now
                let day = TrackedItem.day(date)
                let done = habits.filter { $0.dates.contains(day) }.count
                let fraction = Double(done) / Double(max(habits.count, 1))
                Text(date, format: .dateTime.weekday(.narrow))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 17)
                    .foregroundStyle(done == 0 ? Color.primary : CardArtwork.color(0x10362d))
                    .background(done == 0 ? .primary.opacity(0.10) :
                        CardArtwork.color(0xb5f28d).opacity(0.68 + 0.32 * fraction), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(offset == 0 ? 0.75 : 0)))
                    .help(date.formatted(date: .abbreviated, time: .omitted) + " • \(done) completed")
                    .accessibilityLabel(date.formatted(date: .complete, time: .omitted) + ", \(done) completed")
            }
        }
    }

    var body: some View {
        let today = TrackedItem.day(now)
        let items = self.items
        VStack(spacing: 4) {
            HStack {
                if packages {
                    Menu("Deliveries") {
                        Button("Add manually…") { add() }
                        Button("Add EasyPost tracker…") { add(tracked: true) }
                        if updates.connected {
                            Button("Disconnect EasyPost") { updates.disconnect() }
                        } else {
                            Button("Connect EasyPost…") {
                                keepOpen()
                                updates.connect()
                            }
                        }
                    }.fixedSize()
                    Spacer()
                    Text(updates.error.isEmpty ? updates.connected ? "Connected" : "Local" : updates.error)
                        .font(.system(size: 11)).quietText()
                } else {
                    Button {
                        add()
                    } label: {
                        Label("Add habit", systemImage: "plus.circle.fill")
                    }.foregroundStyle(.tint)
                    Spacer()
                    let done = items.filter { $0.dates.contains(today) }.count
                    ZStack {
                        Circle().stroke(.secondary.opacity(0.25), lineWidth: 3)
                        Circle().trim(from: 0, to: CGFloat(done) / CGFloat(max(1, items.count)))
                            .stroke(.mint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }.frame(width: 16, height: 16).accessibilityHidden(true)
                    Text("\(done) / \(items.count) today").font(.system(size: 11))
                        .quietText()
                }
            }
            if !packages { week(items) }
            if items.isEmpty {
                Label(packages ? "No deliveries yet" : "Start a daily habit",
                      systemImage: packages ? "shippingbox" : "leaf.fill")
                    .font(.system(size: 12, weight: .medium, design: packages ? .monospaced : .rounded))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
                    .overlay {
                        if packages {
                            RoundedRectangle(cornerRadius: 7)
                                .strokeBorder(.primary.opacity(0.38), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                    }
            } else {
                ScrollView {
                    ForEach(items) { item in
                        HStack {
                            if packages {
                                VStack(alignment: .leading, spacing: 2) {
                                    Button(item.name) { if let link = item.url { NSWorkspace.shared.open(link) } }
                                        .lineLimit(1)
                                    if let date = item.expected {
                                        Text(date, style: .date).font(.system(size: 11)).quietText()
                                    }
                                    HStack(spacing: 2) {
                                        ForEach(0..<5) { index in
                                            Capsule().fill(index <= item.stage ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.14)))
                                                .frame(height: 4)
                                        }
                                    }.accessibilityHidden(true)
                                }
                                if item.tracker != nil {
                                    Text(item.updateLabel ?? stages[item.stage]).font(.system(size: 11)).frame(maxWidth: 88)
                                } else {
                                    Menu(stages[item.stage]) {
                                        ForEach(stages.indices, id: \.self) { i in
                                            Button(stages[i]) {
                                                var copy = items
                                                if let index = copy.firstIndex(where: { $0.id == item.id }) {
                                                    copy[index].stage = i
                                                    save(copy)
                                                }
                                            }
                                        }
                                    }.font(.system(size: 11)).frame(maxWidth: 100)
                                }
                            } else {
                                Button {
                                    var copy = items
                                    guard let index = copy.firstIndex(where: { $0.id == item.id }) else { return }
                                    if item.dates.contains(today) {
                                        copy[index].dates.removeAll { $0 == today }
                                    } else {
                                        copy[index].dates.append(today)
                                    }
                                    save(copy)
                                } label: {
                                    Image(systemName: item.dates.contains(today) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(.tint)
                                    Text(item.name).lineLimit(1)
                                }
                                Spacer()
                                Label("\(item.streak(now))", systemImage: "flame.fill").foregroundStyle(.orange)
                            }
                        }.contextMenu { Button("Remove") { save(items.filter { $0.id != item.id }) } }
                    }
                }
            }
        }.buttonStyle(.card)
            .padding(.top, packages ? 4 : 0)
            .task(
                id: items.compactMap(\.tracker).joined() + String(updates.connected)
                    + String(Int(now.timeIntervalSince1970) / 900)
            ) {
                guard packages, updates.connected else { return }
                for item in items {
                    guard let id = item.tracker, let update = await updates.fetch(id), !Task.isCancelled else {
                        continue
                    }
                    var copy = items
                    guard let i = copy.firstIndex(where: { $0.id == item.id }) else { continue }
                    if let stage = update.stage { copy[i].stage = stage }
                    copy[i].expected = update.date ?? copy[i].expected
                    if update.public_url?.scheme == "https" { copy[i].url = update.public_url }
                    copy[i].updateLabel = update.status.replacingOccurrences(of: "_", with: " ").capitalized
                    save(copy)
                }
            }
    }
}
