import SwiftUI

/// A bill shared between people. All amounts are in cents.
struct TipSplit: Equatable {
    static let rates = [15, 18, 20, 25]
    static let mostPeople = 20
    static let mostBill = 9_999_999
    let bill: Int, tip: Int, total: Int, share: Int

    /// Shares round up, so the table never comes up short. The extra goes to the tip.
    init(bill: Int, rate: Int, people: Int, whole: Bool) {
        let bill = min(Self.mostBill, max(0, bill)), people = min(Self.mostPeople, max(1, people))
        let unit = whole ? 100 : 1
        let due = bill + (bill * max(0, rate) + 50) / 100
        let share = (due + people * unit - 1) / (people * unit) * unit
        self.bill = bill
        self.share = share
        total = share * people
        tip = total - bill
    }

    /// What the tip comes to after rounding.
    var percent: Int? { bill > 0 ? Int((Double(tip) / Double(bill) * 100).rounded()) : nil }

    /// Reads an amount such as 86.40, $86.4 or 86,40.
    static func cents(_ text: String) -> Int {
        var digits = text.filter { $0.isNumber || $0 == "." || $0 == "," }
        // Only the last mark can be a decimal one, and three digits after it make it a thousands mark.
        if let mark = digits.lastIndex(where: { $0 == "." || $0 == "," }) {
            let after = digits[digits.index(after: mark)...]
            let before = digits[..<mark].filter(\.isNumber)
            digits = after.count == 3 && !before.isEmpty ? before + String(after) : before + "." + String(after)
        }
        guard let value = Double(digits) else { return 0 }
        return Int(min(Double(mostBill), (value * 100).rounded()))
    }

    static func plain(_ cents: Int) -> String {
        cents == 0 ? "" : (Double(cents) / 100).formatted(.number.precision(.fractionLength(2)).grouping(.never))
    }

    static func money(_ cents: Int) -> String { symbol + (Double(cents) / 100).formatted(.number.precision(.fractionLength(2))) }
    static var symbol: String { Locale.current.currencySymbol ?? "$" }
}

struct TipSplitterCard: View {
    let keepOpen: () -> Void
    @AppStorage("TipBill") private var bill = 0
    @AppStorage("TipRate") private var rate = 18
    @AppStorage("TipPeople") private var people = 3
    @AppStorage("TipWhole") private var whole = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var entry = ""
    @State private var printed: CGFloat = 1
    @State private var printing: Task<Void, Never>?
    @FocusState private var editing: Bool
    private let deep = CardArtwork.color(0x0d3a30), pale = CardArtwork.color(0xe7fbf3), green = CardArtwork.color(0x5fb39a)
    /// The card is pale unless it has its own dark surface.
    private var ink: Color { CardLayout.override(.tipSplitter)?.usesPanelStyle != false ? deep : .white }

    var body: some View {
        HStack(spacing: 9) {
            till
            printer
        }
        .padding(.leading, 9).padding(.trailing, 11).padding(.bottom, 8)
        .buttonStyle(.card)
        .onAppear { entry = TipSplit.plain(bill) }
        // The same bill may be on another card.
        .onChange(of: bill) { if !editing { entry = TipSplit.plain(bill) } }
        .onDisappear { printing?.cancel() }
    }

    // MARK: Till

    private var till: some View {
        VStack(spacing: 4) {
            HStack(spacing: 2) {
                Text(TipSplit.symbol)
                TextField("0.00", text: $entry)
                    .textFieldStyle(.plain).focused($editing)
                    .onTapGesture {
                        keepOpen()
                        editing = true
                    }
                    .onChange(of: entry) { if editing { bill = TipSplit.cents(entry) } }
                    .onSubmit { editing = false }
                    .onChange(of: editing) {
                        guard !editing else { return }
                        entry = TipSplit.plain(bill)
                        reprint()
                    }
                    .accessibilityLabel("Bill")
            }
            .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(deep)
            .environment(\.colorScheme, .light)
            .padding(.horizontal, 7).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(pale, in: RoundedRectangle(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(deep, lineWidth: editing ? 1.8 : 0) }
            HStack(spacing: 2) {
                ForEach(TipSplit.rates, id: \.self) { choice in
                    key("\(choice)%", chosen: choice == rate, width: .condensed) { rate = choice }.accessibilityLabel("\(choice) percent tip")
                }
            }
            HStack(spacing: 3) {
                step("minus", "One person fewer", -1)
                Text(people == 1 ? "1 person" : "\(people) people").font(.system(size: 11, weight: .semibold)).foregroundStyle(ink)
                    .monospacedDigit().lineLimit(1).fixedSize().frame(maxWidth: .infinity)
                step("plus", "One more person", 1)
            }
            key("Round up shares", chosen: whole) { whole.toggle() }.help("Round each share up to a whole amount")
        }
        .frame(maxWidth: 200)
    }

    private func key(_ title: String, chosen: Bool, width: Font.Width = .standard, _ action: @escaping () -> Void) -> some View {
        Button { change(action) } label: {
            Text(title).font(.system(size: 11, weight: .semibold)).fontWidth(width).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(chosen ? pale : deep)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(chosen ? deep : green, in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func step(_ icon: String, _ label: String, _ amount: Int) -> some View {
        let enabled: Bool = (1...TipSplit.mostPeople).contains(people + amount)
        return Button { change { people += amount } } label: {
            Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(deep)
                .frame(width: 24).frame(maxHeight: .infinity)
                .background(green, in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .disabled(!enabled).opacity(enabled ? 1 : 0.5).help(label).accessibilityLabel(label)
    }

    private func change(_ action: () -> Void) {
        action()
        reprint()
    }

    /// Feeds the receipt out in short steps, like a till.
    private func reprint() {
        printing?.cancel()
        guard motion, !reducedMotion else {
            printed = 1
            return
        }
        printing = Task {
            for line in 0...9 {
                printed = 0.45 + 0.55 * CGFloat(line) / 9
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
            }
        }
    }

    // MARK: Receipt

    private var printer: some View {
        let split = TipSplit(bill: bill, rate: rate, people: people, whole: whole)
        return GeometryReader { proxy in
            let paper: CGFloat = max(0, proxy.size.height - 4)
            ZStack(alignment: .top) {
                receipt(split)
                    .frame(width: proxy.size.width, height: paper)
                    .background {
                        CardArtwork.color(0xfffef9).overlay(alignment: .top) {
                            LinearGradient(colors: [.black.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom).frame(height: 9)
                        }
                    }
                    .clipShape(TornEdge())
                    .offset(y: (printed - 1) * paper)
                    .frame(width: proxy.size.width, height: paper, alignment: .top)
                    .clipped()
                    .offset(y: 4)
                Capsule().fill(LinearGradient(colors: [CardArtwork.color(0x0b2a23), CardArtwork.color(0x17483c)], startPoint: .top, endPoint: .bottom))
                    .frame(width: proxy.size.width + 6, height: 8)
            }
            .frame(width: proxy.size.width)
        }
        .frame(maxWidth: 160)
    }

    private func receipt(_ split: TipSplit) -> some View {
        VStack(spacing: 1) {
            line("Bill", split.bill)
            line("Tip \(split.percent ?? rate)%", split.tip)
            line("Total", split.total)
            DashedRule().stroke(CardArtwork.color(0x22241f).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 2])).frame(height: 1)
                .padding(.vertical, 2)
            Text(people == 1 ? "You pay" : "Each pays").accessibilityHidden(true)
            Text(TipSplit.money(split.share)).font(.system(size: 16, weight: .bold, design: .monospaced))
                .accessibilityLabel((people == 1 ? "You pay " : "Each pays ") + TipSplit.money(split.share))
            Spacer(minLength: 0)
        }
        .font(.system(size: 11, weight: .semibold, design: .monospaced))
        .foregroundStyle(CardArtwork.color(0x22241f))
        .lineLimit(1).minimumScaleFactor(0.6)
        .padding(.horizontal, 6).padding(.top, 8)
    }

    private func line(_ name: String, _ cents: Int) -> some View {
        HStack(spacing: 2) {
            Text(name)
            Spacer(minLength: 2)
            Text(TipSplit.money(cents))
        }
        .accessibilityElement(children: .combine)
    }
}

private struct DashedRule: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

/// Paper torn along small teeth at the bottom.
private struct TornEdge: Shape {
    func path(in rect: CGRect) -> Path {
        let count = max(1, (rect.width / 9.5).rounded()), wide = rect.width / count, deep: CGFloat = 4.5
        return Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - deep))
            for tooth in stride(from: count, to: 0, by: -1) {
                path.addLine(to: CGPoint(x: rect.minX + (tooth - 0.5) * wide, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX + (tooth - 1) * wide, y: rect.maxY - deep))
            }
            path.closeSubpath()
        }
    }
}
