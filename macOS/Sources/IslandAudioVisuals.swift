import Accelerate
import SwiftUI

// Owned by LiveMeter's serial audio queue. Reuse FFT setup between callbacks.
final class AudioAnalyzer {
  private static let power: vDSP_Length = 10
  private let setup = vDSP_create_fftsetup(power, FFTRadix(kFFTRadix2))
  private let count = 1 << Int(power)
  deinit { if let setup { vDSP_destroy_fftsetup(setup) } }

  func bands(_ samples: [Float], rate: Double) -> [Double] {
    guard let setup, rate > 0, samples.count > 1 else { return [] }
    var real = [Float](repeating: 0, count: count / 2)
    var imaginary = real
    let n = min(count, samples.count)
    for j in 0..<n {
      let v = samples[j] * Float(0.5 - 0.5 * cos(2 * Double.pi * Double(j) / Double(n)))
      if j % 2 == 0 { real[j / 2] = v } else { imaginary[j / 2] = v }
    }
    real.withUnsafeMutableBufferPointer { r in
      imaginary.withUnsafeMutableBufferPointer { i in
        var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
        vDSP_fft_zrip(setup, &split, 1, Self.power, FFTDirection(FFT_FORWARD))
      }
    }
    var result = Array(repeating: 0.0, count: 24)
    for k in 1..<count / 2 {
      let hz = Double(k) * rate / Double(count)
      guard hz <= 18000 else { break }
      let band = min(23, Int(log1p(hz / 180) / log1p(100.0) * 24))
      let amplitude = Double(hypot(real[k], imaginary[k])) * 2 / Double(n)
      result[band] = max(result[band], min(1, 1 + log10(max(0.0001, amplitude)) / 3))
    }
    return result
  }

  static func trace(_ samples: [Float]) -> [Double] {
    guard samples.count >= 2 else { return [] }
    let peak = max(0.12, samples.map { abs($0) }.max() ?? 0)
    let start = (1..<(samples.count / 2 + 1)).first { samples[$0 - 1] <= 0 && samples[$0] > 0 } ?? 0
    let length = min(samples.count - start, 384)
    return (0..<96).map { Double(samples[start + $0 * length / 96] / peak) }
  }
}

struct SoundStrip: View {
  let style: IslandRestStyle
  let sample: Bool
  let playing: Bool
  var atRest = false
  // Only the spectrum and scope need a fixed width. The fallback bars size like Music.
  var stripWidth: CGFloat? = nil
  @ObservedObject private var meter = LiveMeter.shared
  @Environment(\.accessibilityReduceMotion) private var reduced
  @AppStorage("IslandMotion") private var motion = true
  var body: some View {
    if !sample && meter.needsAccess {
      if atRest {
        Image(systemName: "lock.fill").foregroundStyle(.secondary)
          .frame(maxWidth: .infinity)
          .help("Enable recording access in Island settings for live audio.")
      } else {
        IslandWaveform(playing: playing)
          .fixedSize(horizontal: true, vertical: false)
          .accessibilityElement().accessibilityLabel("Playback animation, live audio unavailable")
      }
    } else {
      strip.frame(width: stripWidth)
    }
  }

  private var strip: some View {
    let enabled = playing && motion && !reduced
    return TimelineView(.animation(minimumInterval: 1 / 15, paused: !sample || !enabled)) { frame in
      let t = enabled ? frame.date.timeIntervalSinceReferenceDate : 0
      Canvas { c, s in
        if style == .scope {
          var grid = Path()
          for i in 0...8 {
            let x = Double(i) * s.width / 8
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: s.height))
          }
          for i in 0...4 {
            let y = Double(i) * s.height / 4
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: s.width, y: y))
          }
          c.stroke(grid, with: .color(.mint.opacity(0.26)), lineWidth: 0.55)
          var wave = Path()
          let trace = meter.trace
          for i in 0..<96 {
            let x = Double(i) / 95
            var v = enabled && trace.indices.contains(i) ? trace[i] : 0
            if sample { v = 0.62 * sin(17 * x - 4 * t) + 0.18 * sin(52 * x + 3 * t) }
            let point = CGPoint(x: x * s.width, y: (0.5 - 0.44 * v) * s.height)
            if i == 0 { wave.move(to: point) } else { wave.addLine(to: point) }
          }
          c.stroke(wave, with: .color(.green.opacity(0.2)), lineWidth: 3)
          c.stroke(wave, with: .color(.mint), lineWidth: 1.2)
        } else {
          let w = s.width / 24
          let bands = meter.bands
          for j in 0..<24 {
            let step = Double(j)
            var v = enabled && bands.indices.contains(j) ? bands[j] : 0
            if sample { v = abs(0.53 * sin(3 * t + step * 0.4) + 0.37 * cos(6 * t - step * 0.8)) }
            let h = 2 + (s.height - 5) * v
            let color = Color(hue: 0.46 + step * 0.019, saturation: 0.69, brightness: 1)
            let rect = CGRect(x: w * step, y: s.height - h, width: max(1, w * 0.7), height: h)
            c.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color))
            if h > 5 {
              c.fill(
                Path(CGRect(x: w * step, y: rect.minY - 2, width: w * 0.7, height: 1)),
                with: .color(color))
            }
          }
        }
      }
    }
  }
}
