import AppKit
import Foundation

struct DeliveryUpdate: Decodable {
    let status: String
    let est_delivery_date: String?
    let public_url: URL?
    var stage: Int? {
        switch status {
        case "pre_transit": 1
        case "in_transit": 2
        case "out_for_delivery", "available_for_pickup": 3
        case "delivered": 4
        default: nil
        }
    }
    var date: Date? {
        guard let est_delivery_date else { return nil }
        return ISO8601DateFormatter().date(from: est_delivery_date)
    }
}

// Only existing trackers are read. Credentials live in memory until disconnect or quit.
@MainActor final class DeliveryUpdates: ObservableObject {
    static let shared = DeliveryUpdates()
    private var key = ""
    @Published private(set) var connected = false
    @Published private(set) var error = ""
    func disconnect() {
        key = ""
        connected = false
        error = ""
    }
    func connect() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Connect EasyPost"
        alert.informativeText =
            "Use an existing tracker and your own API key. This session reads tracking details from EasyPost every 15 minutes while the card is visible. The key is not saved."
        let field = NSSecureTextField(frame: CGRect(x: 0, y: 0, width: 305, height: 24))
        field.placeholderString = "EasyPost API key"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: "Connect")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        key = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        connected = !key.isEmpty
    }
    func fetch(_ id: String) async -> DeliveryUpdate? {
        guard connected, id.range(of: "^trk_[a-zA-Z0-9]+$", options: .regularExpression) != nil,
            let url = URL(string: "https://api.easypost.com/v2/trackers/" + id)
        else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue(
            "Basic " + Data((key + ":").utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let result = try JSONDecoder().decode(DeliveryUpdate.self, from: data)
            error = ""
            return connected ? result : nil
        } catch {
            if !Task.isCancelled && connected { self.error = "Check tracker ID and key" }
            return nil
        }
    }
}
