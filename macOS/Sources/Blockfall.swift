import SwiftUI

// Each ten-cell stretch of a row clears independently. Joining strips earns a bonus.
struct BlockBoard {
  static let height = 14
  static let strip = 10
  struct Cell: Hashable {
    let x: Int
    let y: Int
  }

  enum Piece: Int, CaseIterable {
    case arch, step, hook, cross, bend, seat, beam
    var shape: [Cell] {
      let lines: [String]
      switch self {
      case .arch: lines = ["***", "*.*"]
      case .step: lines = ["**.", "***"]
      case .hook: lines = ["*...", "****"]
      case .cross: lines = [".*.", "***", ".*."]
      case .bend: lines = ["*..", "*..", "***"]
      case .seat: lines = ["**.", ".**", "..*"]
      case .beam: lines = ["*****"]
      }
      return lines.enumerated().flatMap { y, row in
        row.enumerated().compactMap { x, symbol in symbol == "*" ? Cell(x: x, y: y) : nil }
      }
    }
    var tint: Color {
      CardArtwork.color(
        [0x64dcd9, 0xffae55, 0xff637b, 0x9b85ff, 0x76d685, 0x59a5fc, 0xfdd65b][rawValue])
    }
  }

  let columns: Int
  var tiles: [Piece?]
  private(set) var piece: Piece = .arch
  private(set) var next: Piece = .step
  private var deck: [Piece] = []
  private(set) var shape = Piece.arch.shape
  private(set) var x: Int
  private(set) var y = 0
  private(set) var score = 0
  private(set) var lines = 0
  private(set) var over = false
  var level: Int { 1 + lines / 5 }
  var delay: Int { max(160, 710 - (level - 1) * 45) }

  init(wide: Bool = false) {
    columns = wide ? 30 : 20
    tiles = Array(repeating: nil, count: columns * Self.height)
    x = (columns - 3) / 2
    deck = Piece.allCases.filter { $0 != piece && $0 != next }.shuffled()
  }

  func fits(_ cells: [Cell], _ left: Int, _ top: Int) -> Bool {
    cells.allSatisfy {
      let i = $0.x + left
      let j = $0.y + top
      return i >= 0 && i < columns && j >= 0 && j < Self.height && tiles[j * columns + i] == nil
    }
  }
  var landing: Int {
    var result = y
    while fits(shape, x, result + 1) { result += 1 }
    return result
  }
  mutating func shift(_ direction: Int) {
    if !over && fits(shape, x + direction, y) { x += direction }
  }
  mutating func aim(at column: Int) {
    let destination = column - (shape.map(\.x).max() ?? 0) / 2
    while x != destination {
      let previous = x
      shift(destination > x ? 1 : -1)
      if x == previous { break }
    }
  }
  mutating func rotate() {
    guard !over else { return }
    let bottom = shape.map(\.y).max() ?? 0
    let turned = shape.map { Cell(x: bottom - $0.y, y: $0.x) }
    // Only slide to compensate for the right wall, never to skip occupied tiles.
    let width = (turned.map(\.x).max() ?? 0) + 1
    let left = min(x, columns - width)
    guard fits(turned, left, y) else { return }
    shape = turned
    x = left
  }

  mutating func advance(drop: Bool = false) {
    guard !over else { return }
    if drop {
      let target = landing
      score += target - y
      y = target
    } else if fits(shape, x, y + 1) {
      y += 1
      return
    }
    for cell in shape { tiles[(y + cell.y) * columns + x + cell.x] = piece }
    score += 5
    clearStrips()
    piece = next
    if deck.isEmpty { deck = Piece.allCases.shuffled() }
    next = deck.removeLast()
    shape = piece.shape
    x = (columns - (shape.map(\.x).max() ?? 0) - 1) / 2
    y = 0
    over = !fits(shape, x, y)
  }

  mutating func clearStrips() {
    var cleared = 0
    for start in stride(from: 0, to: columns, by: Self.strip) {
      var target = Self.height - 1
      for row in (0..<Self.height).reversed() {
        let first = row * columns + start
        if tiles[first..<(first + Self.strip)].allSatisfy({ $0 != nil }) {
          cleared += 1
          continue
        }
        if target != row {
          for i in 0..<Self.strip { tiles[target * columns + start + i] = tiles[first + i] }
        }
        target -= 1
      }
      while target >= 0 {
        for i in 0..<Self.strip { tiles[target * columns + start + i] = nil }
        target -= 1
      }
    }
    score += cleared * cleared * 100 * level
    lines += cleared
  }
}

@MainActor final class BlockSession: ObservableObject {
  enum Action { case left, right, turn, lower, drop }
  @Published private(set) var board = BlockBoard()
  @Published private(set) var running = false
  @Published private(set) var started = false
  @Published private(set) var best: Int
  private let defaults: UserDefaults
  private let key = "BlockfallBest"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    best = defaults.integer(forKey: key)
  }
  func play(wide: Bool) {
    if !started || board.over { board = BlockBoard(wide: wide) }
    best = max(best, defaults.integer(forKey: key))
    started = true
    running = true
  }
  func pause() { if running { running = false } }
  func aim(_ column: Int) {
    if running { board.aim(at: column) }
  }
  func act(_ action: Action) {
    guard running else { return }
    switch action {
    case .left: board.shift(-1)
    case .right: board.shift(1)
    case .turn: board.rotate()
    case .lower: board.advance()
    case .drop: board.advance(drop: true)
    }
    if board.score > best {
      // The Island and each desktop module play separate rounds with one saved best.
      best = max(board.score, defaults.integer(forKey: key))
      defaults.set(best, forKey: key)
    }
    if board.over { pause() }
  }
  func handle(_ key: UInt16, repeating: Bool) -> Bool {
    guard running else { return false }
    switch key {
    case 123: act(.left)
    case 124: act(.right)
    case 126: if !repeating { act(.turn) }
    case 125: act(.lower)
    case 49: if !repeating { act(.drop) }
    case 35: pause()
    default: return false
    }
    return true
  }
}

struct BlockfallCard: View {
  @ObservedObject var session: BlockSession
  let wide: Bool
  let keepOpen: () -> Void
  @Environment(\.cardExtraHeight) private var extra
  private let mint = CardArtwork.color(0x87f5ed)
  private var board: BlockBoard { session.board }

  var body: some View {
    HStack(spacing: 7) {
      if wide {
        VStack(alignment: .leading, spacing: 5) {
          metric("SCORE", board.score)
          metric("LINES", board.lines)
          metric("LEVEL", board.level)
        }.frame(width: 54)
      }
      VStack(spacing: 3) {
        playfield
        if !wide { controls }
      }
      VStack(alignment: .leading, spacing: 3) {
        if wide {
          metric("BEST", session.best)
        } else {
          metric("SCORE", board.score)
          metric("LINES", board.lines)
        }
        HStack(spacing: 4) {
          Text("NEXT").font(.system(size: 11, weight: .bold, design: .monospaced)).quietText()
          Canvas { context, size in
            for cell in board.next.shape {
              let rect = CGRect(x: cell.x * 4, y: cell.y * 4, width: 3, height: 3)
              context.fill(Path(rect), with: .color(board.next.tint))
            }
          }.frame(width: 20, height: 12)
        }
        if wide { controls }
        // Keeps Play level with the arrows on a taller card.
        if extra > 0 { Spacer(minLength: 0) }
        Button(action: toggle) {
          HStack(spacing: 3) {
            Image(systemName: session.running ? "pause.fill" : "play.fill").font(.system(size: 9))
            Text(session.running ? "Pause" : board.over ? "Retry" : "Play").font(
              .system(size: 11, weight: .bold))
          }.frame(maxWidth: .infinity, minHeight: 20).foregroundStyle(CardArtwork.color(0x14182f))
            .background(mint, in: RoundedRectangle(cornerRadius: 6))
        }.help("Play or pause • P pauses")
      }.frame(width: wide ? 100 : 58)
    }
    .padding(.horizontal, 9).padding(.bottom, 8)
    .buttonStyle(.card)
    .onDisappear { session.pause() }
    .task(id: session.running) {
      while session.running && !Task.isCancelled {
        do { try await Task.sleep(for: .milliseconds(board.delay)) } catch { return }
        if !Task.isCancelled { session.act(.lower) }
      }
    }
  }

  private func toggle() {
    if session.running {
      session.pause()
    } else {
      keepOpen()
      session.play(wide: wide)
    }
  }
  private func metric(_ name: String, _ value: Int) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(name).font(.system(size: 11, weight: .bold, design: .monospaced)).quietText()
      Text(value.formatted()).font(.system(size: 13, weight: .bold, design: .rounded))
        .lineLimit(1).minimumScaleFactor(0.65).monospacedDigit()
    }
  }
  private var controls: some View {
    HStack(spacing: 2) {
      control("arrow.left", "Left", .left)
      control("arrow.clockwise", "Rotate • Up arrow", .turn)
      control("arrow.right", "Right", .right)
      control("arrow.down.to.line", "Drop • Space", .drop)
    }.disabled(!session.running)
  }
  private func control(_ icon: String, _ title: String, _ action: BlockSession.Action) -> some View
  {
    Button {
      session.act(action)
    } label: {
      Image(systemName: icon).font(.system(size: 11, weight: .bold))
        .foregroundStyle(mint).frame(maxWidth: .infinity, minHeight: 21, maxHeight: 21)
        .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 5))
    }.help(title).accessibilityLabel(title)
  }

  private var playfield: some View {
    let game = board
    return GeometryReader { proxy in
      ZStack {
        Canvas { context, size in
          let w = size.width / CGFloat(game.columns)
          let h = size.height / CGFloat(BlockBoard.height)
          func tile(_ x: Int, _ y: Int, _ piece: BlockBoard.Piece, ghost: Bool = false) {
            let rect = CGRect(x: CGFloat(x) * w, y: CGFloat(y) * h, width: w, height: h).insetBy(
              dx: 0.5, dy: 0.5)
            let shape = Path(roundedRect: rect, cornerRadius: 1)
            if ghost {
              context.stroke(shape, with: .color(piece.tint.opacity(0.62)), lineWidth: 0.8)
            } else {
              context.fill(shape, with: .color(piece.tint))
              context.fill(
                Path(
                  CGRect(x: rect.minX + 0.5, y: rect.minY + 0.4, width: rect.width - 1, height: 0.8)
                ), with: .color(.white.opacity(0.4)))
            }
          }
          for i in game.tiles.indices {
            let x = i % game.columns
            let y = i / game.columns
            if let piece = game.tiles[i] {
              tile(x, y, piece)
            } else {
              let dot = CGRect(
                x: (CGFloat(x) + 0.5) * w, y: (CGFloat(y) + 0.5) * h, width: 1, height: 1)
              context.fill(Path(dot), with: .color(.white.opacity(0.13)))
            }
          }
          for column in stride(from: BlockBoard.strip, to: game.columns, by: BlockBoard.strip) {
            context.fill(
              Path(CGRect(x: CGFloat(column) * w - 0.5, y: 0, width: 1, height: size.height)),
              with: .color(.white.opacity(0.35)))
          }
          if !game.over {
            let landing = game.landing
            for cell in game.shape {
              tile(game.x + cell.x, landing + cell.y, game.piece, ghost: true)
              tile(game.x + cell.x, game.y + cell.y, game.piece)
            }
          }
        }
        if !session.running {
          VStack(spacing: 2) {
            Text(game.over ? "Game over" : session.started ? "Paused" : "Fill a strip of 10")
              .foregroundStyle(mint).fontWeight(.bold)
            Text("Best " + session.best.formatted()).font(.system(size: 11))
          }.font(.system(size: 11, design: .rounded)).padding(5)
            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 6))
        }
      }
      .background(CardArtwork.color(0x080e20))
      .clipShape(RoundedRectangle(cornerRadius: 5))
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0).onChanged { event in
          guard session.running else { return }
          let fraction = min(1, max(0, event.location.x / max(1, proxy.size.width)))
          session.aim(Int(fraction * CGFloat(game.columns)))
        }
      )
      .help(
        "Clear a 10-cell strip between dividers. Drag to aim. Arrows move and rotate, Space drops, P pauses."
      )
      .accessibilityLabel("Blockfall board, \(game.lines) strips cleared")
    }
  }
}
