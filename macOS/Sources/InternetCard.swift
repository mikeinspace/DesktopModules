import CoreLocation
import CoreWLAN
import Darwin
import Network
import SwiftUI

struct InterfaceTraffic {
  let received: UInt32
  let sent: UInt32

  static func read() -> [String: Self] {
    var first: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&first) == 0, let first else { return [:] }
    defer { freeifaddrs(first) }
    var result: [String: Self] = [:]
    var entry: UnsafeMutablePointer<ifaddrs>? = first
    while let pointer = entry {
      let item = pointer.pointee
      entry = item.ifa_next
      guard item.ifa_addr?.pointee.sa_family == UInt8(AF_LINK),
        let info = item.ifa_data?.assumingMemoryBound(to: if_data.self).pointee
      else { continue }
      let name = String(cString: item.ifa_name)
      if name.hasPrefix("en") {
        result[name] = Self(received: info.ifi_ibytes, sent: info.ifi_obytes)
      }
    }
    return result
  }

  // Compare each adapter separately so connecting a dock doesn't add its lifetime traffic.
  static func rate(from old: [String: Self], to new: [String: Self], seconds: Double)
    -> TrafficRate?
  {
    guard seconds > 0, seconds < 4 else { return nil }
    // A counter can wrap at 4 GiB or restart from zero when an adapter resets.
    func delta(_ current: UInt32, _ previous: UInt32) -> Double {
      guard current >= previous || previous > UInt32.max / 2 else { return 0 }
      return Double(current &- previous)
    }
    var down = 0.0
    var up = 0.0
    var matched = false
    for (name, current) in new {
      guard let previous = old[name] else { continue }
      matched = true
      down += delta(current.received, previous.received)
      up += delta(current.sent, previous.sent)
    }
    return matched ? TrafficRate(down: down / seconds, up: up / seconds) : nil
  }
}

struct TrafficRate {
  let down: Double
  let up: Double

  static func display(_ value: Double) -> (amount: String, unit: String) {
    var scaled = value
    var unit = "B/s"
    for next in ["KB/s", "MB/s", "GB/s"] where scaled >= 999.5 {
      scaled /= 1000
      unit = next
    }
    let digits = unit == "B/s" || scaled >= 100 ? 0 : 1
    return (scaled.formatted(.number.precision(.fractionLength(digits))), unit)
  }
}

@MainActor
final class WiFiName: NSObject, ObservableObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  @Published private(set) var name: String?
  @Published private(set) var status = CLAuthorizationStatus.notDetermined

  override init() {
    super.init()
    manager.delegate = self
    status = manager.authorizationStatus
  }

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    Task { @MainActor [weak self] in self?.status = manager.authorizationStatus }
  }

  func allow() {
    NSApp.activate()
    if manager.authorizationStatus == .notDetermined {
      DispatchQueue.main.async { [manager] in manager.requestWhenInUseAuthorization() }
    } else if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
    {
      NSWorkspace.shared.open(url)
    }
  }

  func refresh(enabled: Bool) {
    let status = manager.authorizationStatus
    if self.status != status { self.status = status }
    guard enabled, status == .authorizedAlways else {
      name = nil
      return
    }
    let value = CWWiFiClient.shared().interface()?.ssid()
    name = value?.isEmpty == false ? value : nil
  }
}

struct InternetCard: View {
  @Environment(\.macAccent) private var macAccent
  @Environment(\.themeCraft) private var craft
  @StateObject private var wifi = WiFiName()
  @AppStorage("ShowWiFiName") private var showName = true
  @State private var connection = "Checking…"
  @State private var history: [TrafficRate] = []
  @State private var latency = "Latency"
  @State private var testing = false
  @State private var test: Task<Void, Never>?
  @State private var monitor: NWPathMonitor?
  @State private var cursor: Double?
  private var wireless: Bool { connection == "Wi-Fi" }
  private var offline: Bool { connection == "Offline" }
  private var title: String { wireless && showName ? (wifi.name ?? connection) : connection }

  var body: some View {
    VStack(spacing: 5) {
      HStack(spacing: 5) {
        Image(systemName: wireless ? "wifi" : offline ? "wifi.slash" : "network")
          .foregroundStyle(offline ? Color.orange : macAccent ?? CardArtwork.color(0x77ebd5))
        if wireless {
          Menu {
            if let name = wifi.name, showName {
              Text(name)
              Button("Hide Wi-Fi name") { showName = false }
            } else {
              let denied = wifi.status == .denied || wifi.status == .restricted
              Button(denied ? "Open Location Services…" : "Show Wi-Fi name") {
                showName = true
                if denied || wifi.status == .notDetermined {
                  wifi.allow()
                } else {
                  wifi.refresh(enabled: true)
                }
              }
              if denied || wifi.status == .notDetermined {
                Text("Location access lets macOS share the network name.")
              }
            }
          } label: {
            Text(title).lineLimit(1).truncationMode(.tail)
          }.menuStyle(.borderlessButton).tint(.primary)
            .help(showName ? (wifi.name ?? "Show Wi-Fi name") : "Show Wi-Fi name")
        } else {
          Text(connection).lineLimit(1)
        }
        Spacer(minLength: 0)
        Button(action: measure) {
          HStack(spacing: 4) {
            Image(systemName: "stopwatch")
            Text(latency).monospacedDigit()
          }
          .padding(.horizontal, 7).frame(height: 20)
          .background(.primary.opacity(0.11), in: Capsule())
        }
        .buttonStyle(.card).fixedSize().disabled(testing || offline)
        .help("Measure an HTTPS request to Apple. Click again to retest.")
      }.cardFont(size: 11, weight: .semibold, design: .rounded).frame(height: 20)
      HStack(spacing: 6) {
        lane(true)
        lane(false)
      }
    }
    .task { await sample() }
    .onChange(of: wifi.status) { wifi.refresh(enabled: wireless && showName) }
    .onChange(of: showName) { wifi.refresh(enabled: wireless && showName) }
    .onDisappear {
      monitor?.cancel()
      monitor = nil
      test?.cancel()
      testing = false
    }
  }

  private func lane(_ down: Bool) -> some View {
    let tint: Color
    if let craft, craft.isPixel {
      // Blue and orange fade into the pixel themes' own backgrounds.
      tint = craft.ink
    } else {
      tint = macAccent == nil ? CardArtwork.color(down ? 0x63ecff : 0xffb181) : (down ? Color.blue : .orange)
    }
    let values = history.map { down ? $0.down : $0.up }
    let index =
      cursor.map { Int(($0 * Double(max(0, values.count - 1))).rounded()) } ?? (values.count - 1)
    let selected = values.indices.contains(index) ? values[index] : nil
    let speed = selected.map(TrafficRate.display)
    let age = values.count - 1 - index
    let label = down ? "Download" : "Upload"
    return VStack(alignment: .leading, spacing: 1) {
      HStack(spacing: 4) {
        Image(systemName: down ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
        Text(age > 0 ? "\(age)s ago" : label)
      }
      .cardFont(size: 11, weight: .semibold, design: .rounded)
      .foregroundStyle(tint).padding(.horizontal, 6)
      HStack(alignment: .firstTextBaseline, spacing: 3) {
        Text(speed?.amount ?? "—").cardFont(size: 18, weight: .bold, design: .rounded)
        Text(speed?.unit ?? "B/s").cardFont(size: 11, weight: .medium)
          .fadedText(0.8)
      }.lineLimit(1).minimumScaleFactor(0.75).monospacedDigit().padding(.horizontal, 6)
      GeometryReader { proxy in
        TrafficPlot(values: values, tint: tint, selected: index)
          .contentShape(Rectangle())
          .onContinuousHover { phase in
            switch phase {
            case .active(let point):
              cursor = min(1, max(0, (point.x - 4) / max(1, proxy.size.width - 8)))
            case .ended: cursor = nil
            }
          }
      }
    }
    .padding(.top, 5)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(tint.opacity(0.075))
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(0.16)))
    .help("\(label) • Last \(values.count) seconds • Each graph scales to its own peak")
  }

  private func measure() {
    guard !testing else { return }
    testing = true
    latency = "Testing…"
    test = Task {
      let start = ProcessInfo.processInfo.systemUptime
      do {
        var request = URLRequest(
          url: URL(string: "https://www.apple.com/library/test/success.html")!,
          cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
        request.httpMethod = "HEAD"
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode)
        else { throw URLError(.badServerResponse) }
        guard !Task.isCancelled else { return }
        latency = "\(Int((ProcessInfo.processInfo.systemUptime - start) * 1000)) ms"
      } catch {
        guard !Task.isCancelled else { return }
        latency = "Retry"
      }
      testing = false
    }
  }

  private func sample() async {
    let path = NWPathMonitor()
    monitor = path
    path.pathUpdateHandler = { [weak path] current in
      let label =
        current.status != .satisfied
        ? "Offline"
        : current.usesInterfaceType(.wifi)
          ? "Wi-Fi" : current.usesInterfaceType(.wiredEthernet) ? "Ethernet" : "Connected"
      DispatchQueue.main.async {
        guard let path, monitor === path else { return }
        connection = label
        wifi.refresh(enabled: wireless && showName)
        test?.cancel()
        testing = false
        latency = "Latency"
      }
    }
    path.start(queue: .global(qos: .utility))
    var last = InterfaceTraffic.read()
    var time = ProcessInfo.processInfo.systemUptime
    var tick = 0
    while !Task.isCancelled {
      do { try await Task.sleep(for: .seconds(1)) } catch { return }
      let next = InterfaceTraffic.read()
      let now = ProcessInfo.processInfo.systemUptime
      if let rate = InterfaceTraffic.rate(from: last, to: next, seconds: now - time) {
        if history.count >= 60 { history.removeFirst() }
        history.append(rate)
      } else {
        history.removeAll()
      }
      tick += 1
      if tick.isMultiple(of: 10) { wifi.refresh(enabled: wireless && showName) }
      last = next
      time = now
    }
  }
}

private struct TrafficPlot: View {
  let values: [Double]
  let tint: Color
  let selected: Int

  var body: some View {
    Canvas { context, size in
      let peak = max(1, values.max() ?? 0)
      let base = size.height - 4
      for i in 1...3 {
        let x = size.width * CGFloat(i) / 4
        context.fill(
          Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(tint.opacity(0.11)))
      }
      guard !values.isEmpty else { return }
      func point(_ i: Int) -> CGPoint {
        let fraction = values.count == 1 ? 1 : CGFloat(i) / CGFloat(values.count - 1)
        return CGPoint(x: 4 + (size.width - 8) * fraction, y: base - (base - 3) * values[i] / peak)
      }
      var line = Path()
      line.move(to: point(0))
      for i in values.indices.dropFirst() { line.addLine(to: point(i)) }
      var fill = line
      fill.addLine(to: CGPoint(x: size.width - 4, y: size.height))
      fill.addLine(to: CGPoint(x: 4, y: size.height))
      fill.closeSubpath()
      if values.count > 1 {
        context.fill(
          fill,
          with: .linearGradient(
            Gradient(colors: [tint.opacity(0.48), tint.opacity(0)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      }
      context.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
      if values.indices.contains(selected) {
        let p = point(selected)
        context.fill(
          Path(ellipseIn: CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)),
          with: .color(tint))
      }
    }.accessibilityHidden(true)
  }
}
