import SwiftUI

// NOAA fractional-year approximation. Solar minutes are independent of the Mac's time zone.
// https://www.gml.noaa.gov/grad/solcalc/solareqns.PDF
struct SolarArc {
  let day: Bool
  let progress: Double

  init(date: Date, latitude: Double, longitude: Double) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    let ordinal = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    let year = calendar.range(of: .day, in: .year, for: date)?.count ?? 365
    let minutes = date.timeIntervalSince(calendar.startOfDay(for: date)) / 60
    let g = 2 * Double.pi * (Double(ordinal - 1) + minutes / 1440 - 0.5) / Double(year)
    let correction =
      229.18
      * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g)
        - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
    let dec =
      0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g)
      + 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
    let lat = latitude * .pi / 180
    let angle = (cos(90.833 * .pi / 180) - sin(lat) * sin(dec)) / (cos(lat) * cos(dec))
    let half = acos(min(1, max(-1, angle))) / (2 * Double.pi)
    let solar = (minutes + correction + longitude * 4) / 1440
    let fraction = solar - floor(solar)
    day = half > 0 && abs(fraction - 0.5) <= half
    if day {
      progress = 0.5 + (fraction - 0.5) / (2 * half)
    } else {
      progress = 0.5 + (fraction < 0.5 ? fraction : fraction - 1) / (1 - 2 * half)
    }
  }
}

struct DaylightStrip: View {
  let sun: SolarArc
  var body: some View {
    Canvas { c, s in
      let tint: Color = sun.day ? .orange : .indigo
      let glow: CGFloat = 12
      func point(_ p: Double) -> CGPoint {
        CGPoint(x: glow + (s.width - 2 * glow) * p,
                y: s.height - glow - (s.height - 2 * glow) * sin(p * .pi))
      }
      var arc = Path()
      arc.move(to: point(0))
      for i in 1...64 { arc.addLine(to: point(Double(i) / 64)) }
      c.stroke(
        Path(CGRect(x: 4, y: s.height - glow, width: s.width - 8, height: 0.4)),
        with: .color(.white.opacity(0.2)), lineWidth: 0.4)
      c.stroke(arc, with: .color(tint.opacity(0.5)), lineWidth: 1)
      c.stroke(arc.trimmedPath(from: 0, to: sun.progress), with: .color(tint), lineWidth: 1.4)
      let p = point(sun.progress)
      let disc = CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)
      c.fill(
        Path(ellipseIn: disc.insetBy(dx: 4 - glow, dy: 4 - glow)),
        with: .radialGradient(
          Gradient(colors: [tint.opacity(0.8), .clear]), center: p, startRadius: 1, endRadius: glow))
      if sun.day {
        c.fill(Path(ellipseIn: disc), with: .color(.yellow))
      } else {
        c.draw(Image(systemName: "moon.fill"), in: disc.insetBy(dx: -1, dy: -1))
      }
    }
  }
}

struct MoonReading {
  let cycle: Double
  init(_ date: Date) {
    // Mean synodic months since the January 6, 2000 new moon, 18:14 UTC.
    let months = (date.timeIntervalSince1970 - 947_182_440) / (29.530588853 * 86400)
    cycle = months - floor(months)
  }
  var fraction: Double { (1 - cos(cycle * 2 * .pi)) / 2 }
  var name: String {
    [
      "New moon", "Waxing crescent", "First quarter", "Waxing gibbous", "Full moon",
      "Waning gibbous", "Last quarter", "Waning crescent",
    ][Int((cycle * 8).rounded()) % 8]
  }
  var detail: String { "≈ \(Int((fraction*100).rounded()))% illuminated" }
  var summary: String { name + ", " + detail }
}

struct MoonStrip: View {
  let moon: MoonReading
  var body: some View {
    HStack(spacing: 6) {
      VStack(alignment: .leading, spacing: 1) {
        Text(moon.name).font(.system(size: 12, weight: .semibold))
        Text(moon.detail).font(.system(size: 10)).foregroundStyle(.primary.opacity(0.75))
      }.layoutPriority(1)
      Canvas { c, s in
        let x = s.width / 2
        for i in 0..<17 {
          let r = i % 2 == 0 ? 1.0 : 1.6
          c.fill(
            Path(
              ellipseIn: CGRect(
                x: Double(i * 13 % 31) / 31 * s.width, y: Double(i * 11 % 28), width: r, height: r)),
            with: .color(.cyan.opacity(0.5)))
        }
        let disc = Path(ellipseIn: CGRect(x: x - 13, y: 2, width: 26, height: 26))
        c.fill(disc, with: .color(Color(red: 0.14, green: 0.19, blue: 0.29)))
        var light = Path()
        for i in 0...100 {
          let t = Double(i) * .pi / 100
          let side = moon.cycle < 0.5 ? 13.0 : -13.0
          let p = CGPoint(x: x + side * sin(t), y: 15 - 13 * cos(t))
          if i == 0 { light.move(to: p) } else { light.addLine(to: p) }
        }
        for i in (0...100).reversed() {
          let t = Double(i) * .pi / 100
          let side = moon.cycle < 0.5 ? 13.0 : -13.0
          light.addLine(
            to: CGPoint(x: x + side * sin(t) * (1 - 2 * moon.fraction), y: 15 - 13 * cos(t)))
        }
        c.fill(light, with: .color(Color(red: 0.89, green: 0.92, blue: 1)))
        c.clip(to: light)
        for i in 0..<9 {
          let d = Double(2 + i % 3)
          c.fill(
            Path(
              ellipseIn: CGRect(
                x: x - 10 + Double(i * 7 % 18), y: 6 + Double(i * 5 % 17), width: d, height: d)),
            with: .color(.indigo.opacity(0.14)))
        }
      }.frame(minWidth: 30, maxWidth: 76, minHeight: 30, maxHeight: 30)
    }
  }
}

struct TrafficStrip: View {
  let sample: Bool
  let clock: String
  @State private var history: [TrafficRate] = []
  var body: some View {
    let values =
      sample
      ? (0..<28).map {
        TrafficRate(down: Double(($0 * 7) % 17) * 1e6, up: Double(($0 * 5) % 11) * 1e5)
      } : history
    HStack(spacing: 7) {
      if let rate = values.last {
        let label = TrafficRate.display(rate.down)
        Text("↓ " + label.amount + " " + label.unit).font(.system(size: 12, weight: .semibold))
          .monospacedDigit().layoutPriority(1)
      } else {
        Text(clock).monospacedDigit()
      }
      Canvas { c, s in
        let peak = max(1, values.map { max($0.down, $0.up) }.max() ?? 0)
        let step = s.width / 28
        for (i, value) in values.reversed().enumerated() {
          let x = s.width - Double(i + 1) * step
          let down = max(1, 12 * sqrt(value.down / peak))
          let up = max(1, 12 * sqrt(value.up / peak))
          c.fill(
            Path(
              roundedRect: CGRect(x: x, y: 13 - down, width: step * 0.7, height: down),
              cornerRadius: 1), with: .color(.mint))
          c.fill(
            Path(roundedRect: CGRect(x: x, y: 15, width: step * 0.7, height: up), cornerRadius: 1),
            with: .color(.indigo))
        }
      }.frame(height: 28)
    }.task {
      guard !sample else { return }
      var previous = InterfaceTraffic.read()
      var last = ProcessInfo.processInfo.systemUptime
      while !Task.isCancelled {
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        let now = ProcessInfo.processInfo.systemUptime
        let current = InterfaceTraffic.read()
        if let value = InterfaceTraffic.rate(from: previous, to: current, seconds: now - last) {
          history = Array((history + [value]).suffix(28))
        } else {
          history = []
        }
        previous = current
        last = now
      }
    }
  }
}

@propertyWrapper private struct MotionPaused: DynamicProperty {
  @Environment(\.accessibilityReduceMotion) var reduced
  @AppStorage("IslandMotion") var enabled = true
  var wrappedValue: Bool { reduced || !enabled }
}

struct GardenStrip: View {
  let sample: Bool
  @AppStorage(GardenProgress.key) private var data = Data()
  @MotionPaused private var paused: Bool
  var body: some View {
    let garden = GardenProgress(data: data)
    let growth = sample || garden.started == nil ? 3 : garden.growth
    TimelineView(.animation(minimumInterval: 1 / 10, paused: paused)) { frame in
      let t = paused ? 0 : frame.date.timeIntervalSinceReferenceDate
      Canvas { c, s in
        let palette: [Color] = [.pink, .yellow, .pink, .purple, .white, .orange, .cyan]
        func pixel(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
          c.fill(
            Path(CGRect(x: x.rounded(), y: y.rounded(), width: w, height: h)), with: .color(color))
        }
        let count = max(3, Int(s.width / 11))
        for i in 0..<count {
          let x = (Double(i) + 0.5) * s.width / Double(count)
          let y = 23 - Double(growth * (3 + i * 7 % 4))
          let sway = round(sin(t * 2 + Double(i)))
          pixel(x, y, 2, 26 - y, .green)
          pixel(x - 2, y + 2, 3, 2, .mint)
          pixel(x + 1, y + 4, 3, 2, .green)
          if growth >= 2 && i % 3 != 0 {
            let flower = palette[
              garden.seed > 0 && garden.seed < palette.count ? garden.seed : i % palette.count]
            pixel(x + sway - 2, y - 1, 6, 2, flower)
            pixel(x + sway, y - 3, 2, 6, flower)
            pixel(x + sway, y - 1, 2, 2, .yellow)
          }
        }
        for i in 0..<Int(s.width / 2) {
          pixel(Double(i * 2), Double(25 - i % 2), 2, 2, i % 3 == 0 ? .green : .mint.opacity(0.5))
        }
        if sample || garden.decoration > 0 {
          pixel(4, 21, 3, 5, .white)
          pixel(2, 19, 7, 3, garden.decoration == 2 ? .yellow : .red)
        }
        let x = s.width * (0.5 + 0.37 * cos(t * 0.8))
        let y = 4 + 2 * sin(t * 2)
        pixel(x, y, 2, 3, .orange)
        let d = 2 + round(sin(9 * t))
        pixel(x - d, y - 1, 2, 2, .yellow)
        pixel(x + d, y - 1, 2, 2, .yellow)
      }
    }
  }
}

struct LifeStrip: View {
  @MotionPaused private var paused: Bool
  @State private var board = LifeBoard.make(.garden, columns: 44)
  var body: some View {
    Canvas { c, s in
      let step = s.width / Double(board.columns)
      for cell in board.live {
        let x = Double(cell % board.columns) * step
        let y = Double(cell / board.columns) * s.height / 12
        c.fill(Path(CGRect(x: x, y: y, width: step * 0.82, height: 1.9)), with: .color(.cyan))
      }
    }.task(id: paused) {
      guard !paused else { return }
      var generation = 0
      while !Task.isCancelled {
        do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
        var next = board
        next.advance()
        generation += 1
        if next.live.isEmpty || next == board || generation >= 160 {
          next = .make(.garden, columns: 44)
          generation = 0
        }
        board = next
      }
    }
  }
}

struct MatrixTicker: View {
  let message: String
  let clock: String
  @MotionPaused private var paused: Bool
  @State private var start = Date()
  // Each integer encodes one seven-dot column.
  private static let glyphs: [Character: [Int]] = [
    "0": [62, 81, 73, 69, 62], "1": [0, 66, 127, 64, 0], "2": [98, 81, 73, 73, 70],
    "3": [34, 65, 73, 73, 54],
    "4": [24, 20, 18, 127, 16], "5": [39, 69, 69, 69, 57], "6": [60, 74, 73, 73, 48],
    "7": [1, 113, 9, 5, 3],
    "8": [54, 73, 73, 73, 54], "9": [6, 73, 73, 41, 30], ":": [0, 54, 54, 0], "°": [2, 5, 2],
    "A": [126, 9, 9, 9, 126], "B": [127, 73, 73, 73, 54], "C": [62, 65, 65, 65, 34],
    "D": [127, 65, 65, 34, 28],
    "M": [127, 2, 12, 2, 127], "P": [127, 9, 9, 9, 6], "T": [1, 1, 127, 1, 1], "-": [8, 8, 8],
    " ": [0, 0],
  ]
  static func columns(_ text: String) -> [Int] {
    text.uppercased().flatMap { (glyphs[$0] ?? [0, 0]) + [0] }
  }
  var body: some View {
    let columns = Self.columns((paused ? clock : message) + "    ")
    TimelineView(.animation(minimumInterval: 1 / 20, paused: paused)) { frame in
      let elapsed = max(0, frame.date.timeIntervalSince(start))
      Canvas { c, s in
        guard s.width > 0 else { return }
        let step = min(2.85, s.width / Double(min(55, columns.count)))
        let n = Int(s.width / step)
        let offset = paused ? 0 : Int(elapsed * 12) % max(n, columns.count)
        let gap = max(0, (n - columns.count) / 2)
        let stride = max(n, columns.count)
        var on = Path()
        var off = Path()
        for i in 0..<n {
          let index = (i + offset + stride - gap) % stride
          let bits = index < columns.count ? columns[index] : 0
          for j in 0..<7 {
            let dot = CGRect(
              x: Double(i) * step, y: 4 + Double(j) * 3, width: step * 0.78, height: 2.25)
            if bits & (1 << j) != 0 { on.addEllipse(in: dot) } else { off.addEllipse(in: dot) }
          }
        }
        c.fill(off, with: .color(.orange.opacity(0.12)))
        c.fill(on, with: .color(Color(red: 1, green: 0.65, blue: 0.16)))
      }.frame(height: 28)
    }
  }
}
