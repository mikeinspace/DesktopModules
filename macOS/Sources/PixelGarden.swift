import SwiftUI

struct GardenProgress: Codable, Equatable {
  static let key = "PixelGarden.v1"
  static let seeds = [
    "Wildflower mix", "Sunflower", "Cosmos", "Aster", "Daisy", "Golden star", "Blue moon",
  ]
  static let decor = ["None", "Mushroom", "Lantern"]
  static let rewards = ["Sunflower", "Cosmos", "Golden star", "Aster", "Daisy", "Blue moon"]
  var started: Date?
  var lastWatered: Date?
  var growth = 0
  var harvests = 0
  var seed = 0
  var decoration = 0
  var reminders = true

  init() {}
  init(data: Data) {
    guard let value = try? JSONDecoder().decode(Self.self, from: data),
      (0...3).contains(value.growth), Self.seeds.indices.contains(value.seed),
      Self.decor.indices.contains(value.decoration), value.harvests >= 0
    else {
      self.init()
      return
    }
    self = value
  }
  var unlocked: [String] { [Self.seeds[0]] + Self.rewards.prefix(harvests) }
  func canWater(_ date: Date) -> Bool {
    guard growth < 3 else { return false }
    guard let lastWatered else { return true }
    return Calendar.current.startOfDay(for: date) > Calendar.current.startOfDay(for: lastWatered)
  }
  func day(_ date: Date) -> Int {
    let cal = Calendar.current
    return max(
      1,
      1
        + (cal.dateComponents(
          [.day], from: cal.startOfDay(for: started ?? date), to: cal.startOfDay(for: date)
        ).day ?? 0))
  }
  mutating func water(_ date: Date) {
    guard canWater(date) else { return }
    if started == nil { started = date }
    lastWatered = date
    growth += 1
  }
  mutating func harvest() {
    guard growth == 3 else { return }
    growth = 0
    harvests += 1
    if harvests <= Self.rewards.count {
      seed = Self.seeds.firstIndex(of: Self.rewards[harvests - 1]) ?? 0
    }
    if harvests <= 2 { decoration = harvests }
  }
  static func phase(_ date: Date) -> Int {
    switch Calendar.current.component(.hour, from: date) {
    case 6...8, 17...19: 0
    case 9...16: 1
    default: 2
    }
  }
  static func season(_ date: Date, southern: Bool) -> Int {
    (Calendar.current.component(.month, from: date) % 12 / 3 + (southern ? 2 : 0)) % 4
  }
  static func sky(_ date: Date) -> Color {
    CardArtwork.color([0xffb69e, 0x79cffa, 0x28275f][phase(date)])
  }
}

private struct GardenLandscape: View {
  let phase: Int
  let season: Int
  let code: Int
  let growth: Int
  let seed: Int
  let decoration: Int
  let tick: Int

  var body: some View {
    Canvas { ctx, size in
      let w = Int(size.width / 2)
      guard w >= 60 else { return }
      let wide = w >= 170
      let dark = phase == 2
      let rain = (51...67).contains(code) || (80...82).contains(code) || code >= 95
      let snow = (71...77).contains(code) || (85...86).contains(code)
      let winter = season == 0
      let autumn = season == 3
      let frost = winter || snow
      func box(_ x: Int, _ y: Int, _ a: Int, _ b: Int, _ color: Int) {
        ctx.fill(
          Path(CGRect(x: x * 2, y: y * 2 - 30, width: a * 2, height: b * 2)),
          with: .color(CardArtwork.color(UInt32(color))))
      }
      func sprite(_ x: Int, _ y: Int, _ rows: [String], _ palette: [Int]) {
        for (j, row) in rows.enumerated() {
          for (i, ch) in row.enumerated() {
            if let k = ch.wholeNumberValue { box(x + i, y + j, 1, 1, palette[k]) }
          }
        }
      }
      let skies = [
        [0xffb69e, 0xffc5a0, 0xffd5a1, 0xffe2ad, 0xffecbc],
        [0x79cffa, 0x8ad9fa, 0xa2e4ff, 0xbbebff, 0xe1f7fa],
        [0x28275f, 0x403881, 0x66559a, 0xa06ba4, 0xea8d9d],
      ][phase]
      for i in 0..<5 { box(0, [0, 17, 24, 30, 35][i], w, 18, skies[i]) }
      if dark {
        for i in 0..<(w / 6) {
          let x = (i * 39 + 3) % w
          let y = 15 + (i * i * 3 + 7 * i) % 19
          box(x, y, 1, 1, 0xffebac)
          if i % 6 == 1 {
            box(x - 1, y, 3, 1, 0xffefff)
            box(x, y - 1, 1, 3, 0xffefff)
          }
        }
      }
      let sx = w - 22
      let sy = phase == 0 ? 27 : 17
      let overcast = rain || snow || code == 3
      if !overcast && dark {
        sprite(
          sx, sy,
          [
            "...11....", "..11.....", ".111.....", "1111.....", "11111...1", "111111111",
            ".1111111.", "..11111..",
          ], [0, 0xffecab])
      } else if !overcast {
        let sun = phase == 0 ? 0xfff3be : 0xffdb58
        for i in 0..<11 {
          let dx = [3, 2, 1, 0, 0, 0, 0, 0, 1, 2, 3][i]
          box(sx + dx, sy + i, 11 - 2 * dx, 1, sun)
        }
        for dx in [-4, 13] {
          box(sx + dx, sy + 5, 2, 1, 0xfff9b8)
          box(sx + 5, sy + dx, 1, 2, 0xfff9b8)
        }
      }
      func cloud(_ x: Int, _ y: Int) {
        let a = [0xfff0cc, 0xfffdf0, 0xba8ec1][phase]
        let b = [0xffcdb1, 0xd8f2fd, 0x976ba8][phase]
        box(x, y + 5, 23, 1, b)
        box(x + 1, y + 3, 20, 2, a)
        box(x + 4, y + 2, 13, 2, a)
        box(x + 7, y, 7, 3, a)
        box(x + 18, y + 2, 2, 1, a)
      }
      let drift = (tick / 5) % (w + 24)
      for origin in stride(from: 7, to: w + 30, by: 52) {
        let x = (origin + drift + 24) % (w + 24) - 24
        cloud(x, origin % 2 == 1 && origin % 104 == 7 ? 19 : 26)
      }
      if rain || snow || code >= 2 {
        cloud(sx - 7, 18)
        cloud(w / 3, 22)
      }
      for i in 0..<w {
        let a = 36 + Int(3 * sin(Double(i) / 10) + 2 * sin(Double(i) / 5))
        box(i, a, 1, 19, [0xe89386, 0x72bccc, 0x675290][phase])
        let b = 41 + Int(2 * sin(Double(i) / 6))
        box(i, b, 1, 13, [0x938b62, 0x489a86, 0x383f74][phase])
      }
      if wide {
        let x = w * 3 / 5
        box(x, 28, 27, 19, 0xffcf8d)
        box(x + 23, 23, 4, 9, 0x7a4249)
        for i in 0..<13 { box(x + 11 - i, 18 + i, 5 + 2 * i, 2, i % 3 == 0 ? 0x9b3e4e : 0xd6594a) }
        if frost { box(x - 3, 30, 33, 2, 0xd3eef9) }
        box(x - 3, 31, 33, 2, 0x693d49)
        box(x + 3, 36, 7, 11, 0x603b48)
        box(x + 8, 41, 1, 1, 0xffd670)
        for i in [14, 19] {
          box(x + i, 35, 6, 8, 0x7c4653)
          box(x + i + 1, 36, 4, 6, 0xffed96)
        }
      }
      let wood = [0xce825d, 0xd59462, 0x8d5377][phase]
      let rail = [0xffd99b, 0xffefc1, 0xcb8da0][phase]
      for y in [41, 46] {
        box(0, y, w, 2, wood)
        box(0, y, w, 1, rail)
      }
      for x in stride(from: 4, to: w, by: 11) {
        box(x, 38, 4, 12, wood)
        box(x, 38, 3, 11, rail)
        box(x + 1, 37, 2, 1, rail)
      }
      let grass = [0x628548, 0x379755, 0x306068][phase]
      let leaf = [0xb9d960, 0x8ce257, 0x62c996][phase]
      if frost { box(0, 40, w, 1, 0xe6f1ff) }
      box(0, 48, w, 8, grass)
      for x in 0..<w {
        let y = 45 + (x * 7 + x * x) % 4
        box(x, y, 1, 4, grass)
        box(x, y, 1, 1, frost ? 0xe0f3ff : autumn ? 0xfbb542 : leaf)
        if x % 5 == 0 { box(x, 50 + (x % 3), 2, 1, leaf) }
      }
      if frost { box(0, 48, w, 3, dark ? 0x90a6cc : 0xc2e0ee) }
      box(0, 52, w, 5, 0x633e43)
      for x in stride(from: 0, to: w, by: 6) {
        box(x, 52, 5, 2, 0x91513e)
        box(x, 52, 4, 1, 0xbd7446)
        box(x + 3, 54, 2, 1, 0x41283b)
      }
      let flowers = [
        [0x8e4128, 0xffaf22, 0xffeb67, 0x683332], [0x9b3057, 0xfa537e, 0xffacc2, 0xffde66],
        [0x602f79, 0xaa6df9, 0xe8baff, 0xffee86], [0xaa6367, 0xfff6dc, 0xffffff, 0xffb324],
        [0xb16a19, 0xffd43b, 0xfff99b, 0xff802b], [0x244494, 0x3faffb, 0x9cfcff, 0xfaf0a2],
      ]
      let stem = dark ? 0x114552 : 0x185436
      func plant(_ x: Int, _ h: Int, _ n: Int) {
        let y = 50 - h
        box(x - 4, 50, 10, 2, 0x28463a)
        box(x, y, 2, h + 1, stem)
        box(x, y, 1, h, leaf)
        sprite(x - 5, 44, ["111...", "02111.", ".02211", "..0001"], [stem, grass, leaf])
        sprite(
          x + 1, 41 + max(0, 7 - h), ["...111", "..1220", ".1220.", "1000.."], [stem, grass, leaf])
        if h < 9 {
          sprite(
            x - 3, y - 2, ["11....11", "021..120", ".021120.", "..0110.."],
            [0x1d5135, 0x458837, 0xc9ed46])
          return
        }
        if growth == 1 || (growth == 2 && n % 3 == 1) {
          sprite(x - 2, y - 3, [".121.", "11111", "01110", ".000."], flowers[n])
        } else {
          sprite(
            x - 4, y - 6,
            [
              "...2222...", "..211110..", "2211111110", "2111333110", "2113333110", "0113333110",
              "0111333110", ".01111110.", "..011110..", "...0000...",
            ], flowers[n])
        }
      }
      let count = wide ? 11 : 5
      for i in 0..<count {
        let x = 13 + (w - 26) * i / (count - 1)
        let h = [
          [5, 7, 4, 8, 5], [10, 12, 14, 11, 12], [13, 16, 20, 11, 14], [18, 23, 14, 20, 17],
        ][growth][i % 5]
        plant(x, h, seed == 0 ? i % 4 : seed - 1)
      }
      if decoration == 1 {
        sprite(
          w - 12, 40, ["..111..", ".12111.", "1111121", "..333..", "..333.."],
          [0, 0xe54749, 0xffffff, 0xffdeaa])
      } else if decoration == 2 {
        sprite(
          4, 33,
          [
            "..11..", ".1111.", "111111", ".2332.", ".2332.", ".2222.", "..22..", "..22..",
            "..22..",
          ], [0, 0xad4a31, 0x633739, 0xffdf6b])
      }
      if rain || snow {
        for i in 0..<(w / 4) {
          let x = (i * 37 + tick / 2) % w
          let y = 15 + (i * i * 13 + i * 5 + tick * (snow ? 1 : 3)) % 35
          box(x, y, 1, snow ? 1 : 3, snow ? 0xffffff : 0xb4e9ff)
        }
      } else if dark {
        for x in stride(from: 6, to: w, by: 13) {
          let y = 28 + (x + tick / 4) % 12
          box(x - 1, y, 3, 1, 0xeeab55)
          box(x, y - 1, 1, 3, 0xffea78)
          box(x, y, 1, 1, 0xffffdf)
        }
      } else {
        let wing = tick % 4 < 2
        let butterfly =
          wing
          ? [".11...11.", "1111.1111", "022101220", ".0110110.", "...000..."]
          : ["..1...1..", "..11011..", "...101...", "...000..."]
        let bx = w / 2 - 17 + Int(sin(Double(tick) * 0.07) * 24)
        sprite(
          bx, 20 + Int(3 * cos(Double(tick) * 0.15)), butterfly, [0x4b304c, 0xf18a24, 0xffef91])
      }

      if autumn || winter {
        for n in 0..<(w / 17) {
          let x = (7 + 31 * n + tick / 2) % w
          let y = 16 + (n * 17 + tick / 2) % 34
          box(x, y, autumn ? 2 : 1, 1, autumn ? 0xe88127 : 0xffffff)
        }
      }

    }.clipped()
  }
}

struct PixelGardenCard: View {
  let now: Date
  let code: Int
  let southern: Bool
  let animate: Bool
  let interaction: (Bool) -> Void
  @AppStorage(GardenProgress.key) private var data = Data()
  @State private var collection = false
  @State private var reward = ""
  private var garden: GardenProgress { GardenProgress(data: data) }

  private func update(_ action: (inout GardenProgress) -> Void) {
    var next = garden
    action(&next)
    if let encoded = try? JSONEncoder().encode(next) { data = encoded }
  }

  var body: some View {
    let current = garden
    let ready = current.growth == 3
    let thirsty = current.canWater(now)
    VStack(spacing: 0) {
      Button {
        collection = true
      } label: {
        TimelineView(.animation(minimumInterval: 0.25, paused: !animate)) { timeline in
          GardenLandscape(
            phase: GardenProgress.phase(now),
            season: GardenProgress.season(now, southern: southern),
            code: code, growth: current.growth, seed: current.seed, decoration: current.decoration,
            tick: animate ? Int(timeline.date.timeIntervalSinceReferenceDate * 4) % 1_000_000 : 0)
        }
        .frame(height: 80).contentShape(Rectangle())
      }.help("Garden collection and care").accessibilityLabel("Garden collection and care")
      HStack(spacing: 3) {
        Button {
          collection = true
        } label: {
          Text("Day \(current.day(now))").font(
            .system(size: 11, weight: .bold, design: .monospaced)
          )
          .lineLimit(1).minimumScaleFactor(0.7)
        }.help("Seeds and decorations")
        Spacer(minLength: 1)
        HStack(spacing: 4) {
          ForEach(0..<3, id: \.self) { i in
            Image(systemName: "drop.fill").font(.system(size: 10))
              .foregroundStyle(CardArtwork.color(i < current.growth ? 0x69dcff : 0x706479))
          }
        }.accessibilityElement(children: .ignore).accessibilityLabel(
          "\(current.growth) of 3 watering days")
        Spacer(minLength: 1)
        Button {
          if ready {
            reward =
              current.harvests < GardenProgress.rewards.count
              ? "New seed • " + GardenProgress.rewards[current.harvests] : "Harvest complete"
            update { $0.harvest() }
            collection = true
          } else if thirsty {
            update { $0.water(now) }
          } else {
            collection = true
          }
        } label: {
          HStack(spacing: 3) {
            Image(systemName: ready ? "basket.fill" : thirsty ? "drop.fill" : "checkmark")
            Text(ready ? "Harvest" : thirsty ? "Water" : "Watered")
          }.font(.system(size: 11, weight: .bold, design: .rounded))
            .fixedSize().padding(.horizontal, 7).frame(height: 20)
            .foregroundStyle(CardArtwork.color(0x242437))
            .background(
              CardArtwork.color(ready ? 0xffce6a : thirsty ? 0x90e7fa : 0xaaf2b5), in: Capsule())
        }.help(
          ready
            ? "Harvest and plant a new bed"
            : thirsty ? "Water once today" : "Watered today • View collection")
      }.foregroundStyle(CardArtwork.color(0xffe6bb)).padding(.horizontal, 9).frame(height: 30)
        .background(CardArtwork.color(0x2c212c))
    }
    .buttonStyle(.plain)
    .popover(isPresented: $collection, arrowEdge: .bottom) { collectionView }
    .onChange(of: collection) {
      interaction(collection)
      if !collection { reward = "" }
    }
    .onDisappear { if collection { interaction(false) } }
  }

  private var collectionView: some View {
    let current = garden
    return VStack(alignment: .leading, spacing: 10) {
      Label(reward.isEmpty ? "Pixel Garden" : reward, systemImage: "leaf.fill")
        .font(.headline).foregroundStyle(.mint)
      Text("Water once a day. Harvest after three watering days. Missed days never cost progress.")
        .font(.callout).fixedSize(horizontal: false, vertical: true)
      Text("\(current.harvests) harvests  •  \(current.unlocked.count - 1) of 6 seeds")
        .foregroundStyle(.secondary).font(.caption)
      Picker(
        "Flowers",
        selection: Binding(get: { garden.seed }, set: { value in update { $0.seed = value } })
      ) {
        ForEach(GardenProgress.seeds.indices, id: \.self) { index in
          let name = GardenProgress.seeds[index]
          Text(name).tag(index).disabled(!current.unlocked.contains(name))
        }
      }
      Picker(
        "Decoration",
        selection: Binding(
          get: { garden.decoration }, set: { value in update { $0.decoration = value } })
      ) {
        ForEach(GardenProgress.decor.indices, id: \.self) { index in
          Text(GardenProgress.decor[index]).tag(index).disabled(index > current.harvests)
        }
      }
      if current.harvests < GardenProgress.rewards.count {
        Text("Next harvest • " + GardenProgress.rewards[current.harvests])
          .font(.caption).foregroundStyle(.secondary)
      }
      Toggle(
        "Show sprout when water is due",
        isOn: Binding(get: { garden.reminders }, set: { value in update { $0.reminders = value } })
      )
      .toggleStyle(.checkbox)
    }.padding(14).frame(width: 265).preferredColorScheme(.dark)
  }
}
