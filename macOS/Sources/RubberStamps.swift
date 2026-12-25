#if os(macOS)
import AppKit
#endif
import SwiftUI

struct RubberStamp: Codable, Equatable {
    static let slots = 4
    var name = ""
    var text = ""
    var blank: Bool { text.isEmpty }

    /// Always four stamps, whatever was saved.
    static func read(_ data: Data) -> [RubberStamp] {
        let saved = (try? JSONDecoder().decode([RubberStamp].self, from: data)) ?? []
        return Array((saved + Array(repeating: RubberStamp(), count: slots)).prefix(slots))
    }

    /// Names a stamp after its first few words when the name is left out.
    static func make(name: String, text: String) -> RubberStamp {
        guard name.isEmpty else { return RubberStamp(name: name, text: text) }
        let words = text.split(whereSeparator: \.isWhitespace).prefix(2).joined(separator: " ")
        return RubberStamp(name: words, text: text)
    }
}

struct RubberStampsCard: View {
    var interaction: (Bool) -> Void = { _ in }
    @AppStorage("RubberStamps") private var saved = Data()
    @State private var chosen: Int?
    @State private var pressed: Int?
    @State private var inked = false
    @AppStorage("IslandMotion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    private var animated: Bool { motion && !reducedMotion }
    private let red = CardArtwork.color(0x9c2436)
    /// The manila surface takes dark labels. A card surface of its own takes light ones.
    private var ink: Color { CardLayout.override(.rubberStamps) == nil ? CardArtwork.color(0x43240f) : .white }

    var body: some View {
        let stamps = RubberStamp.read(saved)
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                ForEach(stamps.indices, id: \.self) { index in stamp(stamps[index], index) }
            }
            paper(stamps)
        }
        .padding(.horizontal, 9).padding(.bottom, 8)
    }

    private func stamp(_ stamp: RubberStamp, _ index: Int) -> some View {
        Button { press(index) } label: {
            VStack(spacing: 1) {
                StampShape(wood: CardArtwork.color(stamp.blank ? 0xcdb08a : chosen == index ? 0xd9762f : 0xb98352),
                           pad: stamp.blank ? red.opacity(0.35) : red)
                Text(stamp.blank ? "Add" : stamp.name)
                    .font(.system(size: 11, weight: chosen == index ? .bold : .semibold))
                    .foregroundStyle(ink.opacity(stamp.blank ? 0.75 : 1))
                    .lineLimit(1).truncationMode(.tail)
            }
            .offset(y: pressed == index ? 4 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.card)
        .contextMenu {
            Button(stamp.blank ? "Add Text…" : "Edit…") { edit(index) }
            if !stamp.blank { Button("Clear Stamp") { clear(index) } }
        }
        .help(stamp.blank ? "Add text to this stamp" : "Copy “\(stamp.text.prefix(80))”. Right-click to edit.")
        .accessibilityLabel(stamp.blank ? "Add text to stamp \(index + 1)" : "Copy \(stamp.name)")
    }

    private func paper(_ stamps: [RubberStamp]) -> some View {
        let text: String = chosen.map { stamps[$0].text } ?? ""
        let hint: String = stamps.allSatisfy(\.blank) ? "Save text you use often, then press to copy it."
            : "Press a stamp to copy its text."
        return HStack(spacing: 6) {
            Text(text.isEmpty ? hint : text)
                .font(.system(size: 11)).foregroundStyle(CardArtwork.color(0x43240f).opacity(text.isEmpty ? 0.75 : 1))
                .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            if !text.isEmpty {
                Text("Copied").font(.system(size: 11, weight: .bold)).foregroundStyle(red)
                    .padding(.horizontal, 4).padding(.vertical, 1.5)
                    .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(red, lineWidth: 1.5) }
                    .rotationEffect(.degrees(-7))
                    .opacity(inked ? 0.9 : 0)
                    .accessibilityHidden(!inked)
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 34)
        .background {
            RoundedRectangle(cornerRadius: 3).fill(CardArtwork.color(0xfffdf6))
                .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
        }
    }

    private func press(_ index: Int) {
        let stamp = RubberStamp.read(saved)[index]
        guard !stamp.blank else { return edit(index) }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(stamp.text, forType: .string)
        chosen = index
        inked = false
        withAnimation(animated ? .easeIn(duration: 0.08) : nil) { pressed = index }
        Task {
            try? await Task.sleep(for: .milliseconds(animated ? 130 : 0))
            withAnimation(animated ? .easeOut(duration: 0.14) : nil) {
                pressed = nil
                inked = true
            }
        }
    }

    private func edit(_ index: Int) {
        interaction(true)
        let old = RubberStamp.read(saved)[index]
        CardPrompt.ask(old.blank ? "New Stamp" : "Edit Stamp",
                       note: "Stamps are saved on this \(Platform.device) as plain text. Don’t keep passwords here.", fields: [
            .init(label: "Name", value: old.name), .init(label: "Text to copy", value: old.text, lines: 4)
        ], ended: { interaction(false) }) { answers in
            var stamps = RubberStamp.read(saved)
            stamps[index] = answers[1].isEmpty ? RubberStamp() : RubberStamp.make(name: answers[0], text: answers[1])
            save(stamps, changed: index)
            return nil
        }
    }

    private func clear(_ index: Int) {
        var stamps = RubberStamp.read(saved)
        stamps[index] = RubberStamp()
        save(stamps, changed: index)
    }

    private func save(_ stamps: [RubberStamp], changed index: Int) {
        saved = (try? JSONEncoder().encode(stamps)) ?? saved
        // The paper shows what was last copied, which this stamp no longer holds.
        if chosen == index { chosen = nil }
    }
}

private struct StampShape: View {
    let wood: Color
    let pad: Color

    var body: some View {
        Canvas { context, size in
            let unit: CGFloat = min(size.width / 95, size.height / 84)
            context.translateBy(x: (size.width - 95 * unit) / 2, y: size.height - 84 * unit)
            context.scaleBy(x: unit, y: unit)
            let edge = CardArtwork.color(0x4d2108)
            var handle = Path()
            handle.move(to: CGPoint(x: 47.5, y: 2))
            handle.addCurve(to: CGPoint(x: 64.5, y: 17), control1: CGPoint(x: 59, y: 2), control2: CGPoint(x: 64.5, y: 8))
            handle.addCurve(to: CGPoint(x: 54.5, y: 48), control1: CGPoint(x: 64.5, y: 30), control2: CGPoint(x: 53, y: 32))
            handle.addLine(to: CGPoint(x: 40.5, y: 48))
            handle.addCurve(to: CGPoint(x: 30.5, y: 17), control1: CGPoint(x: 42, y: 32), control2: CGPoint(x: 30.5, y: 30))
            handle.addCurve(to: CGPoint(x: 47.5, y: 2), control1: CGPoint(x: 30.5, y: 8), control2: CGPoint(x: 36, y: 2))
            context.fill(handle, with: .color(wood))
            context.stroke(handle, with: .color(edge), lineWidth: 2)
            var shine = Path()
            shine.move(to: CGPoint(x: 38, y: 13))
            shine.addQuadCurve(to: CGPoint(x: 47, y: 8), control: CGPoint(x: 41, y: 8))
            context.stroke(shine, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            let block = Path(roundedRect: CGRect(x: 4, y: 48, width: 87, height: 27), cornerRadius: 4)
            context.fill(block, with: .color(CardArtwork.color(0x8a4a1f)))
            context.stroke(block, with: .color(edge), lineWidth: 2)
            context.fill(Path(CGRect(x: 8, y: 51, width: 79, height: 3)), with: .color(CardArtwork.color(0xc98a50)))
            context.fill(Path(CGRect(x: 6, y: 75, width: 83, height: 8)), with: .color(pad))
        }
        .accessibilityHidden(true)
    }
}
