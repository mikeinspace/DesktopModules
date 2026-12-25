import SwiftUI

@main
struct PhoneApp: App {
    @StateObject private var store = CardStore()
    @StateObject private var session = CardSession()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            PhoneHome(store: store, session: session)
                .task {
                    PhoneSound.shared.start()
                    TimerAlert.shared.start()
                    await ThemeArt.load()
                }
        }
        .onChange(of: phase) { _, phase in
            if phase == .active { TimerAlert.shared.check() } else { session.pause() }
        }
    }
}

struct PhoneHome: View {
    enum Sheet: Identifiable {
        case themes, cards, options(Card)
        var id: String {
            switch self {
            case .themes: "themes"
            case .cards: "cards"
            case .options(let card): card.rawValue
            }
        }
    }

    static let margin: CGFloat = 14
    static let spacing: CGFloat = 10

    @ObservedObject var store: CardStore
    let session: CardSession
    @ObservedObject private var readability = Readability.shared
    @Environment(\.scenePhase) private var phase
    @State private var sheet: Sheet?
    @State private var target: Card?

    private var pages: [[Card]] { store.order.pages }
    private var shown: [Card] { pages.indices.contains(store.page) ? pages[store.page] : [] }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { area in
                Pager(count: pages.count, page: $store.page) { row(in: area.size) }
            }
            bar
        }
        .ignoresSafeArea(.keyboard)
        .background { IslandSurface(theme: store.theme, notch: false, expanded: true).ignoresSafeArea() }
        .environment(\.strongContrast, readability.strong)
        .preferredColorScheme(store.theme.scheme(system: .dark))
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .themes: ThemeSheet(store: store)
            case .cards: CardsSheet(store: store)
            case .options(let card): OptionsSheet(store: store, card: card)
            }
        }
        .onChange(of: shown) { _, cards in session.pause(except: cards) }
        .task(id: Reading(cards: shown, active: phase == .active)) {
            guard phase == .active else { return }
            while !Task.isCancelled {
                session.refresh(shown)
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    private struct Reading: Equatable {
        let cards: [Card]
        let active: Bool
    }

    /// Three cards fill the height, unless the screen is too narrow for them to grow that far.
    private func scale(in size: CGSize) -> CGFloat {
        let count = CGFloat(CardOrder.perPage)
        let height: CGFloat = (size.height - Self.spacing * (count + 1)) / count
        return max(0.5, min((size.width - 2 * Self.margin) / PhoneCard.size.width, height / PhoneCard.size.height))
    }

    private func row(in size: CGSize) -> some View {
        let scale = scale(in: size)
        return HStack(spacing: 0) {
            ForEach(Array(pages.enumerated()), id: \.offset) { index, cards in
                Group {
                    // The neighbors are ready for a swipe. Pages further away would only use the battery.
                    if abs(index - store.page) <= 1 { column(cards, scale: scale) } else { Color.clear }
                }
                .frame(width: size.width, height: size.height)
                .accessibilityHidden(index != store.page)
            }
        }
        .coordinateSpace(name: DragAreas.space)
        .environment(\.strongContrast, readability.strong)
        .environment(\.colorScheme, store.theme.scheme(system: .dark))
    }

    @ViewBuilder private func column(_ cards: [Card], scale: CGFloat) -> some View {
        if cards.isEmpty {
            Button("Add a card") { sheet = .cards }.buttonStyle(.borderedProminent)
        } else {
            VStack(spacing: Self.spacing) {
                ForEach(cards) { card in
                    PhoneCard(card: card, theme: store.theme, session: session, scale: scale) { sheet = .options(card) }
                        .overlay {
                            if target == card {
                                RoundedRectangle(cornerRadius: 16 * scale).strokeBorder(.white.opacity(0.9), lineWidth: 3)
                                    .allowsHitTesting(false)
                            }
                        }
                        .dropDestination(for: String.self) { names, _ in
                            guard let name = names.first, let dragged = Card(rawValue: name), store.order.cards.contains(dragged) else { return false }
                            withAnimation { store.order.move(dragged, to: card) }
                            return true
                        } isTargeted: { over in
                            if over { target = card } else if target == card { target = nil }
                        }
                }
            }
            // A page with room left keeps its cards in the top places.
            .frame(height: (PhoneCard.size.height * scale + Self.spacing) * CGFloat(CardOrder.perPage) - Self.spacing, alignment: .top)
        }
    }

    // MARK: - Bar

    private var bar: some View {
        HStack {
            barButton("circle.lefthalf.filled", "Themes") { sheet = .themes }
            Spacer()
            dots
            Spacer()
            barButton("plus", "Add or arrange cards") { sheet = .cards }
        }
        .padding(.horizontal, Self.margin)
        .frame(height: 48)
        .foregroundStyle(store.theme.craft?.ink ?? store.theme.accent ?? .white)
    }

    private func barButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium)).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(pages.indices, id: \.self) { index in
                let current: Bool = index == store.page
                Button { store.page = index } label: {
                    Capsule().opacity(current ? 1 : 0.35).frame(width: current ? 20 : 8, height: 8)
                        .frame(minWidth: 26, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Page \(index + 1) of \(pages.count)")
                .accessibilityAddTraits(current ? .isSelected : [])
            }
        }
        .animation(.easeOut(duration: 0.2), value: store.page)
    }
}
