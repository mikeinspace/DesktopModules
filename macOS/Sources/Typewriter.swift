import AVFoundation
import CoreText
import SwiftUI

/// One page in a typewriter. Nothing is ever erased: stepping back and typing prints over what is there.
/// The web app's `js/cards/typewriter.js` has the same rules.
struct TypedPage: Equatable, Codable {
    struct Mark: Equatable, Codable {
        let row: Int
        let column: Int
        let letter: String
        let red: Bool
    }

    enum Move { case struck, spaced, returned, full }

    static let columns = 28
    static let rows = 20
    /// A space in the last few columns starts the next line.
    static let margin = 5
    /// A cell keeps only this many letters, one over another.
    static let deepest = 5

    private(set) var marks: [Mark] = []
    private(set) var row = 0
    private(set) var column = 0

    var isBlank: Bool { marks.isEmpty }
    /// The bell rings after the letter that leaves this many columns.
    var ringsBell: Bool { column == Self.columns - Self.margin - 1 }

    /// Letters, digits and signs that take one column.
    static func prints(_ letter: Character) -> Bool {
        guard letter.unicodeScalars.count == 1, let scalar = letter.unicodeScalars.first, scalar.value < 0x2e80 else { return false }
        switch scalar.properties.generalCategory {
        case .control, .format, .unassigned, .privateUse, .surrogate, .nonspacingMark, .enclosingMark, .spacingMark,
             .spaceSeparator, .lineSeparator, .paragraphSeparator: return false
        default: return true
        }
    }

    mutating func type(_ letter: Character, red: Bool) -> Move? {
        if letter == " " {
            if column >= Self.columns - Self.margin { return startLine() }
            column += 1
            return .spaced
        }
        guard Self.prints(letter) else { return nil }
        if column >= Self.columns, startLine() == .full { return .full }
        let below = marks.indices.filter { marks[$0].row == row && marks[$0].column == column }
        if below.count >= Self.deepest { marks.remove(at: below[0]) }
        marks.append(Mark(row: row, column: column, letter: String(letter), red: red))
        column += 1
        return .struck
    }

    mutating func startLine() -> Move {
        guard row < Self.rows - 1 else { return .full }
        row += 1
        column = 0
        return .returned
    }

    /// Reports whether there was room to step back.
    mutating func stepBack() -> Bool {
        guard column > 0 else { return false }
        column -= 1
        return true
    }

    /// The last letter typed in each place.
    var text: String {
        var lines = Array(repeating: Array(repeating: Character(" "), count: Self.columns), count: Self.rows)
        for mark in marks { lines[mark.row][mark.column] = mark.letter.first ?? " " }
        func trimmed(_ line: [Character]) -> String {
            String(line.prefix((line.lastIndex { $0 != " " } ?? -1) + 1))
        }
        let written = lines.map(trimmed)
        return written.prefix((written.lastIndex { !$0.isEmpty } ?? -1) + 1).joined(separator: "\n")
    }

    /// Whether a key pressed on the card should print a capital.
    var startsSentence: Bool { text.last.map { ".!?".contains($0) } ?? true }

    /// Whether a saved page still makes sense.
    var fits: Bool {
        (0..<Self.rows).contains(row) && (0...Self.columns).contains(column) && marks.count <= Self.rows * Self.columns * Self.deepest
            && marks.allSatisfy { mark in
                (0..<Self.rows).contains(mark.row) && (0..<Self.columns).contains(mark.column)
                    && mark.letter.count == 1 && mark.letter.first.map(Self.prints) == true
            }
    }
}

// MARK: - Sound

/// Clacks made from short bursts of noise, under the same switch as the small games.
@MainActor
enum TypeSound: String, CaseIterable {
    case key, space, line

    private nonisolated static let rate = 22_050.0
    static let bell = GameSound.Tune(notes: [2_093], voice: .bell, length: 1.2)
    /// Several of each, so quick typing doesn't cut the last clack short.
    private static var players: [TypeSound: [AVAudioPlayer]] = [:]
    private static var turn = 0

    static func play(_ sound: TypeSound) {
        guard UserDefaults.standard.object(forKey: GameSound.preference) as? Bool ?? true else { return }
        if players[sound] == nil {
            let data = GameSound.wave(samples(sound))
            players[sound] = (0..<(sound == .line ? 1 : 4)).compactMap { _ in try? AVAudioPlayer(data: data) }
        }
        guard let ready = players[sound], !ready.isEmpty else { return }
        turn += 1
        let player = ready[turn % ready.count]
        player.currentTime = 0
        player.play()
    }

    /// A start time, a loudness, a pitch and how quickly it dies away.
    private struct Knock {
        let at, level, pitch, fade: Double
    }

    private nonisolated static func knocks(_ sound: TypeSound) -> [Knock] {
        switch sound {
        case .key: return [Knock(at: 0, level: 0.5, pitch: 1_700, fade: 150), Knock(at: 0.012, level: 0.35, pitch: 420, fade: 90)]
        case .space: return [Knock(at: 0, level: 0.35, pitch: 600, fade: 110)]
        case .line:
            // The ratchet, then the carriage reaching its stop.
            var knocks: [Knock] = []
            for step in 0..<7 {
                let count = Double(step)
                knocks.append(Knock(at: count * 0.032, level: 0.14, pitch: 1_300 + count * 90, fade: 190))
            }
            knocks.append(Knock(at: 0.24, level: 0.5, pitch: 320, fade: 60))
            return knocks
        }
    }

    nonisolated static func samples(_ sound: TypeSound) -> [Int16] {
        let knocks: [Knock] = knocks(sound)
        let length: Double = (knocks.last?.at ?? 0) + 0.09
        var noise: UInt32 = 1
        return (0..<Int(length * rate)).map { (frame: Int) -> Int16 in
            let time: Double = Double(frame) / rate
            noise = noise &* 1_664_525 &+ 1_013_904_223
            let hiss: Double = Double(noise >> 16) / 32_768 - 1
            var value = 0.0
            for knock in knocks where time >= knock.at {
                let since: Double = time - knock.at
                let tone: Double = sin(2 * Double.pi * knock.pitch * since)
                let mix: Double = 0.6 * hiss + 0.4 * tone
                value += knock.level * exp(-since * knock.fade) * mix
            }
            let ending: Double = min(1, (length - time) * 200)
            let level: Double = max(-1, min(1, value * ending))
            return Int16(level * 32_767)
        }
    }
}

// MARK: - Session

/// One typewriter for the whole app. Its page stays in it between launches.
@MainActor
final class Typewriter: ObservableObject {
    static let shared = Typewriter()
    static let preference = "TypewriterPage"
    static let ribbonPreference = "TypewriterRed"

    struct Press: Equatable {
        /// The key in lower case, or a line break for Return.
        let key: Character
        let count: Int
    }

    @Published private(set) var page: TypedPage
    /// The page before **New Page**, until something is typed on the new one.
    @Published private(set) var last: TypedPage?
    @Published private(set) var red: Bool
    /// The page is out of the machine, to be kept or replaced.
    @Published var showsPage = false
    /// The key that is down.
    @Published private(set) var press: Press?
    private var presses = 0
    private var lift: Task<Void, Never>?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved: TypedPage? = PuzzleStore.read(Self.preference, from: defaults)
        page = saved.flatMap { $0.fits ? $0 : nil } ?? TypedPage()
        red = defaults.bool(forKey: Self.ribbonPreference)
    }

    func type(_ letter: Character) {
        guard !showsPage, let move = page.type(letter, red: red) else { return }
        settle(move, key: letter.lowercased().first ?? letter)
        if move == .struck, page.ringsBell { GameSound.play(TypeSound.bell) }
    }

    /// A key on the card, which has no Shift: sentences start with a capital by themselves.
    func tap(_ letter: Character) {
        type(page.startsSentence ? letter.uppercased().first ?? letter : letter)
    }

    func startLine() {
        guard !showsPage else { return }
        settle(page.startLine(), key: "\n")
    }

    func stepBack() {
        guard !showsPage, page.stepBack() else { return }
        TypeSound.play(.space)
        save()
    }

    func changeRibbon() {
        red.toggle()
        defaults.set(red, forKey: Self.ribbonPreference)
    }

    var canBringBack: Bool { page.isBlank && last != nil }

    func newOrBringBack() {
        if canBringBack, let old = last {
            page = old
            last = nil
        } else if !page.isBlank {
            last = page
            page = TypedPage()
        }
        showsPage = false
        TypeSound.play(.line)
        save()
    }

    /// The finished page, large enough to print.
    var picture: CGImage? { TypedSheet(page: page, size: .big, hint: false).picture(scale: 4) }

    private func settle(_ move: TypedPage.Move, key: Character) {
        switch move {
        case .struck: TypeSound.play(.key)
        case .spaced: TypeSound.play(.space)
        case .returned: TypeSound.play(.line)
        case .full:
            GameSound.play(TypeSound.bell)
            showsPage = true
            return
        }
        if move == .struck { last = nil }
        presses += 1
        press = Press(key: key, count: presses)
        lift?.cancel()
        lift = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(85))
            if !Task.isCancelled { self?.press = nil }
        }
        save()
    }

    private func save() { PuzzleStore.write(page, Self.preference, to: defaults) }
}

// MARK: - Drawing

/// Measurements in ordinary points, for a card at its usual size and at double size.
struct TypewriterSize: Equatable {
    let card: CGSize
    /// Where the paper disappears behind the header, where it meets the roller, and where the machine starts.
    let paperTop: CGFloat, paperEnd: CGFloat, top: CGFloat
    let roller: CGFloat
    let keys: [String]
    let key: CGFloat, across: CGFloat, down: CGFloat, firstRow: CGFloat, keyFont: CGFloat
    /// The bottom row: its center, height, side buttons' width, their distance from the edge and their text.
    let low: CGFloat, lowHeight: CGFloat, side: CGFloat, inset: CGFloat, sideFont: CGFloat
    let letter: CGSize
    let font: CGFloat
    /// Beside the text, and below the line being typed.
    let edge: CGFloat, gap: CGFloat
    /// How much larger than usual the machine's small parts are.
    let part: CGFloat

    static let usual = TypewriterSize(card: CGSize(width: 224, height: 140), paperTop: 25, paperEnd: 64, top: 69, roller: 10,
        keys: ["qwertyuiop", "asdfghjkl\n", ",zxcvbnm."], key: 16, across: 20.5, down: 17, firstRow: 80.5, keyFont: 11,
        low: 130.5, lowHeight: 13, side: 48, inset: 10, sideFont: 11,
        letter: CGSize(width: 6.5, height: 12), font: 11.5, edge: 13, gap: 3, part: 1)
    static let big = TypewriterSize(card: CGSize(width: 458, height: 290), paperTop: 25, paperEnd: 125, top: 131, roller: 17,
        keys: ["1234567890", "qwertyuiop", "asdfghjkl\n", ",zxcvbnm."], key: 26, across: 39, down: 29, firstRow: 153, keyFont: 15,
        low: 271.5, lowHeight: 18, side: 66, inset: 20, sideFont: 13,
        letter: CGSize(width: 10.5, height: 19), font: 18.5, edge: 20, gap: 5, part: 2)

    /// Above the first line.
    var head: CGFloat { letter.height * 0.6 }
    var sheet: CGSize {
        CGSize(width: letter.width * CGFloat(TypedPage.columns) + edge * 2, height: letter.height * (CGFloat(TypedPage.rows) + 1.2))
    }

    /// Where the page's corner is, so that the next letter meets the type at the middle of the card.
    func corner(_ page: TypedPage) -> CGPoint {
        CGPoint(x: card.width / 2 - edge - (CGFloat(page.column) + 0.5) * letter.width,
                y: paperEnd - gap - letter.height * CGFloat(page.row + 1) - head)
    }

    /// Every key and its center.
    var places: [(key: Character, at: CGPoint)] {
        keys.enumerated().flatMap { row, letters in
            letters.enumerated().map { column, key in
                (key, CGPoint(x: card.width / 2 + (CGFloat(column) - CGFloat(letters.count - 1) / 2) * across, y: firstRow + CGFloat(row) * down))
            }
        }
    }
}

enum TypewriterFont {
    static let name = "SpecialElite-Regular"
    /// The bundled typeface, made known to this app only.
    static let ready: Bool = {
        guard let url = Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()

    static func font(_ size: CGFloat) -> Font {
        ready ? .custom(name, fixedSize: size) : .system(size: size, design: .monospaced)
    }

    static func pictureFont(_ size: CGFloat) -> NSFont {
        (ready ? NSFont(name: name, size: size) : nil) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
    }
}

/// The page and its letters, each a little out of line.
struct TypedSheet: View, Equatable {
    let page: TypedPage
    let size: TypewriterSize
    var hint = true

    var body: some View {
        Canvas { context, _ in
            context.fill(Path(CGRect(origin: .zero, size: size.sheet)), with: .color(CardArtwork.color(0xfffaf0)))
            let font = TypewriterFont.font(size.font)
            if hint, page.isBlank {
                context.draw(Text("Click to type").font(font).foregroundStyle(CardArtwork.color(0x77705f)),
                             at: CGPoint(x: size.edge, y: size.head + size.letter.height / 2), anchor: .leading)
            }
            for (index, mark) in page.marks.enumerated() {
                let ink: Print = print(mark, index)
                var copy = context
                copy.opacity = ink.opacity
                copy.translateBy(x: ink.at.x, y: ink.at.y)
                copy.rotate(by: .degrees(ink.tilt))
                copy.draw(Text(mark.letter).font(font).foregroundStyle(CardArtwork.color(ink.color)), at: .zero)
            }
        }
        .frame(width: size.sheet.width, height: size.sheet.height)
    }

    /// The same sheet as a picture. Drawn without SwiftUI's renderer, which needs a graphics processor and stops the app on a Mac without one.
    func picture(scale: CGFloat) -> CGImage? {
        let width = Int((size.sheet.width * scale).rounded(.up)), height = Int((size.sheet.height * scale).rounded(.up))
        guard let context = Bitmap.context(width, height) else { return nil }
        context.setFillColor(Bitmap.color(0xfffaf0))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        let font: NSFont = TypewriterFont.pictureFont(size.font)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        for (index, mark) in page.marks.enumerated() {
            let ink: Print = print(mark, index)
            let color: NSColor = NSColor(cgColor: Bitmap.color(ink.color, CGFloat(ink.opacity))) ?? .black
            let letter = NSAttributedString(string: mark.letter, attributes: [.font: font, .foregroundColor: color])
            let room: CGSize = letter.size()
            context.saveGState()
            context.translateBy(x: ink.at.x, y: ink.at.y)
            context.rotate(by: CGFloat(ink.tilt) * CGFloat.pi / 180)
            // From the baseline, because the measured height is rounded up.
            letter.draw(with: CGRect(x: -room.width / 2, y: (font.ascender + font.descender) / 2, width: 0, height: 0), options: [])
            context.restoreGState()
        }
        return context.makeImage()
    }

    private struct Print {
        /// The middle of the letter.
        let at: CGPoint
        let tilt: Double, opacity: Double
        let color: UInt32
    }

    /// Where and how strongly a letter lands.
    private func print(_ mark: TypedPage.Mark, _ index: Int) -> Print {
        let chance: Double = Self.chance(mark, index)
        let drop: Double = (chance * 10).truncatingRemainder(dividingBy: 1) * 0.07
        let x: CGFloat = size.edge + (CGFloat(mark.column) + 0.5) * size.letter.width
        let y: CGFloat = size.head + (CGFloat(mark.row) + 0.5) * size.letter.height
        return Print(at: CGPoint(x: x, y: y + CGFloat(drop) * size.font), tilt: (chance - 0.5) * 3, opacity: 0.8 + chance * 0.2,
                     color: mark.red ? 0xc2261d : 0x22252b)
    }

    /// From 0 to 1, and the same each time the letter is drawn.
    private static func chance(_ mark: TypedPage.Mark, _ index: Int) -> Double {
        let code = Double(mark.letter.unicodeScalars.first?.value ?? 0)
        return abs(sin(Double(mark.row) * 91.7 + Double(mark.column) * 37.3 + code * 7.1 + Double(index % 7) * 3.3))
    }
}

/// The painted case, with the type resting in its basket.
private struct TypewriterCase: View {
    let size: TypewriterSize

    var body: some View {
        Canvas { context, _ in
            let width = size.card.width, height = size.card.height, top = size.top, part = size.part
            let flare: CGFloat = size.part > 1 ? 15 : 7, bend: CGFloat = size.part > 1 ? 27 : 15
            let shell = Path { path in
                path.move(to: CGPoint(x: flare + bend, y: top))
                path.addLine(to: CGPoint(x: width - flare - bend, y: top))
                path.addQuadCurve(to: CGPoint(x: width - flare + 2, y: top + bend), control: CGPoint(x: width - flare, y: top))
                path.addLine(to: CGPoint(x: width, y: height))
                path.addLine(to: CGPoint(x: 0, y: height))
                path.addLine(to: CGPoint(x: flare - 2, y: top + bend))
                path.addQuadCurve(to: CGPoint(x: flare + bend, y: top), control: CGPoint(x: flare, y: top))
            }
            let paint = Gradient(stops: [.init(color: CardArtwork.color(0x2f979a), location: 0), .init(color: CardArtwork.color(0x1c7579), location: 0.12),
                                         .init(color: CardArtwork.color(0x0f5054), location: 1)])
            context.fill(shell, with: .linearGradient(paint, startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: height)))
            context.stroke(Path { $0.move(to: CGPoint(x: flare + bend, y: top + 0.75)); $0.addLine(to: CGPoint(x: width - flare - bend, y: top + 0.75)) },
                           with: .color(CardArtwork.color(0x7fd0cf)), lineWidth: 1.5)
            let middle = width / 2
            context.fill(Path { path in
                path.move(to: CGPoint(x: middle - 22 * part, y: top))
                path.addQuadCurve(to: CGPoint(x: middle + 22 * part, y: top), control: CGPoint(x: middle, y: top + 17 * part))
            }, with: .color(CardArtwork.color(0x0b2c2f)))
            for bar in -4...4 {
                let side = CGFloat(bar)
                context.stroke(Path { path in
                    path.move(to: CGPoint(x: middle + side * 4 * part, y: top + (6.5 - abs(side) * 1.15) * part))
                    path.addLine(to: CGPoint(x: middle + side * 1.5 * part, y: top + 0.5))
                }, with: .color(CardArtwork.color(0x8fa3a5)), lineWidth: 0.8 * part)
            }
            context.translateBy(x: middle - 11 * part, y: size.paperEnd + 0.5)
            context.scaleBy(x: part / 2, y: part / 2)
            let guide = Path(drawing: "M1 13L10 3H17L19 7H25L27 3H34L43 13Z")
            context.fill(guide, with: .color(CardArtwork.color(0xc9d2d3)))
            context.stroke(guide, with: .color(CardArtwork.color(0x56666a)), lineWidth: 1)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct TypewriterRoller: View {
    let size: TypewriterSize

    var body: some View {
        let knob = Rectangle().fill(CardArtwork.color(0x2b3335))
            .overlay { VStack(spacing: size.part) { ForEach(0..<3, id: \.self) { _ in CardArtwork.color(0x4d575a).frame(height: size.part * 0.8) } } }
            .clipShape(RoundedRectangle(cornerRadius: 2.5))
            .frame(width: 9 * size.part, height: size.roller * 0.8)
        HStack(spacing: 0) {
            knob
            RoundedRectangle(cornerRadius: 2)
                .fill(LinearGradient(stops: [.init(color: CardArtwork.color(0x5b6466), location: 0), .init(color: CardArtwork.color(0x23292b), location: 0.35),
                                             .init(color: CardArtwork.color(0x0f1314), location: 1)], startPoint: .top, endPoint: .bottom))
                .frame(width: size.sheet.width + 8, height: size.roller)
            knob
        }
        .fixedSize().accessibilityHidden(true)
    }
}

// MARK: - Card

struct TypewriterCard: View {
    let keepOpen: () -> Void
    @ObservedObject private var machine = Typewriter.shared
    @StateObject private var keys = PuzzleKeys()
    @State private var copied = 0
    @State private var showsCopied = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.cardExtraHeight) private var extra
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }
    private var size: TypewriterSize { scale.big ? .big : .usual }
    private var ink: Color { CardArtwork.puzzleInk(.typewriter) }

    var body: some View {
        Group { if machine.showsPage { finished } else { typing } }
            .frame(width: size.card.width, height: size.card.height, alignment: .topLeading)
            // Laid out in ordinary points, then fitted to the card's own.
            .scaleEffect(scale.point, anchor: .topLeading)
            .frame(width: scale(size.card.width), height: scale(size.card.height), alignment: .topLeading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .buttonStyle(.card)
            .behindHeader()
            .onChange(of: machine.showsPage) { if machine.showsPage { keys.release() } }
            .task(id: copied) {
                guard copied > 0 else { return }
                showsCopied = true
                try? await Task.sleep(for: .seconds(1.5))
                if !Task.isCancelled { showsCopied = false }
            }
    }

    private func take() {
        keepOpen()
        keys.take()
    }

    /// Reports whether it used the key.
    private func press(_ event: NSEvent) -> Bool {
        switch event.keyCode {
        case KeyCode.returnKey, KeyCode.enter: machine.startLine()
        case 51, 117: if event.keyCode == 51 { machine.stepBack() }
        case KeyCode.tab, KeyCode.escape: return false
        default:
            guard let typed = event.characters, !typed.isEmpty else { return true }
            guard typed.allSatisfy({ $0 == " " || TypedPage.prints($0) }) else { return false }
            typed.forEach(machine.type)
        }
        return true
    }

    private var typing: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle()).onTapGesture(perform: take).padding(.top, 30)
            paper
            TypewriterCase(size: size)
            hammer
            ForEach(size.places, id: \.key) { place in key(place.key).position(place.at) }
            lowRow
        }
        .background { PuzzleKeyCatcher(keys: keys, typed: press) { _ in } }
    }

    private var slide: Animation? {
        guard motion, !reducedMotion else { return nil }
        return machine.press?.key == "\n" || machine.page.column == 0 ? .easeOut(duration: 0.32) : .linear(duration: 0.055)
    }

    private var paper: some View {
        let corner: CGPoint = size.corner(machine.page)
        return ZStack(alignment: .topLeading) {
            TypedSheet(page: machine.page, size: size).equatable()
                .shadow(color: CardArtwork.color(0x281900).opacity(0.3), radius: 2, y: 1)
                .offset(y: corner.y - size.paperTop)
                .frame(width: size.sheet.width, height: size.paperEnd - size.paperTop + 2, alignment: .topLeading)
                .mask { Rectangle().padding(.horizontal, -8) }
                .offset(y: size.paperTop)
            TypewriterRoller(size: size).offset(x: -4 - 9 * size.part, y: size.paperEnd - size.roller * 0.3)
        }
        .offset(x: corner.x)
        .animation(slide, value: corner)
        .frame(width: size.card.width, height: size.card.height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore).accessibilityLabel("Typed page")
        .accessibilityValue(machine.page.isBlank ? "Blank" : machine.page.text)
    }

    /// The type that swings up to meet the paper.
    @ViewBuilder private var hammer: some View {
        if let press = machine.press, press.key != "\n", press.key != " " {
            let head: CGFloat = size.paperEnd - size.letter.height - size.gap
            let length: CGFloat = size.top + 7 * size.part - head
            RoundedRectangle(cornerRadius: 1.5)
                .fill(LinearGradient(stops: [.init(color: CardArtwork.color(0xe6ecec), location: 0.3), .init(color: CardArtwork.color(0x7c8d90), location: 0.3)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 4 * size.part, height: length)
                .rotationEffect(.degrees(Double((press.count * 37) % 30 - 15) * 0.35), anchor: .bottom)
                .position(x: size.card.width / 2, y: head + length / 2)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private func key(_ letter: Character) -> some View {
        let line: Bool = letter == "\n"
        let down: Bool = machine.press?.key == letter
        let name: String = switch letter { case "\n": "Return"; case ",": "Comma"; case ".": "Period"; default: letter.uppercased() }
        return Button {
            take()
            if line { machine.startLine() } else { machine.tap(letter) }
        } label: {
            ZStack {
                Circle().fill(CardArtwork.color(0x072f32)).offset(y: down ? 1 : 1.5 * size.part)
                Circle().fill(CardArtwork.color(line ? 0xc2341f : 0x1b1f22))
                    .overlay { Circle().strokeBorder(CardArtwork.color(0xd5dcdc), lineWidth: size.part > 1 ? 1.6 : 1) }
                    .overlay {
                        Group {
                            if line { Image(systemName: "return").font(.system(size: size.keyFont - 2, weight: .bold)) }
                            else { Text(letter.uppercased()).font(.system(size: size.keyFont, weight: .bold)) }
                        }
                        .foregroundStyle(CardArtwork.color(0xfff8e6))
                    }
                    .offset(y: down ? size.part : 0)
            }
            .frame(width: size.key, height: size.key)
            .frame(width: size.across, height: size.down).contentShape(Rectangle())
        }
        .accessibilityLabel(name)
    }

    private var lowRow: some View {
        let down: Bool = machine.press?.key == " "
        return HStack(spacing: size.part > 1 ? 9 : 5) {
            sideButton { machine.changeRibbon() } label: {
                HStack(spacing: size.part > 1 ? 5 : 3) {
                    Circle().fill(CardArtwork.color(machine.red ? 0xc2261d : 0x22252b)).overlay { Circle().strokeBorder(.white, lineWidth: 1) }
                        .frame(width: size.sideFont - 3, height: size.sideFont - 3)
                    Text(machine.red ? "Red" : "Black")
                }
            }
            .help("Change the ribbon’s color").accessibilityLabel("Ribbon").accessibilityValue(machine.red ? "Red" : "Black")
            Button {
                take()
                machine.type(" ")
            } label: {
                // Two filled shapes, because a stroked capsule leaves stray ticks at its ends when the card is enlarged.
                Capsule().fill(CardArtwork.color(0xd5dcdc))
                    .overlay {
                        Capsule().fill(LinearGradient(colors: [CardArtwork.color(0x3b4145), CardArtwork.color(0x1b1f22)], startPoint: .top, endPoint: .bottom))
                            .padding(1)
                    }
                    .padding(.bottom, 1.5).offset(y: down ? 1 : 0).contentShape(Rectangle())
            }
            .accessibilityLabel("Space")
            sideButton { machine.showsPage = true } label: { Text("Page") }
                .help("Copy or save the page, or start another")
        }
        .frame(height: size.lowHeight).padding(.horizontal, size.inset)
        .frame(width: size.card.width).position(x: size.card.width / 2, y: size.low)
    }

    private func sideButton<Label: View>(action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label().font(.system(size: size.sideFont, weight: .bold)).lineLimit(1).fixedSize().foregroundStyle(.white)
                .frame(width: size.side, height: size.lowHeight)
                .background(CardArtwork.color(0x0b3c40), in: RoundedRectangle(cornerRadius: 4.5)).contentShape(Rectangle())
        }
    }

    // MARK: The page, out of the machine

    private var finished: some View {
        let room: CGFloat = size.card.height - 25 - 11
        let fit: CGFloat = room / size.sheet.height
        return HStack(alignment: .top, spacing: 0) {
            GameSoundButton().foregroundStyle(ink).frame(maxHeight: .infinity, alignment: .bottom)
            Spacer(minLength: 0)
            TypedSheet(page: machine.page, size: size, hint: false).equatable()
                .scaleEffect(fit, anchor: .topLeading)
                .frame(width: size.sheet.width * fit, height: room, alignment: .topLeading)
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                .accessibilityElement(children: .ignore).accessibilityLabel("Typed page")
                .accessibilityValue(machine.page.isBlank ? "Blank" : machine.page.text)
            Spacer(minLength: 0)
            choices.frame(width: 96)
        }
        .padding(.top, 25).padding(.bottom, 11).padding(.horizontal, 9)
    }

    private var choices: some View {
        let blank: Bool = machine.page.isBlank
        let returns: Bool = machine.canBringBack
        return VStack(spacing: 4) {
            Button {
                NSPasteboard.general.clearContents()
                if NSPasteboard.general.setString(machine.page.text, forType: .string) { copied += 1 }
            } label: { choice(showsCopied ? "Copied" : "Copy Text", filled: true) }
                .disabled(blank)
            PictureMenu(name: "Typed page", title: "Save Picture", keepOpen: keepOpen) { machine.picture }
                .foregroundStyle(ink).frame(height: 23)
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(ink.opacity(blank ? 0.5 : 1), lineWidth: 1).allowsHitTesting(false) }
                .disabled(blank)
            Button { machine.newOrBringBack() } label: { choice(returns ? "Bring Back" : "New Page") }
                .disabled(blank && !returns)
                .help(returns ? "Bring back the page that New Page replaced" : "Start a new page. You can bring this one back until you type on it.")
            Button { machine.showsPage = false } label: { choice("Keep Typing") }
        }
    }

    private func choice(_ title: String, filled: Bool = false) -> some View {
        // The filled button's text takes the color of the card behind it.
        let light: Bool = CardLayout.override(.typewriter)?.usesPanelStyle == false
        return Text(title).font(.system(size: 11.5, weight: .bold)).lineLimit(1)
            .foregroundStyle(filled ? CardArtwork.color(light ? 0x3a2204 : 0xf2b63c) : ink)
            .frame(maxWidth: .infinity).frame(height: 23)
            .background(filled ? ink : .clear, in: RoundedRectangle(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(ink, lineWidth: 1) }
            .contentShape(Rectangle())
    }
}
