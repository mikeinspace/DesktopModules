import SwiftUI

struct IslandWordPuzzle {
    let answer: String
    let clues: [String]

    init(_ answer: String, _ first: String, _ second: String, _ third: String) {
        self.answer = answer
        clues = [first, second, third]
    }

    // Index by local calendar day, so daylight saving changes don't affect the puzzle.
    static func day(for date: Date, timeZone: TimeZone = .current) -> Int {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let localDate = local.dateComponents([.year, .month, .day], from: date)
        guard let midnight = utc.date(from: localDate) else { return 0 }
        return Int(floor(midnight.timeIntervalSince1970 / 86_400))
    }

    static func forDay(_ day: Int) -> Self {
        puzzles[(day % puzzles.count + puzzles.count) % puzzles.count]
    }

    static let puzzles: [Self] = [
        .init("PIANO", "I have keys but open no locks.", "Some of my keys are black.", "A grand one has strings."),
        .init("HERON", "I can stand still for a long dinner.", "I hunt in shallow water.", "I’m a long-necked wading bird."),
        .init("CABIN", "I can be in the woods or in the air.", "The wooden kind might have a stove.", "Passengers sit in one on a plane."),
        .init("BLOOM", "I’m a sign that a plant is ready.", "I can open into colour.", "A rose does this in season."),
        .init("ORBIT", "I’m a path that goes around.", "Gravity helps keep me going.", "Earth follows one around the Sun."),
        .init("BRICK", "Put enough of me together and you get a wall.", "I’m often made from fired clay.", "Mortar keeps me in place."),
        .init("OLIVE", "I can garnish a drink or flavour a salad.", "I can be green or black.", "Press me to make oil."),
        .init("CLOAK", "I hide more than I hold.", "I hang from the shoulders.", "A magician might wear me."),
        .init("VAPOR", "I can leave a hot cup unseen.", "I’m the gaseous form of a substance.", "My British spelling has six letters."),
        .init("PAPER", "I can carry a note without a battery.", "You can fold me into a crane.", "A ream contains hundreds of my sheets."),
        .init("FROST", "A cold morning can leave me behind.", "I make patterns on windows.", "I’m a thin layer of ice crystals."),
        .init("FLUTE", "Air brings me to life.", "A player holds me to the side.", "I’m a woodwind without a reed."),
        .init("TOAST", "I can be raised or buttered.", "One kind starts with a slice of bread.", "Another kind is made with a raised glass."),
        .init("TRAIL", "I’m a route without lane markings.", "Boots and bicycles often follow me.", "A hiking map shows where I lead."),
        .init("LUNAR", "I describe a neighbour in the night sky.", "One kind of eclipse is named for me.", "I mean relating to the Moon."),
        .init("CLOVE", "I add warmth to sweet and savoury food.", "I’m a spice made from a dried flower bud.", "The same word describes a segment of garlic."),
        .init("SLATE", "I can be wiped clean.", "I’m also a type of roofing stone.", "A teacher once wrote on me with chalk."),
        .init("WHALE", "My breath makes a plume.", "I’m a mammal living in the ocean.", "Blue is the largest kind of me."),
        .init("RULER", "My name fits a desk or a throne.", "On a desk I help draw straight lines.", "I have marks for measuring length."),
        .init("MANGO", "My skin hides a golden middle.", "I have one broad, flat pit.", "I’m often blended into lassi."),
        .init("ALARM", "I can be set long before I sound.", "One version wakes you up.", "You might hit Snooze when I go off."),
        .init("CRANE", "I can lift loads or stand in a wetland.", "On a construction site I reach high.", "I’m also a long-legged bird."),
        .init("SPICE", "A little of me can change a dish.", "I’m often kept in a small jar.", "Cumin is one example of me."),
        .init("FABLE", "I entertain and teach a lesson.", "My characters may be talking animals.", "Aesop is famous for writing me."),
        .init("TULIP", "I colour gardens in spring.", "I grow from a bulb.", "The Netherlands is famous for fields of me."),
        .init("IVORY", "My name describes an off-white colour.", "Old piano keys sometimes used me.", "I come from tusks and teeth."),
        .init("PEARL", "I’m an orb that can come from the sea.", "A mollusk may grow me.", "Several of me can form a necklace."),
        .init("BASIL", "I’m a leaf with a sweet aroma.", "I pair well with tomatoes.", "I’m the main herb in traditional pesto."),
        .init("OTTER", "I’m at home in the water.", "Some of us crack shells with stones.", "I’m a playful mammal with webbed feet."),
        .init("MURAL", "My canvas is fixed in place.", "I can tell a story in a public space.", "I’m a painting made on a wall.")
    ]
}

struct IslandWordProgress: Codable, Equatable {
    let day: Int
    private(set) var clue = 0
    private(set) var entry = ""
    private(set) var solved = false

    mutating func type(_ text: String) {
        guard !solved else { return }
        let letters = text.filter { $0.isASCII && $0.isLetter }
        entry = String(letters.prefix(5)).uppercased()
    }

    mutating func reveal() {
        if !solved { clue = min(clue + 1, 2) }
    }

    mutating func submit(_ puzzle: IslandWordPuzzle) -> Bool {
        if !solved { solved = entry == puzzle.answer }
        return solved
    }

    mutating func reset() { self = Self(day: day) }

    static func load(_ data: Data, forDay day: Int) -> Self {
        guard let progress = try? JSONDecoder().decode(Self.self, from: data),
              progress.day == day, (0...2).contains(progress.clue) else { return Self(day: day) }
        return progress
    }
}

struct IslandWordCluesCard: View {
    @Environment(\.macAccent) private var macAccent
    let day: Int
    let activateEditor: () -> Void
    @AppStorage("IslandWordCluesProgress") private var stored = Data()
    @FocusState private var editing: Bool
    @State private var incorrect = false
    @State private var entering = false

    private var puzzle: IslandWordPuzzle { .forDay(day) }
    private var progress: IslandWordProgress { .load(stored, forDay: day) }
    private let blue = Color(red: 0.48, green: 0.73, blue: 0.91)

    var body: some View {
        let current = progress
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label {
                    Text(current.solved ? "Solved" : "Clue \(current.clue + 1) of 3")
                } icon: {
                    if current.solved { Image(systemName: "checkmark") }
                }
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(current.solved ? blue : (macAccent ?? IslandColors.accent))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background((current.solved ? blue : (macAccent ?? IslandColors.accent)).opacity(0.15), in: Capsule())
                Spacer()
                Button("Reset") {
                    incorrect = false
                    editing = false
                    entering = false
                    update { $0.reset() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .disabled(!current.solved && current.clue == 0 && current.entry.isEmpty)
                .help("Restart today’s puzzle")
            }

            if !current.solved {
                Text(puzzle.clues[current.clue])
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            tiles(current)
            if current.solved {
                Divider().padding(.top, 4)
                Text(current.clue == 0 ? "1 clue used" : "\(current.clue + 1) clues used")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 5) {
                    Button(current.clue == 2 ? "All clues shown" : "Reveal clue") {
                        incorrect = false
                        update { $0.reveal() }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .disabled(current.clue == 2)
                    Spacer(minLength: 0)
                    if incorrect { Text("Try again").foregroundStyle((macAccent ?? IslandColors.accent)) }
                    Button("Submit", action: submit)
                        .buttonStyle(.plain)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background((macAccent ?? IslandColors.accent).opacity(0.88), in: RoundedRectangle(cornerRadius: 5))
                        .foregroundStyle(macAccent == nil ? Color.black : .white)
                        .opacity(current.entry.count == 5 ? 1 : 0.45)
                        .disabled(current.entry.count != 5)
                }
                .font(.system(size: 10))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onChange(of: day) { _, _ in incorrect = false }
        .onChange(of: editing) { _, focused in
            if !focused { entering = false }
        }
    }

    private func tiles(_ current: IslandWordProgress) -> some View {
        let letters = Array(current.solved ? puzzle.answer : current.entry)
        return HStack(spacing: 5) {
            ForEach(0..<5) { index in
                Text(index < letters.count ? String(letters[index]) : " ")
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .frame(height: 23)
                    .background(current.solved ? blue.opacity(0.24) : .primary.opacity(0.09),
                                in: RoundedRectangle(cornerRadius: 5))
                    .overlay {
                        if editing && index == min(letters.count, 4) && !current.solved {
                            RoundedRectangle(cornerRadius: 5).strokeBorder((macAccent ?? IslandColors.accent), lineWidth: 1)
                        }
                    }
            }
        }
        .accessibilityHidden(!current.solved)
        .overlay {
            if !current.solved {
                if entering {
                    TextField("Five-letter answer", text: Binding(
                        get: { progress.entry },
                        set: { value in
                            incorrect = false
                            update { $0.type(value) }
                        }
                    ))
                    .textFieldStyle(.plain)
                    .opacity(0.02)
                    .focused($editing)
                    .accessibilityLabel("Five-letter answer")
                    .onAppear { editing = true }
                    .onSubmit(submit)
                } else {
                    Button {
                        activateEditor()
                        entering = true
                    } label: {
                        Color.clear
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Enter five-letter answer")
                    .accessibilityValue(current.entry.isEmpty ? "Empty" : current.entry)
                }
            }
        }
    }

    private func update(_ change: (inout IslandWordProgress) -> Void) {
        var current = progress
        change(&current)
        if let data = try? JSONEncoder().encode(current) { stored = data }
    }

    private func submit() {
        guard progress.entry.count == 5 else { return }
        update { incorrect = !$0.submit(puzzle) }
        if !incorrect { editing = false }
    }
}
