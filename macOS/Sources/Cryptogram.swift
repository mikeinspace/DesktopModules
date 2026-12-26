import SwiftUI

/// A short saying in which every letter stands for another one.
struct Cryptogram: Equatable, Codable {
    static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)

    let text: String
    /// The code letter for each letter of the alphabet.
    let key: String
    /// From a true letter to the letter the player gave it.
    private(set) var guesses: [String: String]
    private(set) var at: String

    init(text: String, key: String, guesses: [String: String]) {
        self.text = text
        self.key = key
        self.guesses = guesses
        at = ""
        at = letters.first { guesses[$0] == nil } ?? letters.first ?? ""
    }

    /// A code in which no letter stands for itself.
    static func makeKey<Source: RandomNumberGenerator>(using source: inout Source) -> String {
        while true {
            let key = alphabet.shuffled(using: &source)
            if zip(key, alphabet).allSatisfy({ $0 != $1 }) { return key.joined() }
        }
    }

    /// Starts with a few letters filled in: two, or three in a saying with many.
    static func deal<Source: RandomNumberGenerator>(_ sayings: [String], after last: String?, using source: inout Source) -> Cryptogram? {
        guard let text = sayings.filter({ $0 != last }).randomElement(using: &source) else { return nil }
        let letters = letters(in: text)
        let given = letters.shuffled(using: &source).prefix(letters.count > 10 ? 3 : 2)
        return Cryptogram(text: text, key: makeKey(using: &source), guesses: Dictionary(uniqueKeysWithValues: given.map { ($0, $0) }))
    }

    static func letters(in text: String) -> [String] {
        var seen = Set<String>()
        return text.map(String.init).filter { alphabet.contains($0) && seen.insert($0).inserted }
    }

    /// Whether saved progress still makes sense.
    func fits(_ sayings: [String]) -> Bool {
        sayings.contains(text) && key.map(String.init).sorted() == Self.alphabet && letters.contains(at)
            && guesses.allSatisfy { letters.contains($0.key) && Self.alphabet.contains($0.value) } && Set(guesses.values).count == guesses.count
    }

    var letters: [String] { Self.letters(in: text) }
    var rows: [[String]] { text.split(separator: "|").map { $0.map(String.init) } }
    var left: Int { letters.filter { guesses[$0] == nil }.count }
    var solved: Bool { letters.allSatisfy { guesses[$0] == $0 } }

    func code(_ letter: String) -> String {
        guard let place = Self.alphabet.firstIndex(of: letter), key.count == Self.alphabet.count else { return "" }
        return String(Array(key)[place])
    }

    mutating func pick(_ letter: String) { if letters.contains(letter) { at = letter } }

    /// A letter can stand for only one code, so it leaves the one that had it.
    mutating func put(_ guess: String) {
        guard !solved else { return }
        for (letter, other) in guesses where other == guess { guesses[letter] = nil }
        guesses[at] = guess
        let letters = letters
        guard let place = letters.firstIndex(of: at) else { return }
        at = (letters[(place + 1)...] + letters[..<place]).first { guesses[$0] == nil } ?? at
    }

    mutating func erase() { if !solved { guesses[at] = nil } }

    mutating func move(_ step: Int) {
        let letters = letters
        guard let place = letters.firstIndex(of: at) else { return }
        at = letters[(place + step + letters.count) % letters.count]
    }

    mutating func hint() {
        if guesses[at] == at, let next = letters.first(where: { guesses[$0] != $0 }) { at = next }
        put(at)
    }
}

@MainActor
final class CryptogramSession: ObservableObject {
    static let shared = CryptogramSession()
    static let preference = "Cryptogram"
    @Published private(set) var game: Cryptogram
    private let defaults: UserDefaults
    private let sayings: [String]

    init(defaults: UserDefaults = .standard, sayings: [String] = PuzzleSet.shared.sayings) {
        self.defaults = defaults
        self.sayings = sayings
        let saved: Cryptogram? = PuzzleStore.read(Self.preference, from: defaults)
        var source = SystemRandomNumberGenerator()
        game = saved.flatMap { $0.fits(sayings) ? $0 : nil } ?? Cryptogram.deal(sayings, after: nil, using: &source)
            ?? Cryptogram(text: "", key: "", guesses: [:])
    }

    func restart() {
        var source = SystemRandomNumberGenerator()
        if let next = Cryptogram.deal(sayings, after: game.text, using: &source) { change { $0 = next } }
    }

    func pick(_ letter: String) { game.pick(letter) }
    func hint() { change { $0.hint() } }

    func press(_ key: PuzzleKey) {
        guard !game.solved else { return }
        switch key {
        case .letter(let letter): change { $0.put(String(letter)) }
        case .erase: change { $0.erase() }
        case .move(let dx, let dy): game.move(dx + dy)
        case .digit: break
        }
    }

    private func change(_ edit: (inout Cryptogram) -> Void) {
        let before = game.solved
        edit(&game)
        PuzzleStore.write(game, Self.preference, to: defaults)
        if game.solved, !before { GameSound.play(.puzzleSolved) }
    }
}

struct CryptogramCard: View {
    let keepOpen: () -> Void
    @ObservedObject private var session = CryptogramSession.shared
    @StateObject private var keys = PuzzleKeys()
    @Environment(\.cardExtraHeight) private var extra
    private let pale = CardArtwork.color(0xf1f3e4)
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }
    private var game: Cryptogram { session.game }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: scale(scale.big ? 8 : 4)) {
                ForEach(game.rows.indices, id: \.self) { strip(game.rows[$0]) }
            }
            .background { PuzzleKeyCatcher(keys: keys) { session.press($0) } }
            Spacer(minLength: 0)
            if scale.big {
                letterKeys
                Spacer(minLength: 0)
            }
            controls
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(pale)
        .buttonStyle(.card)
        .padding(.horizontal, scale(9)).padding(.bottom, scale(8))
        .onChange(of: game.solved) { if game.solved { keys.release() } }
    }

    private func strip(_ row: [String]) -> some View {
        let width: CGFloat = scale(scale.big ? min(33, 428 / CGFloat(max(1, row.count))) : min(15.5, 202 / CGFloat(max(1, row.count))))
        return HStack(spacing: 0) {
            ForEach(row.indices, id: \.self) { index in
                if row[index] == " " { Color.clear.frame(width: width, height: 1) } else { cell(row[index], width: width) }
            }
        }
        .padding(.horizontal, scale(scale.big ? 5 : 2)).padding(.vertical, scale(scale.big ? 4 : 2))
        // Only the paper casts a shadow, so the letters stay sharp.
        .background {
            RoundedRectangle(cornerRadius: scale(scale.big ? 5 : 3)).fill(CardArtwork.color(0xf6efd6))
                .shadow(color: .black.opacity(0.35), radius: scale(1.5), y: scale(1))
        }
    }

    private func cell(_ letter: String, width: CGFloat) -> some View {
        let guess: String = game.guesses[letter] ?? ""
        let chosen: Bool = !game.solved && letter == game.at
        return Button {
            guard !game.solved else { return }
            session.pick(letter)
            keepOpen()
            keys.take()
        } label: {
            VStack(spacing: 0) {
                Text(guess).font(scale.font(scale.big ? 27 : 13.5, .bold))
                    .foregroundStyle(CardArtwork.color(game.solved ? 0x1f6b2e : 0x1d2312))
                    .frame(height: scale(scale.big ? 34 : 16))
                Rectangle().fill(CardArtwork.color(0x6d6a55)).frame(width: width * 0.8, height: scale(scale.big ? 2 : 1))
                Text(game.code(letter)).font(scale.font(scale.big ? 18 : 11, .semibold, design: .monospaced))
                    .foregroundStyle(CardArtwork.color(0x5b563f))
                    .frame(height: scale(scale.big ? 28 : 14))
            }
            .frame(width: width)
            .background(chosen ? CardArtwork.color(0xf3c55b) : .clear, in: RoundedRectangle(cornerRadius: scale(scale.big ? 4 : 2.5)))
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Code \(game.code(letter)), " + (guess.isEmpty ? "no guess" : "guess \(guess)"))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private var letterKeys: some View {
        let used = Set(game.guesses.values)
        return VStack(spacing: scale(4)) {
            ForEach([0, 13], id: \.self) { start in
                HStack(spacing: scale(4)) {
                    ForEach(Cryptogram.alphabet[start..<start + 13], id: \.self) { letter in letterKey(letter, used: used.contains(letter)) }
                }
            }
        }
    }

    private func letterKey(_ letter: String, used: Bool) -> some View {
        Button { session.press(.letter(Character(letter))) } label: {
            Text(letter).font(scale.font(13, .bold)).foregroundStyle(CardArtwork.color(used ? 0xaab596 : 0x1d2312))
                .frame(maxWidth: .infinity).frame(height: scale(24))
                .background(CardArtwork.color(used ? 0x28331f : 0xe4ead2), in: RoundedRectangle(cornerRadius: scale(5)))
                .contentShape(Rectangle())
        }
        .accessibilityLabel(letter + (used ? ", used" : ""))
    }

    private var status: String {
        if game.solved { return "Solved!" }
        return game.left == 0 ? "Not quite yet" : "\(game.left) letter\(game.left == 1 ? "" : "s") left"
    }

    private var controls: some View {
        HStack(spacing: scale(scale.big ? 6 : 4)) {
            Text(status).font(scale.font(scale.big ? 13 : 11, .medium)).lineLimit(1)
            Spacer(minLength: 0)
            PuzzleButton(title: "Hint", ink: 0xffffff, paper: 0x55683a, scale: scale, height: scale.big ? 26 : 22, width: scale.big ? 65 : 42) { session.hint() }
                .disabled(game.solved).opacity(game.solved ? 0.5 : 1).help("Fill in the selected letter")
            PuzzleButton(title: "New", ink: 0x28301b, paper: 0xf3c55b, scale: scale, height: scale.big ? 26 : 22, width: scale.big ? 65 : 42) { session.restart() }
                .help("Start another saying")
        }
    }
}
