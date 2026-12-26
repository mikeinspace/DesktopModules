import SwiftUI

/// A 5 by 5 crossword. The web app has the same puzzles on the same days.
struct MiniCrossword: Equatable {
    static let side = 5

    struct Entry: Equatable {
        let number: Int
        let across: Bool
        let cells: [Int]
        let word: String
        var title: String { "\(number) " + (across ? "Across" : "Down") }
    }

    let grid: [Character]
    /// All the Across answers, then Down.
    let entries: [Entry]
    private(set) var letters: [Character?]
    private(set) var wrong: Set<Int> = []
    private(set) var entry = 0
    private(set) var cell = 0

    init(_ text: String, letters saved: [String] = []) {
        let grid = Array(text)
        self.grid = grid
        entries = Self.entries(grid)
        letters = grid.indices.map { index in
            guard grid[index] != "#", saved.indices.contains(index), saved[index].count == 1, let letter = saved[index].first,
                  ("A"..."Z").contains(letter) else { return nil }
            return letter
        }
        choose(0)
    }

    /// The puzzle for a local date, such as 2026-12-26.
    static func index(day: String, count: Int) -> Int {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard count > 0, parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return 0 }
        return max(0, Int((date.timeIntervalSince1970 / 86_400).rounded())) % count
    }

    private static func entries(_ grid: [Character]) -> [Entry] {
        func open(_ x: Int, _ y: Int) -> Bool {
            (0..<side).contains(x) && (0..<side).contains(y) && grid.indices.contains(y * side + x) && grid[y * side + x] != "#"
        }
        var found: [Entry] = []
        var number = 0
        for y in 0..<side {
            for x in 0..<side where open(x, y) {
                let across: Bool = !open(x - 1, y) && open(x + 1, y)
                let down: Bool = !open(x, y - 1) && open(x, y + 1)
                if across || down { number += 1 }
                for (starts, dx, dy) in [(across, 1, 0), (down, 0, 1)] where starts {
                    let cells: [Int] = (0..<side).prefix { open(x + $0 * dx, y + $0 * dy) }.map { (y + $0 * dy) * side + x + $0 * dx }
                    found.append(Entry(number: number, across: dx == 1, cells: cells, word: String(cells.map { grid[$0] })))
                }
            }
        }
        return found.filter(\.across) + found.filter { !$0.across }
    }

    var current: Entry? { entries.indices.contains(entry) ? entries[entry] : nil }
    var solved: Bool { !entries.isEmpty && grid.indices.allSatisfy { grid[$0] == "#" || letters[$0] == grid[$0] } }
    var number: [Int: Int] { Dictionary(entries.map { ($0.cells[0], $0.number) }, uniquingKeysWith: { first, _ in first }) }

    /// Goes to a clue's first empty square.
    mutating func choose(_ index: Int) {
        guard !entries.isEmpty else { return }
        entry = (index + entries.count) % entries.count
        let cells = entries[entry].cells
        cell = cells.first { letters[$0] == nil } ?? cells[0]
    }

    /// Picking the same square again turns from Across to Down.
    mutating func pick(_ index: Int) {
        let here = entries.indices.filter { entries[$0].cells.contains(index) }
        guard let first = here.first else { return }
        if index == cell { entry = here.first { $0 != entry } ?? entry }
        else if !here.contains(entry) { entry = first }
        cell = index
    }

    mutating func put(_ letter: Character) {
        guard !solved, let cells = current?.cells, let place = cells.firstIndex(of: cell) else { return }
        letters[cell] = letter
        wrong.remove(cell)
        cell = cells[min(place + 1, cells.count - 1)]
    }

    mutating func erase() {
        guard !solved, let cells = current?.cells, let place = cells.firstIndex(of: cell) else { return }
        if letters[cell] == nil { cell = cells[max(0, place - 1)] }
        letters[cell] = nil
        wrong.remove(cell)
    }

    mutating func move(_ dx: Int, _ dy: Int) {
        let x = cell % Self.side + dx, y = cell / Self.side + dy
        guard (0..<Self.side).contains(x), (0..<Self.side).contains(y), grid[y * Self.side + x] != "#" else { return }
        cell = y * Self.side + x
        let here = entries.indices.filter { entries[$0].cells.contains(cell) }
        entry = here.first { entries[$0].across == (dx != 0) } ?? here.first ?? entry
    }

    mutating func reveal() {
        if grid.indices.contains(cell) { put(grid[cell]) }
    }

    mutating func check() {
        wrong = Set(letters.indices.filter { letters[$0] != nil && letters[$0] != grid[$0] })
    }
}

@MainActor
final class CrosswordSession: ObservableObject {
    static let shared = CrosswordSession()
    static let preference = "MiniCrossword"
    private struct Saved: Codable {
        let day: String
        let letters: [String]
    }

    @Published private(set) var game = MiniCrossword("")
    /// What Check found, for a moment.
    @Published private(set) var verdict: String?
    private(set) var day = ""
    private let defaults: UserDefaults
    private let puzzles: PuzzleSet
    private var fading: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, puzzles: PuzzleSet = .shared) {
        self.defaults = defaults
        self.puzzles = puzzles
    }

    func open(day: String) {
        guard day != self.day, !puzzles.grids.isEmpty else { return }
        self.day = day
        let saved: Saved? = PuzzleStore.read(Self.preference, from: defaults)
        let grid = puzzles.grids[MiniCrossword.index(day: day, count: puzzles.grids.count)]
        game = MiniCrossword(grid, letters: saved?.day == day ? saved?.letters ?? [] : [])
        say(nil)
    }

    func clue(_ entry: MiniCrossword.Entry) -> String { puzzles.clues[entry.word] ?? "" }
    func pick(_ cell: Int) { game.pick(cell) }
    func choose(_ entry: Int) { game.choose(entry) }

    func press(_ key: PuzzleKey) {
        guard !game.solved else { return }
        switch key {
        case .letter(let letter): change { $0.put(letter) }
        case .erase: change { $0.erase() }
        case .move(let dx, let dy): game.move(dx, dy)
        case .digit: break
        }
    }

    func reveal() { change { $0.reveal() } }

    func check() {
        game.check()
        say(game.wrong.isEmpty ? "All good" : "\(game.wrong.count) wrong")
    }

    private func change(_ edit: (inout MiniCrossword) -> Void) {
        let before = game.solved
        edit(&game)
        say(nil)
        PuzzleStore.write(Saved(day: day, letters: game.letters.map { $0.map(String.init) ?? "" }), Self.preference, to: defaults)
        if game.solved, !before { GameSound.play(.puzzleSolved) }
    }

    private func say(_ words: String?) {
        fading?.cancel()
        verdict = words
        guard words != nil else { return }
        fading = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.2))
            if !Task.isCancelled { self?.verdict = nil }
        }
    }
}

struct MiniCrosswordCard: View {
    let now: Date
    let keepOpen: () -> Void
    @ObservedObject private var session = CrosswordSession.shared
    @StateObject private var keys = PuzzleKeys()
    @Environment(\.cardExtraHeight) private var extra
    private let ink = CardArtwork.color(0x15181c)
    private var scale: PuzzleScale { PuzzleScale(extra: extra) }
    private var game: MiniCrossword { session.game }

    var body: some View {
        HStack(alignment: .top, spacing: scale(scale.big ? 12 : 7)) {
            board
            if scale.big { clueLists } else { clue }
        }
        .foregroundStyle(CardArtwork.puzzleInk(.crossword))
        .buttonStyle(.card)
        .padding(.horizontal, scale(9)).padding(.bottom, scale(8))
        .onChange(of: CalendarDay.key(now), initial: true) { session.open(day: CalendarDay.key(now)) }
        .onChange(of: game.solved) { if game.solved { keys.release() } }
    }

    private var board: some View {
        let side: CGFloat = scale(scale.big ? 248 : 102)
        let edge: CGFloat = scale(1)
        let cell: CGFloat = (side - 2 * edge) / CGFloat(MiniCrossword.side)
        let numbers: [Int: Int] = scale.big ? game.number : [:]
        return VStack(spacing: 0) {
            ForEach(0..<MiniCrossword.side, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<MiniCrossword.side, id: \.self) { column in
                        square(row * MiniCrossword.side + column, side: cell, number: numbers[row * MiniCrossword.side + column])
                    }
                }
            }
        }
        .padding(edge)
        .background(ink)
        .clipShape(RoundedRectangle(cornerRadius: scale(scale.big ? 8 : 5)))
        .background { PuzzleKeyCatcher(keys: keys) { session.press($0) } }
    }

    @ViewBuilder private func square(_ index: Int, side: CGFloat, number: Int?) -> some View {
        if game.grid.indices.contains(index), game.grid[index] != "#" {
            let wrong: Bool = game.wrong.contains(index)
            let letter: String = game.letters[index].map(String.init) ?? ""
            Button {
                guard !game.solved else { return }
                session.pick(index)
                keepOpen()
                keys.take()
            } label: {
                Text(letter).font(scale.font(scale.big ? 30 : 13.5, .bold)).strikethrough(wrong)
                    .foregroundStyle(wrong ? CardArtwork.color(0xc4161c) : ink)
                    .offset(y: scale.big ? scale(4) : 0)
                    .frame(width: side, height: side)
                    .background(CardArtwork.color(paper(index)))
                    .overlay { Rectangle().strokeBorder(ink, lineWidth: scale(0.5)) }
                    .overlay(alignment: .topLeading) {
                        if let number { Text("\(number)").font(scale.font(12, .semibold)).foregroundStyle(ink).padding(.leading, scale(4)).padding(.top, scale(2)) }
                    }
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Row \(index / MiniCrossword.side + 1), column \(index % MiniCrossword.side + 1), " + (letter.isEmpty ? "empty" : letter) + (wrong ? ", wrong" : ""))
            .accessibilityAddTraits(index == game.cell ? .isSelected : [])
        } else {
            Color.clear.frame(width: side, height: side)
        }
    }

    private func paper(_ index: Int) -> UInt32 {
        if game.solved { return 0xc9f0cf }
        if index == game.cell { return 0xffc400 }
        return game.current?.cells.contains(index) == true ? 0xfff0ad : 0xffffff
    }

    private var clue: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(game.solved ? "Solved!" : game.current?.title ?? "").font(.system(size: 11, weight: .bold))
            Text(game.solved ? "Come back tomorrow for a new one." : game.current.map(session.clue) ?? "").font(.system(size: 12))
                .lineLimit(4).minimumScaleFactor(0.92).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 3) {
                step("chevron.left", "Previous clue", -1)
                step("chevron.right", "Next clue", 1)
                checkButton
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(_ icon: String, _ label: String, _ amount: Int) -> some View {
        Button { session.choose(game.entry + amount) } label: {
            Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(ink).frame(width: 19, height: 22)
                .background(CardArtwork.color(0xcfd6dc), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }
        .disabled(game.solved).opacity(game.solved ? 0.5 : 1).help(label).accessibilityLabel(label)
    }

    private var checkButton: some View {
        PuzzleButton(title: session.verdict ?? "Check", ink: 0xffffff, paper: 0x15181c, scale: scale, height: scale.big ? 28 : 22) { session.check() }
            .disabled(game.solved).opacity(game.solved ? 0.5 : 1).help("Cross out letters that are wrong")
    }

    private var clueLists: some View {
        VStack(alignment: .leading, spacing: 0) {
            clueList("Across", across: true)
            clueList("Down", across: false).padding(.top, scale(5))
            Spacer(minLength: 0)
            if game.solved {
                Text("Solved! New one tomorrow.").font(scale.font(11, .bold)).lineLimit(1)
                    .padding(.leading, scale(4)).frame(height: scale(28))
            } else {
                HStack(spacing: scale(6)) {
                    checkButton
                    PuzzleButton(title: "Hint", ink: 0x15181c, paper: 0xcfd6dc, scale: scale, height: 28) { session.reveal() }
                        .help("Fill in the selected square")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func clueList(_ title: String, across: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(scale.font(12, .bold)).padding(.leading, scale(4)).frame(height: scale(17))
            ForEach(game.entries.indices.filter { game.entries[$0].across == across }, id: \.self) { index in clueRow(index) }
        }
    }

    private func clueRow(_ index: Int) -> some View {
        let entry = game.entries[index]
        let text: String = session.clue(entry)
        let chosen: Bool = !game.solved && index == game.entry
        return Button {
            session.choose(index)
            keepOpen()
            keys.take()
        } label: {
            HStack(spacing: scale(4)) {
                Text("\(entry.number)").font(scale.font(11, .bold)).frame(width: scale(9), alignment: .leading)
                Text(text).font(scale.font(11)).fontWidth(text.count > 23 ? .condensed : .standard).lineLimit(1).minimumScaleFactor(0.9)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, scale(4)).frame(height: scale(17))
            .foregroundStyle(chosen ? ink : CardArtwork.puzzleInk(.crossword))
            .background(chosen ? CardArtwork.color(0xffd94d) : .clear, in: RoundedRectangle(cornerRadius: scale(4)))
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
