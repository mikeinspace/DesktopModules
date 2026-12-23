import Foundation

/// Reads HyperCard 2.x stacks: pages, pictures, text, buttons and scripts. It never writes to a stack.
/// Every offset comes from the file, so every read is checked and damage can only leave something out.
struct StackFile: Sendable {
    enum Failure: Error, Equatable { case notAStack, tooOld, locked, damaged, tooLarge }

    struct Part: Sendable {
        enum Style: Int, Sendable {
            case transparent, opaque, rectangle, roundRect, shadow, checkBox, radio, scrolling, standard, normal, oval, popup
        }
        let id: Int
        let isField: Bool
        let visible: Bool
        let enabled: Bool
        /// The same text or highlight on every card of the background.
        let shared: Bool
        let frame: CGRect
        let showsName: Bool
        let highlighted: Bool
        let showsLines: Bool
        let wideMargins: Bool
        let fixedLines: Bool
        let style: Style
        let titleWidth: Int
        let icon: Int
        let alignment: Int
        let font: Int
        let size: Int
        let face: Int
        let lineHeight: Int
        let name: String
        let script: String
    }

    /// A card, or the background that several cards share.
    struct Layer: Sendable {
        let id: Int
        let picture: Int
        let showsPicture: Bool
        var background = 0
        var parts: [Part] = []
        /// Text by part. On a card, a negative number is one of its own parts and the rest belong to the background.
        var texts: [Int: String] = [:]
        var name = ""
        var script = ""
    }

    /// One byte for each pixel: 0 is clear, 1 is white and 2 is black.
    struct Picture: Sendable, Equatable {
        let width: Int
        let height: Int
        var pixels: [UInt8]
    }

    static let largestFile = 64 << 20
    /// HyperCard's own limit.
    private static let largestSide = 1280

    let width: Int
    let height: Int
    let cards: [Layer]
    let backgrounds: [Int: Layer]
    let fonts: [Int: String]
    let hidesScripts: Bool
    let script: String
    private let bytes: Bytes
    private let pictures: [Int: Range<Int>]
    private let icons: [Int: [UInt8]]

    init(contentsOf url: URL) throws {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= Self.largestFile else { throw Failure.tooLarge }
        let resources = try? Data(contentsOf: url.appendingPathComponent("..namedfork/rsrc"))
        try self.init(data: Data(contentsOf: url), resources: resources)
    }

    init(data: Data, resources: Data? = nil) throws {
        guard data.count <= Self.largestFile else { throw Failure.tooLarge }
        var file = Bytes([UInt8](data))
        var fork = Bytes([UInt8](resources ?? Data()))
        if file.type(4) != "STAK", file.type(132) == "STAK", let length = file.u32(83), let extra = file.u32(87) {
            // A MacBinary file holds both halves of the original, each padded to 128 bytes.
            let end = 128 + (length + 127) / 128 * 128
            fork = Bytes(file.slice(end, extra) ?? [])
            file = Bytes(file.slice(128, min(length, file.count - 128)) ?? [])
        }
        guard file.type(4) == "STAK", let format = file.u32(16) else { throw Failure.notAStack }
        guard format >= 9 else { throw Failure.tooOld }
        guard format <= 10 else { throw Failure.notAStack }
        let flags = file.u16(76) ?? 0
        guard flags & 0x2000 == 0 else { throw Failure.locked }

        var blocks: [String: [Int: Range<Int>]] = [:]
        var at = 0
        while let size = file.u32(at), size >= 16, at + size <= file.count, let type = file.type(at + 4), let id = file.i32(at + 8) {
            if blocks[type]?[id] == nil { blocks[type, default: [:]][id] = at..<(at + size) }
            if type == "TAIL" { break }
            at += size
        }

        let tall = file.u16(0x1b8) ?? 0
        let wide = file.u16(0x1ba) ?? 0
        let sized = (32...Self.largestSide).contains(tall) && (32...Self.largestSide).contains(wide)
        width = sized ? wide : 512
        height = sized ? tall : 342
        hidesScripts = flags & 0x0400 != 0
        script = file.string(0x600, before: blocks["STAK"]?.values.first?.upperBound ?? 0)?.text ?? ""
        pictures = blocks["BMAP"] ?? [:]
        fonts = blocks["FTBL"]?.values.first.flatMap { Self.fonts(file, $0) } ?? [:]
        icons = Self.icons(fork)
        bytes = file

        var found: [Int: Layer] = [:]
        for (id, range) in blocks["BKGD"] ?? [:] { found[id] = Self.layer(file, range, id: id, isCard: false) }
        backgrounds = found
        let cardBlocks = blocks["CARD"] ?? [:]
        var order = Self.order(file, list: blocks["LIST"]?.values.first, pages: blocks["PAGE"] ?? [:]).filter { cardBlocks[$0] != nil }
        // Without a usable list, the order in the file is the best guess.
        if order.isEmpty { order = cardBlocks.sorted { $0.value.lowerBound < $1.value.lowerBound }.map(\.key) }
        cards = order.compactMap { id in cardBlocks[id].flatMap { Self.layer(file, $0, id: id, isCard: true) } }
        guard !cards.isEmpty else { throw Failure.damaged }
    }

    func index(of id: Int) -> Int? { cards.firstIndex { $0.id == id } }

    /// The text a part shows on one card.
    func text(of part: Part, on card: Layer, inBackground: Bool) -> String {
        guard inBackground else { return card.texts[-part.id] ?? "" }
        if part.shared { return backgrounds[card.background]?.texts[part.id] ?? "" }
        return card.texts[part.id] ?? ""
    }

    /// Everything on a card that can be searched.
    func searchable(_ card: Layer) -> String {
        var words = [card.name]
        for part in backgrounds[card.background]?.parts ?? [] where part.isField { words.append(text(of: part, on: card, inBackground: true)) }
        for part in card.parts where part.isField { words.append(text(of: part, on: card, inBackground: false)) }
        return words.joined(separator: "\n")
    }

    /// An icon stored in the stack, as 128 bytes of 32 by 32 pixels.
    func icon(_ id: Int) -> [UInt8]? { icons[id] }

    // MARK: - Blocks

    private static func order(_ file: Bytes, list: Range<Int>?, pages: [Int: Range<Int>]) -> [Int] {
        guard let list, let count = file.u32(list.lowerBound + 16), let entry = file.u16(list.lowerBound + 28), entry >= 4 else { return [] }
        var cards: [Int] = []
        var seen: Set<Int> = []
        for index in 0..<min(count, list.count / 6) {
            let at = list.lowerBound + 48 + index * 6
            guard at + 6 <= list.upperBound, let id = file.i32(at), let entries = file.u16(at + 4), let page = pages[id] else { continue }
            for row in 0..<entries {
                let place = page.lowerBound + 24 + row * entry
                guard place + 4 <= page.upperBound, let card = file.i32(place) else { break }
                if seen.insert(card).inserted { cards.append(card) }
            }
        }
        return cards
    }

    private static func layer(_ file: Bytes, _ range: Range<Int>, id: Int, isCard: Bool) -> Layer? {
        let start = range.lowerBound
        guard let picture = file.i32(start + 16), let flags = file.u16(start + 20),
              let partCount = file.u16(start + (isCard ? 40 : 36)), let textCount = file.u16(start + (isCard ? 48 : 44)) else { return nil }
        var layer = Layer(id: id, picture: picture, showsPicture: flags & 0x2000 == 0)
        if isCard { layer.background = file.i32(start + 36) ?? 0 }
        var at = start + (isCard ? 54 : 50)
        for _ in 0..<partCount {
            guard let size = file.u16(at), size >= 30, at + size <= range.upperBound else { return layer }
            if let part = part(file, at, end: at + size) { layer.parts.append(part) }
            at += size
        }
        for _ in 0..<textCount {
            guard let id = file.i16(at), let size = file.u16(at + 2), at + 4 + size <= range.upperBound else { return layer }
            var text = at + 4
            let end = text + size
            if size > 0, let first = file.u8(text) {
                // Plain text follows a zero. Styled text follows a list of style changes that counts its own length.
                text += first & 0x80 == 0 ? 1 : max(2, (file.u16(text) ?? 2) & 0x7fff)
            }
            layer.texts[id] = file.string(min(text, end), before: end)?.text ?? ""
            at = end + size % 2
        }
        if let name = file.string(at, before: range.upperBound) {
            layer.name = name.text
            layer.script = file.string(name.next, before: range.upperBound)?.text ?? ""
        }
        return layer
    }

    private static func part(_ file: Bytes, _ at: Int, end: Int) -> Part? {
        guard let id = file.i16(at + 2), let type = file.u8(at + 4), let flags = file.u8(at + 5),
              let top = file.i16(at + 6), let left = file.i16(at + 8), let bottom = file.i16(at + 10), let right = file.i16(at + 12),
              let more = file.u8(at + 14), let style = file.u8(at + 15), let titleWidth = file.u16(at + 16), let icon = file.i16(at + 18),
              let alignment = file.i16(at + 20), let font = file.i16(at + 22), let size = file.u16(at + 24),
              let face = file.u8(at + 26), let lineHeight = file.u16(at + 28), bottom >= top, right >= left else { return nil }
        let name = file.string(at + 30, before: end)
        // One zero byte separates the name from the script.
        let script = name.flatMap { file.string($0.next + 1, before: end)?.text } ?? ""
        let isField = type == 2
        return Part(id: id, isField: isField, visible: flags & 0x80 == 0, enabled: isField || flags & 0x01 == 0,
                    shared: isField ? flags & 0x08 != 0 : more & 0x10 == 0,
                    frame: CGRect(x: left, y: top, width: right - left, height: bottom - top),
                    showsName: !isField && more & 0x80 != 0, highlighted: !isField && more & 0x40 != 0,
                    showsLines: isField && more & 0x40 != 0, wideMargins: isField && more & 0x20 != 0,
                    fixedLines: flags & 0x04 == 0, style: Part.Style(rawValue: style & 0x0f) ?? .transparent,
                    titleWidth: titleWidth, icon: isField ? 0 : icon, alignment: alignment, font: font, size: size, face: face,
                    lineHeight: lineHeight, name: name?.text ?? "", script: script)
    }

    private static func fonts(_ file: Bytes, _ range: Range<Int>) -> [Int: String]? {
        guard let count = file.u32(range.lowerBound + 16), count < 4096 else { return nil }
        // Descriptions of the format disagree about the width of a font's number. Only the right one gives clean names.
        func read(_ width: Int) -> [Int: String]? {
            var fonts: [Int: String] = [:]
            var at = range.lowerBound + 24
            for _ in 0..<count {
                guard let id = width == 2 ? file.i16(at) : file.i32(at), let name = file.string(at + width, before: range.upperBound),
                      !name.text.isEmpty, name.text.unicodeScalars.allSatisfy({ $0.value >= 32 }) else { return nil }
                fonts[id] = name.text
                at = name.next + (name.next - range.lowerBound) % 2
            }
            return fonts
        }
        return read(2) ?? read(4)
    }

    /// Finds the ICON entries in a resource fork.
    private static func icons(_ fork: Bytes) -> [Int: [UInt8]] {
        guard let data = fork.u32(0), let map = fork.u32(4), let types = fork.u16(map + 24), let kinds = fork.u16(map + types) else { return [:] }
        var icons: [Int: [UInt8]] = [:]
        let list = map + types
        for kind in 0..<((kinds + 1) & 0xffff) {
            let entry = list + 2 + kind * 8
            guard fork.type(entry) == "ICON", let count = fork.u16(entry + 4), let first = fork.u16(entry + 6) else { continue }
            for index in 0...count {
                let item = list + first + index * 12
                guard let id = fork.i16(item), let place = fork.u32(item + 4) else { break }
                let start = data + place & 0xffffff
                if let length = fork.u32(start), length >= 128, let image = fork.slice(start + 4, 128) { icons[id] = image }
            }
        }
        return icons
    }

    // MARK: - Pictures

    func picture(_ id: Int) -> Picture? {
        guard id != 0, let range = pictures[id] else { return nil }
        let start = range.lowerBound
        func rect(_ offset: Int) -> (top: Int, left: Int, bottom: Int, right: Int)? {
            guard let top = bytes.i16(start + offset), let left = bytes.i16(start + offset + 2), let bottom = bytes.i16(start + offset + 4),
                  let right = bytes.i16(start + offset + 6), top >= 0, left >= 0, bottom > top, right > left,
                  bottom <= Self.largestSide, right <= Self.largestSide else { return nil }
            return (top, left, bottom, right)
        }
        guard let maskSize = bytes.u32(start + 56), let imageSize = bytes.u32(start + 60),
              start + 64 + maskSize + imageSize <= range.upperBound else { return nil }
        var result = Picture(width: width, height: height, pixels: [UInt8](repeating: 0, count: width * height))

        func lay(_ bounds: (top: Int, left: Int, bottom: Int, right: Int), _ offset: Int, _ size: Int, value: UInt8) {
            let left = bounds.left / 32 * 32
            let row = (bounds.right + 31) / 32 * 4 - left / 8
            guard let packed = bytes.slice(offset, size) else { return }
            let rows = Self.unpack(packed, rowBytes: row, rows: bounds.bottom - bounds.top)
            for y in stride(from: bounds.top, to: min(height, bounds.bottom), by: 1) {
                for x in stride(from: left, to: min(width, left + row * 8), by: 1)
                where rows[(y - bounds.top) * row + (x - left) / 8] & (0x80 >> UInt8((x - left) % 8)) != 0 {
                    result.pixels[y * width + x] = value
                }
            }
        }

        if let bounds = rect(32) {
            if maskSize > 0 {
                lay(bounds, start + 64, maskSize, value: 1)
            } else {
                // A mask with a size and no data covers its whole rectangle.
                for y in stride(from: bounds.top, to: min(height, bounds.bottom), by: 1) {
                    for x in stride(from: bounds.left, to: min(width, bounds.right), by: 1) { result.pixels[y * width + x] = 1 }
                }
            }
        }
        if imageSize > 0, let bounds = rect(40) { lay(bounds, start + 64 + maskSize, imageSize, value: 2) }
        return result
    }

    /// Undoes the row-by-row packing of a one-bit picture. Bad data leaves the remaining rows white.
    static func unpack(_ source: [UInt8], rowBytes: Int, rows: Int) -> [UInt8] {
        guard rowBytes > 0, rows > 0 else { return [] }
        var output = [UInt8](repeating: 0, count: rowBytes * rows)
        var patterns: [UInt8] = [0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55]
        var shift = 0
        var back = 0
        var x = 0
        var y = 0
        var at = 0

        func finishRow() {
            let start = y * rowBytes
            if shift > 0 {
                for bit in shift..<max(shift, rowBytes * 8) {
                    let from = bit - shift
                    if output[start + from / 8] & (0x80 >> UInt8(from % 8)) != 0 { output[start + bit / 8] ^= 0x80 >> UInt8(bit % 8) }
                }
            }
            if back > 0, y >= back {
                for column in 0..<rowBytes { output[start + column] ^= output[start - back * rowBytes + column] }
            }
            x = 0
            y += 1
        }

        func put(_ byte: UInt8) {
            guard x < rowBytes else { return }
            output[y * rowBytes + x] = byte
            x += 1
        }

        func fillRow(_ byte: (Int) -> UInt8) {
            for column in 0..<rowBytes { output[y * rowBytes + column] = byte(column) }
            y += 1
        }

        while y < rows, at < source.count {
            var times = 1
            var code = source[at]
            at += 1
            if code & 0xe0 == 0xa0 {
                times = Int(code & 0x1f)
                guard at < source.count else { break }
                code = source[at]
                at += 1
            }
            if code >= 0x80, code < 0xc0, x > 0 {
                finishRow()
                if y >= rows { break }
            }
            // A repeated instruction reads the same bytes every time.
            let zeros: Int
            let count: Int
            switch code {
            case 0..<0x80: (zeros, count) = (Int(code & 0x0f), Int(code >> 4))
            case 0x80: (zeros, count) = (0, rowBytes)
            case 0x83: (zeros, count) = (0, 1)
            case 0xc0..<0xe0: (zeros, count) = (0, Int(code & 0x1f) * 8)
            case 0xe0...0xff: (zeros, count) = (Int(code & 0x1f) * 16, 0)
            default: (zeros, count) = (0, 0)
            }
            guard at + count <= source.count else { break }
            for _ in 0..<times where y < rows {
                switch code {
                case 0x80: fillRow { source[at + $0] }
                case 0x81: fillRow { _ in 0 }
                case 0x82: fillRow { _ in 0xff }
                case 0x83:
                    let byte = source[at]
                    patterns[y % 8] = byte
                    fillRow { _ in byte }
                case 0x84:
                    let byte = patterns[y % 8]
                    fillRow { _ in byte }
                case 0x85...0x87:
                    let from = (y - Int(code - 0x84)) * rowBytes
                    if from >= 0 { for column in 0..<rowBytes { output[y * rowBytes + column] = output[from + column] } }
                    y += 1
                case 0x88...0x8f:
                    (shift, back) = [(16, 0), (0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (2, 2), (8, 0)][Int(code - 0x88)]
                case 0x90..<0xc0: break
                default:
                    for _ in 0..<zeros { put(0) }
                    for index in 0..<count { put(source[at + index]) }
                    if x >= rowBytes { finishRow() }
                }
            }
            at += count
        }
        if x > 0, y < rows { finishRow() }
        return output
    }

    /// Big-endian reads that return nil beyond the end.
    private struct Bytes: Sendable {
        private let values: [UInt8]
        init(_ values: [UInt8]) { self.values = values }
        var count: Int { values.count }

        func u8(_ at: Int) -> Int? { values.indices.contains(at) ? Int(values[at]) : nil }
        func u16(_ at: Int) -> Int? {
            guard at >= 0, at + 2 <= values.count else { return nil }
            return Int(values[at]) << 8 | Int(values[at + 1])
        }
        func u32(_ at: Int) -> Int? {
            guard let high = u16(at), let low = u16(at + 2) else { return nil }
            return high << 16 | low
        }
        func i16(_ at: Int) -> Int? { u16(at).map { Int(Int16(truncatingIfNeeded: $0)) } }
        func i32(_ at: Int) -> Int? { u32(at).map { Int(Int32(truncatingIfNeeded: $0)) } }
        func slice(_ at: Int, _ length: Int) -> [UInt8]? {
            guard at >= 0, length >= 0, at + length <= values.count else { return nil }
            return Array(values[at..<(at + length)])
        }
        func type(_ at: Int) -> String? { slice(at, 4).flatMap { String(bytes: $0, encoding: .macOSRoman) } }

        /// Reads up to a zero or the limit, and says where the next item starts.
        func string(_ at: Int, before limit: Int) -> (text: String, next: Int)? {
            let limit = min(limit, values.count)
            guard at >= 0, at <= limit else { return nil }
            let end = values[at..<limit].firstIndex(of: 0) ?? limit
            let text = String(bytes: values[at..<end], encoding: .macOSRoman) ?? ""
            return (text.replacingOccurrences(of: "\r", with: "\n"), end + 1)
        }
    }
}

/// The part of a button's script that this reader can follow: moving to another card.
enum StackAction: Equatable {
    case none, unsupported, otherStack, back, offset(Int), position(Int), last, id(Int), named(String)

    init(script: String) {
        var inside = false
        var action = StackAction.none
        // A line may continue on the next one after the ¬ sign.
        let script = script.replacingOccurrences(of: "¬\n", with: " ")
        for raw in script.split(separator: "\n") {
            let line = Self.uncommented(String(raw)).trimmingCharacters(in: .whitespaces)
            let words = line.lowercased().split(separator: " ").map(String.init)
            guard let verb = words.first else { continue }
            if !inside {
                inside = words == ["on", "mouseup"]
                continue
            }
            if words == ["end", "mouseup"] { break }
            switch verb {
            case "go" where action == .none: action = Self.destination(line)
            // Effects and sounds don't change where a button leads.
            case "visual", "play", "beep", "wait", "lock", "unlock", "pass": continue
            default: action = .unsupported
            }
            if action == .unsupported { break }
        }
        self = action
    }

    private static func uncommented(_ line: String) -> String {
        var quoted = false
        var last: Character?
        for index in line.indices {
            if line[index] == "\"" { quoted.toggle() }
            if !quoted, line[index] == "-", last == "-" { return String(line[..<line.index(before: index)]) }
            last = line[index]
        }
        return line
    }

    private static func destination(_ line: String) -> StackAction {
        // Names keep their spaces and capitals, so take a quoted one out first.
        let pieces = line.components(separatedBy: "\"")
        guard pieces.count == 1 || pieces.count == 3 else { return .unsupported }
        let name: String? = pieces.count == 3 ? pieces[1] : nil
        var words = pieces[0].lowercased().split(separator: " ").map(String.init)
        var rest = pieces.count == 3 ? pieces[2].lowercased().split(separator: " ").map(String.init) : []
        if let effect = rest.firstIndex(of: "with") { rest.removeSubrange(effect...) }
        if let effect = words.firstIndex(of: "with"), name == nil { words.removeSubrange(effect...) }
        words.removeFirst()
        words.removeAll { $0 == "to" || $0 == "the" }
        if words.contains("stack") || rest.contains("stack") || words.first == "home" { return .otherStack }
        guard rest.isEmpty else { return .unsupported }
        let card = words.contains("card") || words.contains("cd")
        words.removeAll { $0 == "card" || $0 == "cd" }
        if let name {
            // A bare name in quotes is another stack.
            return words.isEmpty ? (card ? .named(name) : .otherStack) : .unsupported
        }
        let ordinals = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
        switch words.count {
        case 1:
            switch words[0] {
            case "next": return .offset(1)
            case "previous", "prev": return .offset(-1)
            case "last": return .last
            case "back", "recent": return .back
            default:
                if let place = ordinals.firstIndex(of: words[0]) { return .position(place) }
                if card, let number = Int(words[0]), number > 0 { return .position(number - 1) }
                return .unsupported
            }
        case 2 where words[0] == "id" && card:
            return Int(words[1]).map { .id($0) } ?? .unsupported
        default: return .unsupported
        }
    }
}
