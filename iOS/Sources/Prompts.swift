import SwiftUI
import UIKit

extension UIViewController {
    /// The view controller in front, which is the one that can present another.
    @MainActor static var front: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.keyWindow?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }
}

/// The Mac's small form for text that doesn't fit in a card, as a sheet.
@MainActor
enum CardPrompt {
    struct Field {
        let label: String
        var value = ""
        var lines = 1
    }

    /// Hands over the trimmed answers in order. `accept` returns what to say when they won't do, and the form
    /// stays open. `ended` runs once the form has closed, also after Cancel.
    static func ask(_ title: String, note: String = "", confirm: String = "Save", fields: [Field],
                    ended: @escaping () -> Void = {}, accept: @escaping ([String]) -> String?) {
        guard let front = UIViewController.front else { return ended() }
        let form = PromptForm(title: title, note: note, confirm: confirm, fields: fields, accept: accept)
        let host = UIHostingController(rootView: form.onDisappear(perform: ended))
        host.sheetPresentationController?.detents = [.medium(), .large()]
        front.present(host, animated: true)
    }
}

private struct PromptForm: View {
    let title: String
    @State var note: String
    let confirm: String
    @State var fields: [CardPrompt.Field]
    let accept: ([String]) -> String?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Int?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(fields.indices, id: \.self) { index in
                        LabeledContent {
                            TextField(fields[index].label, text: $fields[index].value, prompt: Text(""),
                                      axis: fields[index].lines > 1 ? .vertical : .horizontal)
                                .lineLimit(fields[index].lines, reservesSpace: true)
                                .textInputAutocapitalization(fields[index].lines > 1 ? .sentences : .never)
                                .autocorrectionDisabled(fields[index].lines == 1)
                                .focused($focused, equals: index)
                                .accessibilityLabel(fields[index].label)
                        } label: {
                            Text(fields[index].label).font(.footnote).foregroundStyle(.secondary)
                        }
                        .labeledContentStyle(Stacked())
                    }
                } footer: {
                    Text(note)
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(confirm, action: finish) }
            }
        }
        .onAppear { focused = 0 }
    }

    private func finish() {
        let answers = fields.map { $0.value.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let problem = accept(answers) { note = problem } else { dismiss() }
    }

    private struct Stacked: LabeledContentStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack(alignment: .leading, spacing: 3) {
                configuration.label
                configuration.content
            }
        }
    }
}

@MainActor
enum SharePicture {
    static func show(_ picture: UIImage) {
        UIViewController.front?.present(UIActivityViewController(activityItems: [picture], applicationActivities: nil), animated: true)
    }
}

/// The system's color picker. Its eyedropper can sample anything this app is showing.
@MainActor
final class PhoneColorPicker: NSObject, UIColorPickerViewControllerDelegate {
    private static var current: PhoneColorPicker?
    private var chosen: UIColor?
    private let done: (UIColor?) -> Void

    private init(done: @escaping (UIColor?) -> Void) { self.done = done }

    static func show(starting: UInt32?, done: @escaping (UIColor?) -> Void) {
        guard current == nil, let front = UIViewController.front else { return done(nil) }
        let delegate = PhoneColorPicker(done: done)
        current = delegate
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = false
        if let starting { picker.selectedColor = ModuleBackground.Color(hex: starting).appKitColor }
        picker.delegate = delegate
        front.present(picker, animated: true)
    }

    func colorPickerViewController(_ picker: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) { chosen = color }

    func colorPickerViewControllerDidFinish(_ picker: UIColorPickerViewController) {
        Self.current = nil
        done(chosen)
    }
}
