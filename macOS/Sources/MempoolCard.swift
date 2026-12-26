import SwiftUI

struct MempoolSnapshot {
  struct Projection: Decodable { let medianFee: Double }
  struct Block: Decodable {
    let id: String
    let height: Int
    let timestamp: TimeInterval
  }
  struct Fees: Decodable {
    let hourFee: Double
    let halfHourFee: Double
    let fastestFee: Double
  }
  let projections: [Projection]
  let block: Block
  let fees: Fees
  let updated = Date()

  init(projected: Data, blocks: Data, recommended: Data) throws {
    let decoder = JSONDecoder()
    projections = try decoder.decode([Projection].self, from: projected)
    fees = try decoder.decode(Fees.self, from: recommended)
    guard let latest = try decoder.decode([Block].self, from: blocks).first,
      latest.id.count == 64, latest.id.allSatisfy({ $0.isHexDigit }),
      latest.height > 0, latest.timestamp > 0,
      projections.allSatisfy({ $0.medianFee >= 0 }),
      min(fees.hourFee, fees.halfHourFee, fees.fastestFee) >= 0
    else { throw URLError(.cannotParseResponse) }
    block = latest
  }

  func isNewBlock(after previous: MempoolSnapshot?) -> Bool {
    guard let previous else { return false }
    return block.height > previous.block.height && updated.timeIntervalSince(previous.updated) < 180
  }

  static func rate(_ value: Double) -> String {
    if value > 0 && value < 0.01 { return "<0.01" }
    return value.formatted(.number.precision(.fractionLength(0...2)))
  }

  func projectedRate(_ index: Int) -> String {
    guard projections.indices.contains(index) else { return "—" }
    return Self.rate(projections[index].medianFee) + " sat/vB"
  }

  func age(at now: Date) -> String {
    let seconds = max(0, now.timeIntervalSince1970 - block.timestamp)
    if seconds < 60 { return "<1m ago" }
    return seconds < 3600 ? "\(Int(seconds / 60))m ago" : "\(Int(seconds / 3600))h ago"
  }
}

@MainActor
final class MempoolFeed: ObservableObject {
  static let shared = MempoolFeed()
  @Published private(set) var snapshot: MempoolSnapshot?
  @Published private(set) var failed = false
  private(set) var alertUntil = Date.distantPast

  private var nextRefresh = Date.distantPast
  private var pending: Task<Void, Never>?

  // The card and the rotating display can overlap during an Island transition.
  // A disappearing view must not cancel the other view's request or reset backoff.
  func watch() async {
    while !Task.isCancelled {
      await refreshIfDue()
      let delay = min(60, max(0, nextRefresh.timeIntervalSinceNow))
      do { try await Task.sleep(for: .seconds(delay)) } catch { return }
    }
  }

  func refreshIfDue(load: @escaping () async throws -> MempoolSnapshot = MempoolFeed.fetch) async {
    if let pending { await pending.value; return }
    guard nextRefresh <= Date() else { return }
    let request = Task {
      defer {
        nextRefresh = Date().addingTimeInterval(60)
        pending = nil
      }
      do {
        let data = try await load()
        if data.isNewBlock(after: snapshot) { alertUntil = data.updated.addingTimeInterval(4) }
        snapshot = data
        failed = false
      } catch {
        failed = true
      }
    }
    pending = request
    await request.value
  }

  private nonisolated static func fetch() async throws -> MempoolSnapshot {
    async let projected = StudioFeed.read(URL(string: "https://mempool.space/api/v1/fees/mempool-blocks")!)
    async let blocks = StudioFeed.read(URL(string: "https://mempool.space/api/blocks")!)
    async let fees = StudioFeed.read(URL(string: "https://mempool.space/api/v1/fees/recommended")!)
    return try await MempoolSnapshot(projected: projected, blocks: blocks, recommended: fees)
  }
}

struct MempoolCard: View {
  let now: Date
  @ObservedObject private var feed = MempoolFeed.shared
  var body: some View {
    Group {
      if let snapshot = feed.snapshot {
        MempoolContent(
          snapshot: snapshot, now: now,
          stale: feed.failed || now.timeIntervalSince(snapshot.updated) > 120)
      } else if feed.failed {
        Link("Open mempool.space ↗", destination: URL(string: "https://mempool.space")!)
          .font(.system(size: 11)).help("Data unavailable. Retrying in one minute.")
      } else {
        ProgressView().controlSize(.small).accessibilityLabel("Loading mempool.space")
      }
    }.task { await feed.watch() }
  }
}

struct MempoolContent: View {
  let snapshot: MempoolSnapshot
  let now: Date
  let stale: Bool
  @AppStorage("IslandMotion") private var motion = true
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.cardExtraHeight) private var extra
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 5) {
        projected(1, title: "~20 min", color: 0x20855e)
        projected(0, title: "Next", color: 0x1ca36b)
        Path { path in
          path.move(to: .zero)
          path.addLine(to: CGPoint(x: 0, y: 49 + extra))
        }.stroke(.white.opacity(0.52), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(
          width: 1, height: 49 + extra)
        Link(destination: URL(string: "https://mempool.space/block/" + snapshot.block.id)!) {
          MempoolTile(
            title: snapshot.age(at: now), value: "#\(snapshot.block.height)", color: 0x6957c6)
        }.help("Open mined block #\(snapshot.block.height)")
      }
      .id(snapshot.block.id)
      .transition(
        .asymmetric(insertion: .offset(x: -10).combined(with: .opacity), removal: .opacity)
      )
      .animation(motion && !reduced ? .easeOut(duration: 0.3) : nil, value: snapshot.block.id)
      .padding(.horizontal, 11).padding(.top, 3)
      Spacer(minLength: 0)
      if stale {
        Text("Last updated " + snapshot.updated.formatted(date: .omitted, time: .shortened))
          .font(.system(size: 11)).foregroundStyle(.orange)
      }
      HStack(spacing: 0) {
        fee("Low", snapshot.fees.hourFee, 0x69e5b1)
        separator
        fee("Medium", snapshot.fees.halfHourFee, 0xffda72)
        separator
        fee("High", snapshot.fees.fastestFee, 0xff9776)
      }.padding(.horizontal, 5).padding(.bottom, 9)
    }.foregroundStyle(.white).buttonStyle(.card).lineLimit(1).minimumScaleFactor(0.72)
  }

  private var separator: some View {
    Rectangle().fill(.white.opacity(0.14)).frame(width: 1, height: 26)
  }

  private func projected(_ index: Int, title: String, color: UInt32) -> some View {
    Link(destination: URL(string: "https://mempool.space/mempool-block/\(index)")!) {
      MempoolTile(title: title, value: snapshot.projectedRate(index), color: color)
    }.help("Projected block • median fee rate • timing is approximate")
  }

  private func fee(_ label: String, _ rate: Double, _ color: UInt32) -> some View {
    VStack(spacing: 2) {
      Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(
        CardArtwork.color(0xc4cce4))
      HStack(alignment: .firstTextBaseline, spacing: 3) {
        Text(MempoolSnapshot.rate(rate)).font(.system(size: 16, weight: .bold, design: .rounded))
          .foregroundStyle(CardArtwork.color(color))
        Text("sat/vB").font(.system(size: 11, weight: .medium))
      }
    }.frame(maxWidth: .infinity)
      .accessibilityElement(children: .combine)
  }
}

private struct MempoolTile: View {
  let title: String
  let value: String
  let color: UInt32
  @Environment(\.cardExtraHeight) private var extra
  var body: some View {
    let tint = CardArtwork.color(color)
    return ZStack {
      Canvas { c, s in
        let w = s.width
        let h = s.height
        func poly(_ points: [CGPoint], _ color: Color) {
          var p = Path()
          p.addLines(points)
          p.closeSubpath()
          c.fill(p, with: .color(color))
        }
        let top: [CGPoint] = [
          .init(x: 0, y: 5), .init(x: 6, y: 0), .init(x: w, y: 0), .init(x: w - 6, y: 5),
        ]
        let side: [CGPoint] = [
          .init(x: w - 6, y: 5), .init(x: w, y: 0), .init(x: w, y: h - 5), .init(x: w - 6, y: h),
        ]
        poly(top, tint)
        poly(top, .white.opacity(0.29))
        poly(side, tint)
        poly(side, .black.opacity(0.34))
      }
      LinearGradient(colors: [tint, tint.opacity(0.66)], startPoint: .top, endPoint: .bottom)
        .overlay {
          VStack(spacing: 3) {
            Text(title).font(.system(size: 11, weight: .medium))
            Text(value).font(.system(size: 11, weight: .bold, design: .rounded))
          }.lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 2)
        }.padding(.top, 5).padding(.trailing, 6)
    }.frame(height: 49 + extra).contentShape(Rectangle())
  }
}
