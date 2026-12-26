import AVFoundation
import SwiftUI

/// Short plucked and bell notes for the small games, made on the Mac.
@MainActor
enum GameSound {
    enum Voice: Hashable { case pluck, bell }

    struct Tune: Hashable {
        let notes: [Double]
        var voice = Voice.pluck
        var gap = 0.13
        var length = 0.4
    }

    typealias Player = @MainActor (Tune) -> Void
    static let preference = "GameSounds"
    private nonisolated static let rate = 22_050.0
    private static var players: [Tune: AVAudioPlayer] = [:]

    static func play(_ tune: Tune) {
        guard UserDefaults.standard.object(forKey: preference) as? Bool ?? true else { return }
        if players[tune] == nil { players[tune] = try? AVAudioPlayer(data: wave(samples(tune))) }
        guard let player = players[tune] else { return }
        player.currentTime = 0
        player.play()
    }

    nonisolated static func samples(_ tune: Tune) -> [Int16] {
        let total = Double(max(0, tune.notes.count - 1)) * tune.gap + tune.length
        var mix = [Double](repeating: 0, count: Int(total * rate))
        for (index, note) in tune.notes.enumerated() {
            let start = Int(Double(index) * tune.gap * rate)
            for frame in 0..<Int(tune.length * rate) where start + frame < mix.count {
                let time = Double(frame) / rate
                let turn = 2 * Double.pi * note * time
                let fade = min(1, time * 200) * exp(-time * 5 / tune.length) * min(1, (tune.length - time) * 60)
                let tone: Double = switch tune.voice {
                case .pluck: sin(turn) + sin(turn * 3) / 9 + sin(turn * 5) / 25
                case .bell: sin(turn) + 0.3 * sin(turn * 2.76) * exp(-time * 9)
                }
                mix[start + frame] += tone * fade * 0.12
            }
        }
        return mix.map { Int16(max(-1, min(1, $0)) * 32_767) }
    }

    nonisolated static func wave(_ samples: [Int16]) -> Data {
        var data = Data()
        func add<Value: FixedWidthInteger>(_ value: Value) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        data.append(contentsOf: "RIFF".utf8)
        add(bytes + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1))
        add(UInt32(rate)); add(UInt32(rate) * 2)
        add(UInt16(2)); add(UInt16(16))
        data.append(contentsOf: "data".utf8)
        add(bytes)
        samples.forEach { add($0) }
        return data
    }
}

/// Turns the sounds of every small game on or off.
struct GameSoundButton: View {
    @AppStorage(GameSound.preference) private var on = true

    var body: some View {
        Button { on.toggle() } label: {
            Image(systemName: on ? "speaker.wave.2.fill" : "speaker.slash.fill").font(.system(size: 8, weight: .semibold))
                .frame(width: 15, height: 13).contentShape(Rectangle())
        }
        .buttonStyle(.card).help(on ? "Turn game sounds off" : "Turn game sounds on")
        .accessibilityLabel("Game sounds").accessibilityValue(on ? "On" : "Off")
    }
}

extension Path {
    /// Reads the drawing commands M, L, H, V, C, Q, T and Z, in either case, for the cards' fixed artwork.
    init(drawing: String) {
        self.init()
        var numbers: [CGFloat] = []
        var command: Character = "M"
        var digits = ""
        var at = CGPoint.zero
        var start = CGPoint.zero
        var control = CGPoint.zero

        func finishNumber() {
            if let value = Double(digits) { numbers.append(CGFloat(value)) }
            digits = ""
        }

        func run() {
            let relative = command.isLowercase
            func point(_ index: Int) -> CGPoint {
                relative ? CGPoint(x: at.x + numbers[index], y: at.y + numbers[index + 1])
                    : CGPoint(x: numbers[index], y: numbers[index + 1])
            }
            let kind = command.uppercased()
            if kind == "Z" {
                closeSubpath()
                at = start
                control = at
                return
            }
            let size = kind == "C" ? 6 : kind == "Q" ? 4 : kind == "H" || kind == "V" ? 1 : 2
            var first = true
            while numbers.count >= size {
                switch kind {
                case "M" where first:
                    at = point(0)
                    start = at
                    move(to: at)
                    control = at
                case "H":
                    at.x = relative ? at.x + numbers[0] : numbers[0]
                    addLine(to: at)
                    control = at
                case "V":
                    at.y = relative ? at.y + numbers[0] : numbers[0]
                    addLine(to: at)
                    control = at
                case "C":
                    let first = point(0), second = point(2)
                    at = point(4)
                    control = at
                    addCurve(to: at, control1: first, control2: second)
                case "Q":
                    let bend = point(0)
                    at = point(2)
                    control = bend
                    addQuadCurve(to: at, control: bend)
                case "T":
                    let bend = CGPoint(x: 2 * at.x - control.x, y: 2 * at.y - control.y)
                    at = point(0)
                    control = bend
                    addQuadCurve(to: at, control: bend)
                default:
                    at = point(0)
                    addLine(to: at)
                    control = at
                }
                numbers.removeFirst(size)
                first = false
            }
        }

        var waiting = false
        for character in drawing {
            if character.isLetter {
                finishNumber()
                if waiting { run() }
                numbers = []
                command = character
                waiting = true
            } else if character == "-" {
                finishNumber()
                digits = "-"
            } else if character == "." && digits.contains(".") {
                finishNumber()
                digits = "."
            } else if character.isNumber || character == "." {
                digits.append(character)
            } else {
                finishNumber()
            }
        }
        finishNumber()
        if waiting { run() }
    }
}
