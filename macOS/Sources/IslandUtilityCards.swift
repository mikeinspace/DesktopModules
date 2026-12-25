import SwiftUI

struct IslandCalculator {
    enum Operation: String {
        case add = "+", subtract = "−", multiply = "×", divide = "÷"

        func apply(_ a: Decimal, _ b: Decimal) -> Decimal? {
            if self == .divide && b == 0 { return nil }
            switch self {
            case .add: return a + b
            case .subtract: return a - b
            case .multiply: return a * b
            case .divide: return a / b
            }
        }
    }

    private(set) var history: [String] = []
    static func key(_ input: String) -> String? {
        if input.count == 1 && "0123456789.+=".contains(input) { return input }
        return ["-":"−", "*":"×", "/":"÷", "\r":"=", "\u{3}":"=", "c":"C", "C":"C", "\u{7f}":"C"][input]
    }

    private(set) var display = "0"
    private(set) var expression = ""
    private var stored: Decimal?
    private var operation: Operation?
    private var startsNewEntry = true

    mutating func press(_ key: String) {
        if key == "C" {
            let saved = history
            self = Self()
            history = saved
        } else if key == "=" {
            finish()
        } else if let next = Operation(rawValue: key) {
            prepare(next)
        } else if key == "." || (key.count == 1 && key.first?.isASCII == true && key.first?.isNumber == true) {
            if startsNewEntry {
                display = "0"
                if operation == nil { expression = "" }
                startsNewEntry = false
            }
            if key == "." {
                if !display.contains(".") { display += "." }
            } else if display == "0" {
                display = key
            } else if display.count < 16 {
                display += key
            }
        }
    }

    private mutating func prepare(_ next: Operation) {
        if operation != nil && !startsNewEntry { finish() }
        guard let current = Decimal(string: display, locale: Locale(identifier: "en_US_POSIX")) else { return }
        stored = current
        operation = next
        expression = "\(display) \(next.rawValue)"
        startsNewEntry = true
    }

    private mutating func finish() {
        guard let stored, let operation, !startsNewEntry,
              let rhs = Decimal(string: display, locale: Locale(identifier: "en_US_POSIX")) else { return }
        expression = "\(NSDecimalNumber(decimal: stored).stringValue) \(operation.rawValue) \(display)"
        if let value = operation.apply(stored, rhs), !value.isNaN {
            var result = value
            var rounded = Decimal()
            NSDecimalRound(&rounded, &result, 10, .plain)
            display = NSDecimalNumber(decimal: rounded).stringValue
        } else {
            display = "Error"
        }
        history.insert(expression + " = " + display, at: 0)
        history = Array(history.prefix(30))
        self.stored = nil
        self.operation = nil
        startsNewEntry = true
    }
}

struct IslandCalculatorCard: View {
    @Binding var calculator: IslandCalculator
    @Environment(\.macAccent) private var macAccent
    private var vintage: Bool { macAccent == nil && CardLayout.override(.calculator) == nil }
    private let keys = ["7", "8", "9", "÷", "4", "5", "6", "×", "1", "2", "3", "−", "0", ".", "+", "="]

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 3) {
            GridRow {
                keyButton("C").accessibilityLabel("Clear calculator")
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Menu {
                        if calculator.history.isEmpty { Text("No calculations yet") }
                        ForEach(calculator.history.indices, id: \.self) { i in Text(calculator.history[i]) }
                    } label: { Image(systemName: "clock.arrow.circlepath").font(Platform.touch ? .system(size: 12) : nil) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("Calculation history")
                    Text(calculator.expression)
                        .cardFont(size: 11).quietText().lineLimit(1)
                    Text(calculator.display).cardFont(size: 18, weight: .semibold, design: .monospaced).lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .accessibilityLabel("Result \(calculator.display)")
                }
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 6)
                .frame(height: 23)
                .foregroundStyle(CardArtwork.color(0x1f3024))
                .tint(CardArtwork.color(0x1f3024))
                .background(CardArtwork.color(0xc1d0aa), in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.black.opacity(0.32)))
                .gridCellColumns(3)
            }
            ForEach(0..<4) { row in
                GridRow {
                    ForEach(keys[(row * 4)..<(row * 4 + 4)], id: \.self) { key in
                        keyButton(key)
                    }
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.top, 3)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func keyButton(_ key: String) -> some View {
        let operation = ["÷", "×", "−", "+"].contains(key)
        let bright = key == "=" || key == "C"
        let fill = CardArtwork.color(bright ? 0xff884c : operation ? 0x58595a : 0x2e3032)
        return Button { calculator.press(key) } label: {
            Text(key)
                .cardFont(size: 13, weight: .medium, design: .rounded)
                .frame(maxWidth: .infinity)
                .frame(height: 16)
                .foregroundStyle(bright ? Color.black : .primary)
                .background(vintage || bright ? fill : .primary.opacity(operation ? 0.22 : 0.11),
                            in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.14)))
                .shadow(color: .black.opacity(0.35), radius: 0, y: 1)
        }
        .buttonStyle(.card)
    }
}

enum IslandNotes {
    static func key(_ index: Int) -> String {
        index == 0 ? "IslandNotepadText" : "IslandNoteText-\(index)"
    }

    static func remove(at index: Int, count: Int, styles: String, defaults: UserDefaults = .standard)
        -> (index: Int, count: Int, styles: String) {
        guard (0..<count).contains(index) else { return (index, count, styles) }
        var updatedStyles = ""
        for old in 0..<count where old != index {
            let new = old > index ? old - 1 : old
            if new != old { defaults.set(defaults.string(forKey: key(old)) ?? "", forKey: key(new)) }
            if styles.contains("[\(old)]") { updatedStyles += "[\(new)]" }
        }
        defaults.removeObject(forKey: key(count - 1))
        let remaining = max(1, count - 1)
        return (min(index, remaining - 1), remaining, updatedStyles)
    }
}

extension IslandNotes {
    /// Puts a deleted note back after the others, or in the only one if it is empty.
    static func bringBack(_ note: RemovedItem.IslandNote, defaults: UserDefaults = .standard) {
        let count = max(1, defaults.integer(forKey: "IslandNoteCount"))
        let index = count == 1 && (defaults.string(forKey: key(0)) ?? "").isEmpty ? 0 : count
        let styles = (defaults.string(forKey: "IslandNoteStyles") ?? "").replacingOccurrences(of: "[\(index)]", with: "")
        defaults.set(note.text, forKey: key(index))
        defaults.set(note.bold ? styles + "[\(index)]" : styles, forKey: "IslandNoteStyles")
        defaults.set(max(count, index + 1), forKey: "IslandNoteCount")
        defaults.set(index, forKey: "IslandNoteIndex")
    }
}

struct IslandNotepadCard: View {
    static let paper = Color(red: 1, green: 0.88, blue: 0.49)
    @Environment(\.macAccent) private var macAccent
    @Environment(\.themeCraft) private var craft
    @AppStorage("StudioGlass") private var glass = 1.0
    private var ink: Color { macAccent == nil ? Self.ink(at: glass) : craft?.ink ?? .primary }
    private var lightText: Bool { macAccent == nil && CardLayout.override(.notepad) == nil && CardArtwork.showsDark(.notepad, at: glass) }
    private func fade(_ amount: Double) -> Double { macAccent == nil ? CardArtwork.fade(amount, at: glass) : amount }
    static func ink(at opacity: Double) -> Color {
        guard CardLayout.override(.notepad) == nil else { return .white }
        return CardArtwork.showsDark(.notepad, at: opacity) ? CardArtwork.lightInk : Color(red: 0.22, green: 0.16, blue: 0.07)
    }

    @AppStorage("IslandNoteIndex") private var index = 0
    @AppStorage("IslandNoteCount") private var count = 1
    @AppStorage("IslandNoteStyles") private var styles = ""
    @State private var revision = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("IslandMotion") private var motion = true
    @State private var forward = true
    private func page(_ offset: Int) {
        guard count > 1 else { return }
        forward = offset > 0
        withAnimation(reduceMotion || !motion ? nil : .easeInOut(duration: 0.19)) {
            index = (index + count + offset) % count
        }
    }
    private var key: String { IslandNotes.key(index) }
    private var note: String {
        get { _ = revision; return UserDefaults.standard.string(forKey: key) ?? "" }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: key); revision += 1 }
    }
    private var bold: Bool { styles.contains("[\(index)]") }
    @State private var editing = false
    @State private var confirmingDeletion = false
    /// The note this card deleted a moment ago, while its Undo shows.
    @State private var deleted: UUID?

    private func bringBack() {
        guard let id = deleted, let note = RecentlyRemoved.shared.take(id)?.islandNote else { return }
        deleted = nil
        editing = false
        IslandNotes.bringBack(note)
    }

    private var undoNotice: some View {
        HStack(spacing: 6) {
            Text("Note deleted").lineLimit(1)
            Spacer(minLength: 0)
            Button("Undo") { keepOpen(); bringBack() }.controlSize(.small)
        }
        .font(.system(size: 11, weight: .medium))
        .padding(.leading, 8).padding(.trailing, 4).padding(.vertical, 3)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color(nsColor: .separatorColor)))
        .padding(.horizontal, 9).padding(.bottom, 28)
    }

    private func deleteNote() {
        if !note.isEmpty {
            let item = RemovedItem(removed: Date(), islandNote: .init(text: note, bold: bold))
            RecentlyRemoved.shared.add(item)
            deleted = item.id
        }
        editorFocused = false
        editing = false
        confirmingDeletion = false
        let remaining = IslandNotes.remove(at: index, count: count, styles: styles)
        index = remaining.index
        count = remaining.count
        styles = remaining.styles
        revision += 1
    }

    @FocusState private var editorFocused: Bool
    let keepOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if editing {
                TextEditor(text: Binding(get: { note }, set: { note = $0 })).id(index)
                    .cardFont(size: 13, weight: bold ? .bold : .regular)
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(ink)
                    .tint(ink)
                    // Selected text takes its highlight from the tint and this, so light text needs a dark one.
                    .environment(\.colorScheme, lightText ? .dark : .light)
                    .focused($editorFocused)
                    .onAppear { editorFocused = true }
                    .accessibilityLabel("Notepad")
            } else {
                Button {
                    keepOpen()
                    editing = true
                } label: {
                    Text(note.isEmpty ? "Write a note…" : note)
                        .cardFont(size: 13, weight: bold ? .bold : .regular)
                        .foregroundStyle(ink.opacity(note.isEmpty ? fade(0.70) : 1))
                        .multilineTextAlignment(.leading)
                        .lineLimit(5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(.horizontal, 5)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.card)
                .accessibilityHint("Edit the note")
                .id(index)
                .transition(.asymmetric(insertion: .move(edge: forward ? .trailing : .leading),
                                        removal: .move(edge: forward ? .leading : .trailing)))
                .simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { value in
                    if abs(value.translation.width) > max(30, abs(value.translation.height)) {
                        page(value.translation.width < 0 ? 1 : -1)
                    }
                })
            }
            HStack(spacing: 7) {
                Button { page(-1) } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Previous note")
                Text("\(index + 1)/\(count)").monospacedDigit()
                Button { page(1) } label: { Image(systemName: "chevron.right") }.accessibilityLabel("Next note")
                Button { index = count; count += 1; keepOpen(); editing = true } label: { Image(systemName: "plus") }.accessibilityLabel("New note")
                Button {
                    let tag = "[\(index)]"
                    styles = bold ? styles.replacingOccurrences(of: tag, with: "") : styles + tag
                } label: { Image(systemName: "bold").opacity(bold ? 1 : 0.55) }.accessibilityLabel("Bold note")
                Button {
                    keepOpen()
                    editorFocused = false
                    if note.isEmpty { deleteNote() } else { confirmingDeletion = true }
                } label: {
                    Image(systemName: "trash").font(.system(size: 11, weight: .medium))
                        .frame(width: 19, height: 18).contentShape(Rectangle())
                }
                .disabled(count == 1 && note.isEmpty)
                .help(count == 1 ? "Clear note" : "Delete note")
                .accessibilityLabel(count == 1 ? "Clear note" : "Delete note")
                Spacer(minLength: 0)
                if editing {
                    Button("Done") { editing = false }
                        .buttonStyle(.card)
                        .fadedText(fade(0.75), ink)
                }
            }
            .buttonStyle(.card).foregroundStyle(ink)
            .cardFont(size: 11)
            .padding(.horizontal, 5)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { if deleted != nil { undoNotice } }
        .onReceive(RecentlyRemoved.shared.$items) { items in
            // The menu bar can bring a note back too. Read the text again, and drop an Undo that no longer applies.
            revision += 1
            if let id = deleted, !items.contains(where: { $0.id == id }) { deleted = nil }
        }
        .task(id: deleted) {
            guard deleted != nil else { return }
            try? await Task.sleep(for: .seconds(RecentlyRemoved.noticeTime))
            if !Task.isCancelled { deleted = nil }
        }
        .disabled(confirmingDeletion)
        .accessibilityHidden(confirmingDeletion)
        .overlay {
            if confirmingDeletion {
                VStack(spacing: 10) {
                    Text(count == 1 ? "Clear this note?" : "Delete note \(index + 1) of \(count)?")
                        .cardFont(size: 13, weight: .semibold, design: .rounded)
                    HStack(spacing: 10) {
                        Button("Cancel") {
                            confirmingDeletion = false
                            editorFocused = editing
                        }
                        Button(count == 1 ? "Clear" : "Delete", role: .destructive, action: deleteNote)
                            .buttonStyle(.borderedProminent).tint(Color(red: 0.70, green: 0.12, blue: 0.10))
                    }
                    .controlSize(.small)
                }
                // This paper is never see-through.
                .foregroundStyle(macAccent == nil ? Self.ink(at: 1) : ink)
                .environment(\.colorScheme, .light)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(macAccent == nil ? (CardLayout.override(.notepad) == nil ? Self.paper : Color.black) : Color(nsColor: .windowBackgroundColor))
                .contentShape(Rectangle())
            }
        }
        .background(alignment: .top) {
            LinearGradient(colors: [ink.opacity(0.09), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 7)
                .allowsHitTesting(false)
        }
    }
}

struct IslandWorldClockCard: View {
    private struct City: Identifiable {
        let id: String
        let name: String
        var zone: TimeZone { TimeZone(identifier: id) ?? .gmt }

    }

    @AppStorage("WorldZone0") var first = "America/Toronto"
    @AppStorage("WorldZone1") var second = "Europe/London"
    @AppStorage("WorldZone2") var third = "Asia/Tokyo"
    private var cities: [City] {
        [first,second,third].map { City(id: $0, name: String($0.split(separator: "/").last ?? "").replacingOccurrences(of: "_", with: " ")) }
    }
    let now: Date

    static func localTime(at date: Date, in zone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone))
    }

    static func localClock(at date: Date, in zone: TimeZone) -> (hour: Int, minute: Int, second: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let time = calendar.dateComponents([.hour, .minute, .second], from: date)
        return (time.hour ?? 0, time.minute ?? 0, time.second ?? 0)
    }

    @Environment(\.themeCraft) private var craft

    var body: some View {
        if craft == .departures {
            FlapWorldClock(cities: cities.map { ($0.name, $0.zone) }, now: now)
        } else {
            // Every city shows its sun or moon, or none does, and the times share one size.
            ViewThatFits(in: .horizontal) {
                dials(symbols: true)
                dials(symbols: false)
                dials(symbols: false, timeSize: 11)
                dials(symbols: false, timeSize: 11, shrinks: true)
            }
        }
    }

    private func dials(symbols: Bool, timeSize: CGFloat = 13, shrinks: Bool = false) -> some View {
        ColumnRow(spacing: 5) {
            ForEach(0..<3) { i in
                let city = cities[i]
                let clock = Self.localClock(at: now, in: city.zone)
                let daytime = (6..<18).contains(clock.hour)
                let readout = Self.localTime(at: now, in: city.zone)
                VStack(spacing: 4) {
                    dial(hour: clock.hour, minute: clock.minute, second: clock.second, daytime: daytime)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: 54, maxHeight: 54)
                        .accessibilityHidden(true)
                    Text(readout)
                        .cardFont(size: timeSize, weight: .medium, design: .rounded).monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(shrinks ? 0.7 : 1)
                    Group {
                        if symbols {
                            // Closer than a Label, so the symbols fit at the usual card width.
                            HStack(spacing: 3) {
                                Image(systemName: daytime ? "sun.max" : "moon")
                                    .foregroundStyle(craft?.isRetro == true ? craft!.secondaryInk : daytime ? .yellow : Color(red: 0.73, green: 0.80, blue: 1))
                                Text(city.name).lineLimit(1)
                            }
                            .fixedSize()
                        } else {
                            // The dial's own color already tells day from night.
                            Text(city.name).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    .cardFont(size: 11, weight: .medium)
                    .fadedText(0.86)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(city.name), \(readout), \(daytime ? "Daytime" : "Nighttime")")
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .frame(maxHeight: .infinity)
    }

    private func dial(hour: Int, minute: Int, second: Int, daytime: Bool) -> some View {
        // The four-color and black-and-white themes keep to their own inks.
        let palette: (paper: UInt32, hands: UInt32, accent: UInt32) = switch craft {
        case .classic: daytime ? (0xffffff, 0x000000, 0x000000) : (0x000000, 0xffffff, 0xffffff)
        case .workbench: daytime ? (0xffffff, 0x000000, 0xb35900) : (0x000000, 0xffffff, 0xffb04a)
        case .pocket: daytime ? (0xc4dc4a, ThemeCraft.lcdDark, ThemeCraft.lcdMid) : (ThemeCraft.lcdDark, 0xc4dc4a, ThemeCraft.lcdLight)
        default: daytime ? (0xffedc7, 0x422d26, 0xd64825) : (0x141832, 0xffffff, 0xaeccff)
        }
        let dialFill = CardArtwork.color(palette.paper)
        let hands = CardArtwork.color(palette.hands)
        let accent = CardArtwork.color(palette.accent)
        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            let rim = Path(ellipseIn: CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5))
            context.fill(rim, with: .color(dialFill))
            context.stroke(rim, with: .color(accent.opacity(0.30)), lineWidth: 1)

            func point(_ turn: Double, _ length: CGFloat) -> CGPoint {
                let angle: Double = turn * 2 * .pi
                let dx: Double = sin(angle)
                let dy: Double = cos(angle)
                return CGPoint(x: center.x + CGFloat(dx) * length, y: center.y - CGFloat(dy) * length)
            }

            func stroke(from start: CGPoint, to end: CGPoint, color: Color, width: CGFloat) {
                var line = Path()
                line.move(to: start)
                line.addLine(to: end)
                context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }

            for index in 0..<12 {
                let turn = Double(index) / 12
                let major = index.isMultiple(of: 3)
                stroke(from: point(turn, radius - (major ? 8 : 6)), to: point(turn, radius - 4),
                       color: hands.opacity(major ? 0.78 : 0.34), width: major ? 1.25 : 1)
            }

            let hourTurn = (Double(hour % 12) + Double(minute) / 60) / 12
            let minuteTurn = (Double(minute) + Double(second) / 60) / 60
            let secondTurn = Double(second) / 60
            stroke(from: center, to: point(hourTurn, radius * 0.48), color: hands, width: 2.5)
            stroke(from: center, to: point(minuteTurn, radius * 0.68), color: hands, width: 1.7)
            stroke(from: point(secondTurn + 0.5, radius * 0.17), to: point(secondTurn, radius * 0.76),
                   color: accent, width: 0.9)
            context.fill(Path(ellipseIn: CGRect(x: center.x - 1.55, y: center.y - 1.55, width: 3.1, height: 3.1)),
                         with: .color(accent))
        }
    }
}
