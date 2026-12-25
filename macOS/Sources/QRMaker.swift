#if os(macOS)
import AppKit
#endif
import CoreImage
import SwiftUI

/// What a code holds. The text follows the forms that phone cameras recognize.
enum QRKind: String, CaseIterable, Identifiable {
    case link = "Link", wifi = "Wi-Fi", note = "Note"
    var id: Self { self }

    static func link(_ typed: String) -> String {
        let text = typed.filter { !$0.isNewline }
        guard !text.isEmpty else { return "" }
        let start = text.lowercased()
        let complete = start.contains("://") || ["mailto:", "tel:", "sms:", "geo:"].contains { start.hasPrefix($0) }
        return complete ? text : "https://" + text
    }

    /// An empty password means an open network.
    static func wifi(name: String, password: String) -> String {
        guard !name.isEmpty else { return "" }
        func escaped(_ text: String) -> String {
            text.reduce(into: "") { result, character in
                if "\\;,:\"".contains(character) { result.append("\\") }
                result.append(character)
            }
        }
        return password.isEmpty ? "WIFI:T:nopass;S:\(escaped(name));;"
            : "WIFI:T:WPA;S:\(escaped(name));P:\(escaped(password));;"
    }
}

/// The squares of one code, without the blank margin that scanners need around it.
struct QRCode: Equatable {
    /// Longer text makes squares too small to scan from a screen.
    static let limit = 500
    static let margin = 4
    let count: Int
    let dark: [Bool]

    init?(_ text: String) {
        guard !text.isEmpty, text.utf8.count <= Self.limit, let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let width = Int(output.extent.width), height = Int(output.extent.height)
        guard width > 0, height > 0 else { return nil }
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        CIContext(options: [.useSoftwareRenderer: true, .workingColorSpace: NSNull()])
            .render(output, toBitmap: &pixels, rowBytes: width * 4, bounds: output.extent, format: .RGBA8, colorSpace: nil)
        // The corner squares reach every side but one, so the dark area gives the code's exact edges.
        let marks = (0..<width * height).filter { pixels[$0 * 4] < 128 }
        guard let left = marks.map({ $0 % width }).min(), let right = marks.map({ $0 % width }).max(),
              let top = marks.first.map({ $0 / width }), let bottom = marks.last.map({ $0 / width }),
              right - left == bottom - top else { return nil }
        let side = right - left + 1
        count = side
        dark = (0..<side * side).map { pixels[((top + $0 / side) * width + left + $0 % side) * 4] < 128 }
    }

    /// One rectangle for each run of dark squares, so no seams show between neighbors.
    func path(unit: CGFloat, origin: CGPoint) -> Path {
        var path = Path()
        for row in 0..<count {
            var column = 0
            while column < count {
                guard dark[row * count + column] else { column += 1; continue }
                let start = column
                while column < count, dark[row * count + column] { column += 1 }
                path.addRect(CGRect(x: origin.x + CGFloat(start) * unit, y: origin.y + CGFloat(row) * unit,
                                    width: CGFloat(column - start) * unit, height: unit))
            }
        }
        return path
    }

    private var pictureUnit: Int { max(4, 1_000 / (count + 2 * Self.margin)) }
    private var pictureSide: Int { (count + 2 * Self.margin) * pictureUnit }

    // A black and white picture about 1,000 pixels wide, with whole-pixel squares and the full margin.
    #if os(macOS)
    func picture() -> NSBitmapImageRep? {
        let side = pictureSide
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep)?.cgContext else { return nil }
        context.translateBy(x: 0, y: CGFloat(side))
        context.scaleBy(x: 1, y: -1)
        draw(in: context)
        return rep
    }
    #else
    func picture() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: pictureSide, height: pictureSide)
        return UIGraphicsImageRenderer(size: size, format: format).image { draw(in: $0.cgContext) }
    }
    #endif

    /// Draws the picture from its top left corner.
    private func draw(in context: CGContext) {
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: pictureSide, height: pictureSide))
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        let inset = CGFloat(Self.margin * pictureUnit)
        context.addPath(path(unit: CGFloat(pictureUnit), origin: CGPoint(x: inset, y: inset)).cgPath)
        context.fillPath()
    }
}

/// One set of codes, shared by the Island and desktop modules.
@MainActor
final class QRMaker: ObservableObject {
    static let shared = QRMaker()
    @Published private(set) var kind: QRKind
    @Published private(set) var link: String
    @Published private(set) var note: String
    /// Kept only until the app quits, so a Wi-Fi password is never written to disk.
    @Published private(set) var network = ""
    @Published private(set) var password = ""
    @Published private(set) var code: QRCode?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        kind = defaults.string(forKey: "QRMakerKind").flatMap(QRKind.init) ?? .link
        link = defaults.string(forKey: "QRMakerLink") ?? ""
        note = defaults.string(forKey: "QRMakerNote") ?? ""
        code = QRCode(contents)
    }

    var contents: String {
        switch kind {
        case .link: QRKind.link(link)
        case .wifi: QRKind.wifi(name: network, password: password)
        case .note: note
        }
    }

    /// What the card shows. A Wi-Fi password never appears here.
    var title: String {
        switch kind {
        case .link: link
        case .wifi: network
        case .note: note
        }
    }

    func choose(_ kind: QRKind) {
        self.kind = kind
        defaults.set(kind.rawValue, forKey: "QRMakerKind")
        code = QRCode(contents)
    }

    /// Takes the form's answers for the kind on show.
    func set(_ text: String, password: String = "") {
        switch kind {
        case .link:
            link = text
            defaults.set(text, forKey: "QRMakerLink")
        case .wifi:
            network = text
            self.password = text.isEmpty ? "" : password
        case .note:
            note = text
            defaults.set(text, forKey: "QRMakerNote")
        }
        code = QRCode(contents)
    }
}

struct QRMakerCard: View {
    @ObservedObject var maker = QRMaker.shared
    var interaction: (Bool) -> Void = { _ in }
    @State private var copied: QRCode?
    @Environment(\.displayScale) private var displayScale
    private let pale = CardArtwork.color(0xf0fffb)
    private let deep = CardArtwork.color(0x0a4f47)

    var body: some View {
        GeometryReader { proxy in
            let side: CGFloat = max(0, min(proxy.size.height, proxy.size.width * 0.52))
            // Beside the code, a narrow panel has no room for the three names.
            let narrow: Bool = proxy.size.width - side < 95
            let least: CGFloat? = narrow ? nil : side
            VStack(spacing: 6) {
                if narrow { kinds }
                HStack(spacing: 7) {
                    plate.aspectRatio(1, contentMode: .fit).frame(minWidth: least, maxWidth: side, maxHeight: side)
                    VStack(spacing: 6) {
                        if !narrow { kinds }
                        text
                        copyButton
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .buttonStyle(.card)
        .foregroundStyle(pale)
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    @ViewBuilder private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        if let code = maker.code {
            Canvas { context, size in
                let across = CGFloat(code.count + 6)
                let exact: CGFloat = size.width * displayScale / across
                // Whole pixels keep every square the same size, unless rounding would shrink the code too far.
                let unit: CGFloat = (exact >= 3 ? exact.rounded(.down) : exact) / displayScale
                let inset: CGFloat = ((size.width - CGFloat(code.count) * unit) / 2 * displayScale).rounded() / displayScale
                context.fill(code.path(unit: unit, origin: CGPoint(x: inset, y: inset)), with: .color(.black))
            }
            .background(.white, in: shape)
            .contextMenu {
                Button("Copy Picture", action: copy)
                Button("Edit…", action: edit)
                Button("Clear") { maker.set("") }
            }
            .accessibilityElement()
            .accessibilityAddTraits(.isImage)
            .accessibilityLabel("QR code for \(maker.title)")
        } else {
            Button(action: edit) {
                VStack(spacing: 3) {
                    Image(systemName: tooLong ? "exclamationmark.triangle" : "qrcode").font(.system(size: 22))
                    Text(tooLong ? "Too long" : "Add").font(.system(size: 11, weight: .semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { shape.strokeBorder(pale.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])) }
                .contentShape(Rectangle())
            }
            .help(tooLong ? "Shorten the text to make a code" : prompt)
        }
    }

    private var tooLong: Bool { maker.code == nil && !maker.contents.isEmpty }

    private var prompt: String {
        switch maker.kind {
        case .link: "Add a link"
        case .wifi: "Add a network"
        case .note: "Add a note"
        }
    }

    private var kinds: some View {
        HStack(spacing: 3) {
            ForEach(QRKind.allCases) { kind in
                let chosen: Bool = kind == maker.kind
                Button { maker.choose(kind) } label: {
                    Text(kind.rawValue).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 21)
                        .foregroundStyle(chosen ? deep : pale)
                        .background(chosen ? pale : deep, in: RoundedRectangle(cornerRadius: 5))
                        .contentShape(Rectangle())
                }
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }

    private var text: some View {
        Button(action: edit) {
            Text(maker.title.isEmpty ? prompt : maker.title)
                .font(.system(size: 11, weight: .medium)).opacity(maker.title.isEmpty ? 0.8 : 1)
                .multilineTextAlignment(.leading).truncationMode(maker.kind == .link ? .middle : .tail)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 7).padding(.vertical, 5)
                .background(deep, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .help(maker.title.isEmpty ? prompt : "\(Platform.press) to edit")
        .accessibilityLabel(maker.title.isEmpty ? prompt : "Edit \(maker.title)")
    }

    private var copyButton: some View {
        let done: Bool = copied != nil && copied == maker.code
        return Button(action: copy) {
            Text(Platform.touch ? "Share" : done ? "Copied" : "Copy picture").font(.system(size: 11, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 3)
                .frame(maxWidth: .infinity, minHeight: 22)
                .foregroundStyle(deep)
                .background(pale, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .disabled(maker.code == nil).opacity(maker.code == nil ? 0.5 : 1)
        .help(Platform.touch ? "Share the code as a picture" : "Copy the code as a picture")
    }

    private func copy() {
        #if os(macOS)
        guard let code = maker.code, let picture = code.picture(),
              let png = picture.representation(using: .png, properties: [:]) else { return }
        let board = NSPasteboard.general
        board.clearContents()
        board.setData(png, forType: .png)
        if let tiff = picture.tiffRepresentation { board.setData(tiff, forType: .tiff) }
        copied = code
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = nil
        }
        #else
        if let code = maker.code { SharePicture.show(code.picture()) }
        #endif
    }

    private func edit() {
        interaction(true)
        let title: String, note: String
        let fields: [CardPrompt.Field]
        switch maker.kind {
        case .link:
            title = "Link"
            note = ""
            fields = [.init(label: "Web address", value: maker.link)]
        case .wifi:
            title = "Wi-Fi Network"
            note = "Anyone who scans the code can read the password. It is forgotten when the app quits."
            fields = [
                .init(label: "Network name", value: maker.network),
                .init(label: "Password (leave empty for an open network)", value: maker.password)
            ]
        case .note:
            title = "Note"
            note = "Up to about \(QRCode.limit) characters. Saved on this \(Platform.device) as plain text."
            fields = [.init(label: "Text", value: maker.note, lines: 4)]
        }
        CardPrompt.ask(title, note: note, confirm: "Make Code", fields: fields, ended: { interaction(false) }) { answers in
            maker.set(answers[0], password: answers.count > 1 ? answers[1] : "")
            return nil
        }
    }
}
