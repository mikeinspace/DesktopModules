import SwiftUI
import UIKit

/// A sheet with a title and Done.
private struct SheetFrame<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct ThemeSheet: View {
    @ObservedObject var store: CardStore

    var body: some View {
        SheetFrame(title: "Themes") {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 14) {
                    ForEach(CardStore.themes, id: \.self) { theme in swatch(theme) }
                }
                .padding(16)
                Text("Cards with their own artwork keep it in every theme.").font(.footnote).foregroundStyle(.secondary).padding(.bottom, 16)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func swatch(_ theme: IslandTheme) -> some View {
        let chosen: Bool = theme == store.theme
        return Button { store.theme = theme } label: {
            VStack(spacing: 5) {
                ThemeSwatch(theme: theme)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(chosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.18)), lineWidth: chosen ? 3 : 1)
                    }
                Text(theme.rawValue).font(.footnote).foregroundStyle(Color.primary).lineLimit(1).minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.rawValue)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// A theme's background, drawn once and kept, because some of them draw a large picture.
private struct ThemeSwatch: View {
    private static var drawn: [IslandTheme: UIImage] = [:]
    let theme: IslandTheme
    @State private var picture: UIImage?

    var body: some View {
        Color(nsColor: ModuleTheme(rawValue: theme.rawValue)?.color.appKitColor ?? .black)
            .frame(height: 58)
            .overlay { if let picture { Image(uiImage: picture).resizable().scaledToFill() } }
            .task {
                if Self.drawn[theme] == nil {
                    await ThemeArt.load()
                    let renderer = ImageRenderer(content: IslandSurface(theme: theme, notch: false, expanded: true).frame(width: 130, height: 58))
                    renderer.scale = 2
                    Self.drawn[theme] = renderer.uiImage
                }
                picture = Self.drawn[theme]
            }
    }
}

enum ThemeArt {
    /// Decodes and draws every theme's picture away from the main thread, so opening the gallery doesn't stall.
    static func load() async {
        await Task.detached(priority: .utility) { _ = ModuleTheme.walnut.headerTexture }.value
    }
}

struct CardsSheet: View {
    @ObservedObject var store: CardStore

    var body: some View {
        SheetFrame(title: "Cards") {
            List {
                let unused = store.order.unused
                if !unused.isEmpty {
                    Section("Add a card") {
                        ForEach(unused) { card in
                            Button {
                                withAnimation { store.order.add(card) }
                                if let page = store.order.page(of: card) { store.page = page }
                            } label: {
                                HStack {
                                    Text(card.rawValue).foregroundStyle(Color.primary)
                                    Spacer()
                                    Image(systemName: "plus.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Add " + card.rawValue)
                        }
                    }
                }
                Section {
                    ForEach(store.order.cards) { Text($0.rawValue) }
                        .onMove { store.order.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { offsets in
                            for card in offsets.map({ store.order.cards[$0] }) { store.order.remove(card) }
                        }
                } header: {
                    Text("On your pages")
                } footer: {
                    Text("Every three cards fill a page. Press and hold a card’s title to drag it, or use the handles here.")
                }
            }
            .environment(\.editMode, .constant(.active))
        }
    }
}

struct OptionsSheet: View {
    @ObservedObject var store: CardStore
    let card: Card
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var alert = TimerAlert.shared

    var body: some View {
        SheetFrame(title: card.rawValue) {
            List {
                if card == .worldClock { Section("Cities") { ForEach(0..<3, id: \.self) { CityPicker(index: $0) } } }
                if card == .kitchenTimer, alert.refused {
                    Section {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(url) }
                        }
                    } footer: {
                        Text("Notifications are off for Desktop Modules, so the timer rings only while the app is open.")
                    }
                }
                Section {
                    let index = store.order.cards.firstIndex(of: card) ?? 0
                    let last = store.order.cards.count - 1
                    move("Move Up", "arrow.up", by: -1, disabled: index == 0)
                    move("Move Down", "arrow.down", by: 1, disabled: index == last)
                    move("Swap With Previous Page", "arrow.left", by: -CardOrder.perPage, disabled: index < CardOrder.perPage)
                    move("Swap With Next Page", "arrow.right", by: CardOrder.perPage,
                         disabled: index / CardOrder.perPage == last / CardOrder.perPage)
                }
                Section {
                    Button(role: .destructive) {
                        dismiss()
                        withAnimation { store.order.remove(card) }
                    } label: { Label("Remove Card", systemImage: "minus.circle") }
                } footer: {
                    Text("You can add it again with the + button. What you saved in it stays on this iPhone.")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func move(_ title: String, _ symbol: String, by places: Int, disabled: Bool) -> some View {
        Button {
            dismiss()
            withAnimation { store.order.shift(card, by: places) }
            if let page = store.order.page(of: card) { store.page = page }
        } label: { Label(title, systemImage: symbol).foregroundStyle(disabled ? Color.secondary : Color.accentColor) }
        .disabled(disabled)
    }
}

/// One of the World Clock's three cities.
private struct CityPicker: View {
    let index: Int
    @AppStorage private var zone: String

    init(index: Int) {
        self.index = index
        _zone = AppStorage(wrappedValue: ["America/Toronto", "Europe/London", "Asia/Tokyo"][index], "WorldZone\(index)")
    }

    var body: some View {
        NavigationLink {
            CityList(zone: $zone)
        } label: {
            LabeledContent("City \(index + 1)", value: CityList.name(zone))
        }
    }
}

private struct CityList: View {
    @Binding var zone: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss
    private static let zones = TimeZone.knownTimeZoneIdentifiers.filter { $0.contains("/") }.sorted { name($0) < name($1) }

    static func name(_ zone: String) -> String {
        String(zone.split(separator: "/").last ?? "").replacingOccurrences(of: "_", with: " ")
    }

    var body: some View {
        List(Self.zones.filter { query.isEmpty || $0.replacingOccurrences(of: "_", with: " ").localizedCaseInsensitiveContains(query) }, id: \.self) { id in
            Button {
                zone = id
                dismiss()
            } label: {
                HStack {
                    Text(Self.name(id)).foregroundStyle(Color.primary)
                    Spacer()
                    if id == zone { Image(systemName: "checkmark").accessibilityLabel("Selected") }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        .navigationTitle("City").navigationBarTitleDisplayMode(.inline)
    }
}
