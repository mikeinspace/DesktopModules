import PDFKit
import SwiftUI

/// The Bitcoin whitepaper: its own pages, and the prose of each section for cards too small to show them.
/// `macOS/WhitePaperText.py` writes the text and section places from the PDF.
struct WhitePaper: Decodable {
    struct Section: Decodable {
        let name: String
        /// Counted from 0.
        let page: Int
        /// Points from the top of that page.
        let top: CGFloat
        let text: [String]
    }

    /// Where the text on each page ends, in points from the top.
    let ends: [CGFloat]
    let sections: [Section]

    /// The part of each page that is shown, without its margins and page number.
    static let left: CGFloat = 104
    static let width: CGFloat = 404
    static let above: CGFloat = 68
    static let below: CGFloat = 14
    /// Cards magnified this far show the pages, whose text is then about as large as other text in the app.
    static let pagesFrom: CGFloat = 1.9

    static let shared: WhitePaper? = {
        guard let url = file("paper", "json"), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WhitePaper.self, from: data)
    }()
    static let document: PDFDocument? = file("bitcoin", "pdf").flatMap(PDFDocument.init(url:))

    private static func file(_ name: String, _ kind: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: kind, subdirectory: "WhitePaper")
    }

    /// The numbered sections, as the paper prints them.
    func title(_ index: Int) -> String {
        let name = sections[index].name
        return sections[index].text.isEmpty || index == 0 ? name : "\(index). \(name)"
    }

    /// Sections with prose. References are only on the pages.
    var readable: Range<Int> { 0..<(sections.firstIndex { $0.text.isEmpty } ?? sections.count) }

    func pageHeight(_ page: Int) -> CGFloat { ends[page] + Self.below - Self.above }

    /// How far down all of the pages, laid end to end, each section starts.
    var pageTops: [CGFloat] {
        sections.enumerated().map { index, section in
            guard index > 0 else { return 0 }
            let earlier: CGFloat = (0..<section.page).reduce(0) { $0 + pageHeight($1) }
            // A little room above the heading.
            return earlier + section.top - Self.above - 6
        }
    }

    /// The section being read. The last ones may be too short to reach the top, so at the end the one chosen stays.
    static func section(at offset: CGFloat, tops: [CGFloat], end: CGFloat, chosen: Int) -> Int {
        let reached: Int = tops.lastIndex { $0 <= offset + 16 } ?? 0
        return offset >= end - 1 ? max(reached, chosen) : reached
    }

    /// The shown part of a page, this many pixels wide.
    static func picture(_ page: Int, height: CGFloat, pixels: Int) -> CGImage? {
        let scale: CGFloat = CGFloat(pixels) / width
        guard pixels > 0, let page = document?.page(at: page)?.pageRef,
              let context = CGContext(data: nil, width: pixels, height: Int((height * scale).rounded()), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -left, y: above + height - page.getBoxRect(.mediaBox).height)
        context.drawPDFPage(page)
        return context.makeImage()
    }
}

struct WhitePaperCard: View {
    @AppStorage("WhitePaperSection") private var saved = 0
    @Environment(\.cardExtraHeight) private var extra
    @Environment(\.cardMagnification) private var magnification
    private let ink = CardArtwork.color(0x15181c)
    /// For what lies on the card instead of on its paper, which may be a dark surface chosen for it.
    static var surfaceInk: Color { CardLayout.override(.whitePaper)?.usesPanelStyle != false ? CardArtwork.color(0x15181c) : .white }

    /// Double-size cards always show the pages, and so does any other card large enough to read them on.
    private var showsPages: Bool { extra > 0 || magnification >= WhitePaper.pagesFrom }
    /// A double-size card's controls match its header, which is as large as its neighbors'.
    private var controls: CGFloat { 1 - extra / IslandDashboardModule.headerHeight }

    var body: some View {
        if let paper = WhitePaper.shared {
            let last: Int = showsPages ? paper.sections.count - 1 : paper.readable.upperBound - 1
            WhitePaperReader(paper: paper, pages: showsPages, last: last, controls: controls, section: $saved)
                .id(showsPages)
                .foregroundStyle(ink)
        } else {
            Text("The paper is missing. Reinstall the app to bring it back.").font(.system(size: 12))
                .foregroundStyle(Self.surfaceInk).multilineTextAlignment(.center).padding(12)
        }
    }
}

private struct PaperOffset: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

private struct SectionTops: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) { value.merge(nextValue()) { $1 } }
}

private struct WhitePaperReader: View {
    let paper: WhitePaper
    let pages: Bool
    let last: Int
    let controls: CGFloat
    /// Saved, so the card reopens where reading stopped.
    @Binding var section: Int
    /// This card's own place. Another open copy of the card may be saving a different one.
    @State private var place: Int?
    @State private var tops: [CGFloat] = []
    @State private var nearby: Set<Int> = []
    /// Until the card has scrolled to the saved section, its position says nothing about what is being read.
    @State private var settled = false
    private static let space = "White Paper"

    private var shown: Int { min(max(0, place ?? section), last) }

    var body: some View {
        ScrollViewReader { scroller in
            VStack(spacing: 0) {
                GeometryReader { area in
                    ScrollView {
                        content(width: area.size.width)
                            .background {
                                GeometryReader { Color.clear.preference(key: PaperOffset.self, value: $0.frame(in: .named(Self.space))) }
                            }
                    }
                    .coordinateSpace(name: Self.space)
                    // On the pages it would cover the ends of the lines.
                    .scrollIndicators(pages ? .hidden : .automatic)
                    // The paper is white in every theme, so its scroll bar has to be dark.
                    .environment(\.colorScheme, .light)
                    .onPreferenceChange(PaperOffset.self) { scrolled(to: $0, in: area.size) }
                }
                .background(.white)
                bar { go(to: $0, scroller) }
            }
            .task {
                // The sections have no places until the first layout is done.
                try? await Task.sleep(for: .milliseconds(50))
                place = shown
                if shown > 0 { scroller.scrollTo(shown, anchor: .top) }
                try? await Task.sleep(for: .milliseconds(50))
                settled = true
            }
        }
    }

    @ViewBuilder private func content(width: CGFloat) -> some View {
        if pages { pageList(scale: width / WhitePaper.width, width: width) } else { prose }
    }

    private func scrolled(to frame: CGRect, in area: CGSize) {
        guard frame != .zero else { return }
        let offset: CGFloat = -frame.minY
        if pages {
            let scale: CGFloat = area.width / WhitePaper.width
            var top: CGFloat = 0
            var near = Set<Int>()
            for page in paper.ends.indices {
                let height: CGFloat = paper.pageHeight(page) * scale
                // Pages up to one screen away are drawn ahead of time.
                if top < offset + 2 * area.height, top + height > offset - area.height { near.insert(page) }
                top += height
            }
            if near != nearby { nearby = near }
        }
        let places: [CGFloat] = pages ? paper.pageTops.map { $0 * area.width / WhitePaper.width } : tops
        guard settled, !places.isEmpty else { return }
        let now = WhitePaper.section(at: offset, tops: places, end: frame.height - area.height, chosen: shown)
        if now != shown { keep(now) }
    }

    private func go(to next: Int, _ scroller: ScrollViewProxy) {
        guard (0...last).contains(next) else { return }
        keep(next)
        scroller.scrollTo(next, anchor: .top)
    }

    private func keep(_ index: Int) {
        place = index
        section = index
    }

    // MARK: Reading

    private var prose: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(paper.readable, id: \.self) { index in
                VStack(alignment: .leading, spacing: 6) {
                    Text(paper.title(index)).font(.custom("Times New Roman", fixedSize: 13.5).bold()).accessibilityAddTraits(.isHeader)
                    ForEach(Array(paper.sections[index].text.enumerated()), id: \.offset) { _, words in Text(words) }
                    if paper.sections[index].name == "Calculations" {
                        Text("The sums and code are on the paper’s pages, which show at double size.").italic()
                    }
                }
                .padding(.top, 7).padding(.bottom, 5)
                .background {
                    GeometryReader { Color.clear.preference(key: SectionTops.self, value: [index: $0.frame(in: .named("Prose")).minY]) }
                }
                .id(index)
            }
        }
        .font(.custom("Times New Roman", fixedSize: 13)).lineSpacing(1.5)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .coordinateSpace(name: "Prose")
        .onPreferenceChange(SectionTops.self) { places in tops = paper.readable.compactMap { places[$0] } }
    }

    private func pageList(scale: CGFloat, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(paper.ends.indices, id: \.self) { page in
                let height: CGFloat = paper.pageHeight(page)
                Group {
                    if nearby.contains(page) { WhitePaperPage(page: page, height: height, width: width) } else { Color.white }
                }
                .frame(width: width, height: height * scale)
                .overlay(alignment: .bottom) { CardArtwork.color(0xd5d8dc).frame(height: 0.5) }
            }
        }
        // Somewhere for each section to scroll to.
        .background(alignment: .top) {
            let tops: [CGFloat] = paper.pageTops
            VStack(spacing: 0) {
                ForEach(tops.indices, id: \.self) { index in
                    let next: CGFloat = index + 1 < tops.count ? tops[index + 1] : tops[index] + 1
                    Color.clear.frame(height: (next - tops[index]) * scale).id(index)
                }
            }
            .accessibilityHidden(true)
        }
    }

    // MARK: Finding a section

    /// Laid out at its usual size and then shrunk as a whole, as a double-size card's header is.
    private func bar(go: @escaping (Int) -> Void) -> some View {
        let height: CGFloat = pages ? 30 : 27
        return GeometryReader { area in
            barContent(height: height, go: go)
                .frame(width: area.size.width / controls, height: height)
                .transformEnvironment(\.displayScale) { (display: inout CGFloat) in display *= controls }
                .scaleEffect(controls, anchor: .topLeading)
                .frame(width: area.size.width, height: height * controls, alignment: .topLeading)
        }
        .frame(height: height * controls)
    }

    private func barContent(height: CGFloat, go: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 2) {
            arrow("chevron.left", "Previous section", height, disabled: shown == 0) { go(shown - 1) }
            // Drawn beneath the menu, because a menu keeps only the text of its own label.
            sectionName
                .font(.system(size: 11, weight: .semibold)).lineLimit(1)
                .padding(.horizontal, 3)
                // Without a least width, a long name widens the card and its text wraps again.
                .frame(minWidth: 0, maxWidth: 210).frame(height: 20)
                .background(CardArtwork.color(0xc3c9d1), in: RoundedRectangle(cornerRadius: 6))
                .accessibilityHidden(true)
                .overlay { sectionMenu(go: go) }
            arrow("chevron.right", "Next section", height, disabled: shown == last) { go(shown + 1) }
        }
        .padding(.horizontal, 2)
    }

    /// With its number on the pages, unless that makes it too long.
    @ViewBuilder private var sectionName: some View {
        if pages {
            ViewThatFits(in: .horizontal) {
                Text(paper.title(shown))
                Text(paper.sections[shown].name)
            }
        } else {
            Text(paper.sections[shown].name)
        }
    }

    private func sectionMenu(go: @escaping (Int) -> Void) -> some View {
        Menu {
            ForEach(0...last, id: \.self) { index in
                Toggle(paper.title(index), isOn: Binding(get: { shown == index }, set: { _ in go(index) }))
            }
        } label: { Color.clear.contentShape(Rectangle()) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            .accessibilityLabel("Section").accessibilityValue(paper.title(shown)).help("Choose a section")
    }

    private func arrow(_ symbol: String, _ name: String, _ height: CGFloat, disabled: Bool, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold)).opacity(disabled ? 0.35 : 1)
                .foregroundStyle(WhitePaperCard.surfaceInk)
                .frame(width: 18, height: height).contentShape(Rectangle())
        }
        .buttonStyle(.card).disabled(disabled).help(name).accessibilityLabel(name)
    }
}

/// One page, drawn for exactly the pixels it covers.
private struct WhitePaperPage: View {
    let page: Int
    let height: CGFloat
    let width: CGFloat
    @Environment(\.displayScale) private var displayScale
    @State private var picture: CGImage?

    var body: some View {
        let pixels = Int((width * displayScale).rounded())
        ZStack {
            Color.white
            if let picture { Image(decorative: picture, scale: 1).resizable().interpolation(.high) }
        }
        .task(id: pixels) { picture = WhitePaper.picture(page, height: height, pixels: pixels) }
        .accessibilityElement()
        .accessibilityLabel("Page \(page + 1)")
        .accessibilityValue(WhitePaper.document?.page(at: page)?.string ?? "")
    }
}
