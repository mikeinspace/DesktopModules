import AppKit
import CoreImage
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

/// The picker's categories, pictures and ready-made sets, and where new card modules go.
@MainActor
private func testCardPicker() {
    let grouped: [ModuleCard] = CardCategory.allCases.flatMap(\.cards)
    precondition(grouped.count == Set(grouped).count && Set(grouped) == Set(ModuleCard.available), "Every available card needs one category")
    for card in ModuleCard.available { precondition(card.picture != nil, "\(card.rawValue) has no picture for the card picker") }
    precondition(CardCategory.calm.cards(matching: " MOON ") == [.moonDial] && CardCategory.mac.cards(matching: "moon").isEmpty)
    precondition(CardCategory.music.cards(matching: "  ") == CardCategory.music.cards)
    precondition(Set(CardSet.all.map(\.name)).count == CardSet.all.count)

        precondition(ModulePlacement.size(cards: 0) == CGSize(width: 244, height: 210) && ModulePlacement.size(cards: 1).width == 244)
    precondition(ModulePlacement.size(cards: 2) == FirstRunChoice.cardsSize && ModulePlacement.size(cards: 4) == CGSize(width: 495, height: 366))
    precondition(ModulePlacement.size(cards: 5) == CGSize(width: 729, height: 366) && ModulePlacement.size(cards: 30) == ModulePlacement.size(cards: 9))
    // Up to nine cards show in two or three columns without scrolling, with or without a scroll bar and with larger text.
    for scale: CGFloat in [1, 1.15] {
        for count in 2...9 {
            let size = ModulePlacement.size(cards: count, scale: scale)
            for bar: CGFloat in [0, 17] {
                let room = CGSize(width: size.width - 20 - bar, height: size.height - 66)
                let fit = CardFit.grid(count, in: room, inset: ModuleCardsView.listInset, usual: scale)
                precondition(fit.columns == (count > 4 ? 3 : 2) && fit.scale >= scale - 0.001, "\(count) cards don't fit a new module")
                precondition(CGFloat((count + fit.columns - 1) / fit.columns) * (CardFit.card.height * fit.scale + CardFit.spacing) <= room.height + 1)
            }
        }
    }

    let mine = DesktopModule(name: "Mine", frame: CGRect(x: 30, y: 500, width: 400, height: 300), color: 0)
    for set in CardSet.all {
        for tab in set.tabs { precondition(!tab.cards.isEmpty && tab.cards.count == Set(tab.cards).count && tab.cards.allSatisfy(ModuleCard.available.contains)) }
        let frame = CGRect(origin: CGPoint(x: 600, y: 100), size: set.size())
        let made = set.modules(in: frame, color: 2, locked: true)
        precondition(made.map(\.name) == set.tabs.map(\.name) && made.map { $0.cardSidebar?.cards ?? [] } == set.tabs.map(\.cards))
        precondition(made.allSatisfy { $0.isCardOnly && $0.positionLocked == true && $0.frame == frame })
        precondition(set.tabs.count == 1 ? made[0].stack == nil : made.map { $0.stack?.selected } == [true] + made.dropFirst().map { _ in false })
        if let stack = made[0].stack {
            precondition(stack.locked && stack.frame.height == frame.height + ModuleStacks.tabHeight && stack.frame.origin == frame.origin)
            precondition(made.allSatisfy { $0.stack?.id == stack.id })
        }
        var layout = [mine] + made
        ModuleStacks.normalize(&layout)
        precondition(layout.count == made.count + 1 && layout[0].id == mine.id && layout[0].frame == mine.frame && layout[0].stack == nil)
    }

    let display = CGRect(x: 0, y: 0, width: 1440, height: 860), second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    let size = CGSize(width: 476, height: 366)
    func place(_ size: CGSize, _ displays: [CGRect], _ taken: [CGRect]) -> CGRect? { ModulePlacement.frame(for: size, in: displays, avoiding: taken) }
    precondition(place(size, [display], []) == CGRect(x: 30, y: 464, width: 476, height: 366))
    precondition(place(size, [], []) == nil)
    // Beside what is already there, then below it.
    let left = CGRect(x: 30, y: 464, width: 476, height: 366)
    precondition(place(size, [display], [left]) == CGRect(x: 522, y: 464, width: 476, height: 366))
    let row = CGRect(x: 0, y: 464, width: 1440, height: 396)
    precondition(place(size, [display], [row]) == CGRect(x: 30, y: 82, width: 476, height: 366))
    // The other display once the first is full, and the least covered place once both are.
    precondition(place(size, [display, second], [display]) == CGRect(x: 1470, y: 684, width: 476, height: 366))
    let covered = place(size, [display, second], [display.insetBy(dx: 0, dy: 100), second])
    precondition(covered.map { display.contains($0) } == true)
    // A module larger than the display shrinks to fit it.
    precondition(place(CGSize(width: 5000, height: 5000), [display], []) == display.insetBy(dx: 30, dy: 30))
    // Random desktops: a free place never touches a module, and one is found whenever a search point by point finds one.
    var random = SystemRandomNumberGenerator()
    for _ in 0..<40 {
        let taken: [CGRect] = (0..<Int.random(in: 1...9, using: &random)).map { _ in
            CGRect(x: CGFloat(Int.random(in: 0...1200, using: &random)), y: CGFloat(Int.random(in: 0...700, using: &random)),
                   width: CGFloat(Int.random(in: 220...500, using: &random)), height: CGFloat(Int.random(in: 160...400, using: &random)))
        }
        func isFree(_ frame: CGRect) -> Bool { !taken.contains { $0.insetBy(dx: 1 - ModulePlacement.gap, dy: 1 - ModulePlacement.gap).intersects(frame) } }
        guard let found = place(size, [display], taken) else { preconditionFailure("No place for a new module") }
        precondition(display.insetBy(dx: 30, dy: 30).contains(found))
        guard !isFree(found) else { continue }
        for x in stride(from: CGFloat(30), through: 934, by: 8) {
            for y in stride(from: CGFloat(30), through: 464, by: 8) {
                precondition(!isFree(CGRect(x: x, y: y, width: size.width, height: size.height)), "Missed a free place at \(x), \(y)")
            }
        }
    }
}

@MainActor
func runSelfTest() throws {
    let fixture = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: fixture) }
    let folder = fixture.appendingPathComponent("Work", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent("Notes.txt")
    try Data("Desktop Modules".utf8).write(to: file)
    let captureTime = Date(timeIntervalSince1970: 1_800_000_000)
    let firstSelfie = try IslandSelfieFile.save(Data([1]), in: fixture, at: captureTime)
    let secondSelfie = try IslandSelfieFile.save(Data([2]), in: fixture, at: captureTime)
    precondition(firstSelfie.lastPathComponent.range(of: #"^selfie-\d{4}(-\d{2}){5}\.jpg$"#,
                                                     options: .regularExpression) != nil)
    precondition(secondSelfie.lastPathComponent == firstSelfie.deletingPathExtension().lastPathComponent + "-2.jpg")
    precondition(try! Data(contentsOf: firstSelfie) == Data([1]) && Data(contentsOf: secondSelfie) == Data([2]))
    let updateFixture = Data("""
    [{"tag_name":"preview-0.20.32-win-0.12.0","draft":true,"prerelease":true,"assets":[{"name":"Desktop-Modules-macOS.dmg","state":"uploaded","size":100}]},
     {"tag_name":"preview-0.20.31-win-0.12.0","draft":false,"prerelease":true,"assets":[{"name":"Desktop-Modules-macOS.dmg","state":"uploaded","size":100}]},
     {"tag_name":"preview-0.21.0-win-0.12.0","draft":false,"prerelease":true,"assets":[]},
     {"tag_name":"preview-0.20.30-win-0.12.0","draft":false,"prerelease":true,"assets":[{"name":"Desktop-Modules-macOS.dmg","state":"uploaded","size":100}]}]
    """.utf8)
    let foundUpdate = try PreviewUpdate.newest(in: updateFixture, installed: PreviewVersion("0.20.30")!)
    precondition(foundUpdate?.version.description == "0.20.31")
    precondition(foundUpdate?.page.absoluteString == "https://github.com/mikeinspace/DesktopModules/releases/tag/preview-0.20.31-win-0.12.0")
    precondition(try! PreviewUpdate.newest(in: updateFixture, installed: PreviewVersion("0.20.31")!) == nil)
    let checked = Date(timeIntervalSince1970: 1_000_000)
    precondition(PreviewUpdateChecker.isDue(nil, now: checked) && PreviewUpdateChecker.isDue(checked, now: checked + 86400))
    precondition(!PreviewUpdateChecker.isDue(checked, now: checked + 86399) && PreviewUpdateChecker.isDue(checked + 9_000_000, now: checked))
    precondition(PreviewVersion("0.01.0") == nil && PreviewVersion("0.9.99")! < PreviewVersion("0.10.0")!)
    checkReadabilityRules()
    testIslandVisualizations()
    try testStudioFeatures(in:folder,file:file)
    try testBackupSettings(in: fixture)
    try testRecentlyRemoved(in: fixture)
    let storage = ModuleStorage(file: fixture.appendingPathComponent("config/layout.json"))
    precondition(try! storage.load() == nil)
    try testFirstRun(folder: folder, storage: ModuleStorage(file: fixture.appendingPathComponent("first/layout.json")))

    let frame = CGRect(x: 100, y: 200, width: 300, height: 250)
    var module = DesktopModule(name: "Notes", frame: frame, color: 0)
    module.add([folder, file, file, URL(string: "https://example.com")!])
    precondition(module.files.count == 2)
    try storage.save([module])

    try storage.checkpoint()
    let recovery = try FileManager.default.contentsOfDirectory(at:storage.recoveryDirectory,includingPropertiesForKeys:nil)
    precondition(recovery.count == 1)
    let previous = try JSONDecoder().decode(LayoutBackup.self,from:Data(contentsOf:recovery[0]))
    precondition(try! previous.restored().first?.id == module.id)
    precondition(PanelAlignment.nearest([11,110],to:[4,112])?.delta == 2)
    precondition(PanelAlignment.nearest([100],to:[108]) == nil)
    precondition(MarkdownSync.decide(base:"a",local:"a",disk:"b") == .read)
    precondition(MarkdownSync.decide(base:"a",local:"b",disk:"a") == .write)
    precondition(MarkdownSync.decide(base:"a",local:"b",disk:"c") == .conflict)
    let movedTask = ScratchpadNote.movingCompletedLine(NSAttributedString(string:"☐ One\n☐ Two"),at:0,attributes:[:])
    precondition(movedTask.string == "☐ Two\n☑ One")
    var draft = ScratchpadNote()
    draft.text = "# Launch\n**Review**"
    precondition(draft.markdownPreview().string == "Launch\nReview\n")
    let sampleImage = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:2,pixelsHigh:2,bitsPerSample:8,samplesPerPixel:4,
        hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let imageData = sampleImage.representation(using:.png,properties:[:])!
    let imageNote = ScratchpadNote(NSAttributedString(attachment:ScratchpadNote.attachment(imageData)!))
    let decodedImage = try JSONDecoder().decode(ScratchpadNote.self,from:JSONEncoder().encode(imageNote))
    precondition(decodedImage.images?.first?.png == imageData)
    precondition(decodedImage.attributedText(using:[:]).attribute(.attachment,at:0,effectiveRange:nil) != nil)
    var notes = ModuleScratchpad()
    notes.otherNotes = [draft]
    let readNotes = try JSONDecoder().decode(ModuleScratchpad.self,from:JSONEncoder().encode(notes))
    precondition(readNotes.otherNotes?.first?.text == draft.text)
    let restored = try storage.load()!
    precondition(restored.count == 1)
    precondition(restored[0].id == module.id)
    precondition(restored[0].linkedFolder == nil)
    precondition(restored[0].background == nil)
    precondition(restored[0].iconSize == .standard)
    precondition(restored[0].scratchpad == nil)
    precondition(restored[0].name == "Notes" && restored[0].frame == frame)
    precondition(restored[0].files.map { $0.url.resolvingSymlinksInPath().path } == [folder.path, file.path])

    let moved = folder.appendingPathComponent("Renamed.txt")
    try FileManager.default.moveItem(at: file, to: moved)
    precondition(restored[0].files[1].url.resolvingSymlinksInPath().path == moved.path)
    module.files.removeAll()
    try storage.save([module])
    precondition(FileManager.default.fileExists(atPath: moved.path))
    precondition(try! storage.load()!.first?.files.isEmpty == true)
    try testLinkedFolder(in: fixture, storage: storage, module: restored[0])
    try testItemControls(in: fixture, storage: storage, module: restored[0])
    try testScratchpad(in: fixture, storage: storage, module: restored[0])
    try testMoveUndo(in: fixture)
    let created = try FileItemOperations.create(in: fixture, name: "Created", directory: true)
    let text = try FileItemOperations.create(in: created, name: "Note", directory: false)
    try Data("keep".utf8).write(to: text)
    precondition(text.lastPathComponent == "Note.txt")
    precondition((try? FileItemOperations.create(in: created, name: "Note.txt", directory: false)) == nil)
    precondition((try? Data(contentsOf: text)) == Data("keep".utf8))
    precondition((try? FileItemOperations.create(in: created, name: "../escape", directory: true)) == nil)
    try testModuleStacks(in: fixture)
    var island = DesktopModule.dynamicIsland()
    island.frame = island.frame.offsetBy(dx: 430, dy: 720)
    island.add([folder, moved, moved])
    try storage.save([restored[0], island])
    let mixedLayout = try storage.load()!
    precondition(mixedLayout[0].kind == nil && mixedLayout[0].files.count == 2)
    precondition(mixedLayout[1].id == island.id && mixedLayout[1].kind == .dynamicIsland)

    precondition(mixedLayout[1].frame == island.frame)
    precondition(mixedLayout[1].files.map(\.path) == [folder.path, moved.path])

    let idle = IslandModuleState()
    precondition(idle.needsInitialBattery(style: .battery, playing: false))
    precondition(!idle.needsInitialBattery(style: .clock, playing: false))
    precondition(!idle.needsInitialBattery(style: .battery, playing: true))
    idle.expanded = true
    precondition(!idle.needsInitialBattery(style: .battery, playing: false))
    idle.expanded = false
    idle.applyBatterySnapshot([])
    precondition(!idle.needsInitialBattery(style: .battery, playing: false))
    let connected = IslandModuleState()
    connected.applyBatterySnapshot(IslandRestContent.example(.battery).batteries)
    precondition(!connected.needsInitialBattery(style: .battery, playing: false))
    let startIdle = Date()
    precondition(idle.atRest(playing: false) && !idle.atRest(playing: true))
    idle.expanded = true
    precondition(!idle.atRest(playing: false))
    idle.expanded = false
    idle.start(minutes: 1, at: startIdle)
    precondition(!idle.atRest(playing: false))
    idle.tick(at: startIdle.addingTimeInterval(60))
    precondition(!idle.atRest(playing: false))
    idle.tick(at: startIdle.addingTimeInterval(64))
    precondition(idle.atRest(playing: false))
    precondition(IslandRestContent.example(.weather).summary.contains("Toronto"))
    precondition(IslandRestContent.example(.bitcoin).summary.contains("Canadian dollars"))
    for palette in ModuleTheme.allCases where !palette.isMac {
        let accent = ModuleBackground.Color(palette.accent)!
        precondition(accent.prefersLightText != palette.color.prefersLightText)
        if let island = IslandTheme(rawValue: palette.rawValue) {
            precondition(island.accent == Color(nsColor: palette.accent))
        }
    }
    for palette in [ModuleTheme.pine, .wisteria, .merlot, .honey, .walnut, .verdeAlpi, .leather, .goldLeaf, .crushedVelvet, .damascusSteel, .departures, .aqua] {
        var background = ModuleBackground()
        background.applyTheme(palette)
        let restored = try JSONDecoder().decode(ModuleBackground.self, from: JSONEncoder().encode(background))
        precondition(restored == background && restored.theme == palette)
        precondition(restored.resolvedStyle == .diagonalGradient && palette.gradientStops.count == 1)
        let island = IslandTheme(rawValue: palette.rawValue)!
        precondition(island.usesPanelStyle && island.accent != nil)
        precondition(island.scheme(system: .dark) == (palette.color.prefersLightText ? .dark : .light))
    }
    // Themes with their own card artwork: readable stock, fixed-scale materials and board rules.
    func contrast(_ first: NSColor, _ second: NSColor) -> CGFloat {
        func luminance(_ color: NSColor) -> CGFloat {
            let rgb = color.usingColorSpace(.sRGB)!
            func linear(_ value: CGFloat) -> CGFloat { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
        }
        let pair = [luminance(first), luminance(second)].sorted()
        return (pair[1] + 0.05) / (pair[0] + 0.05)
    }
    // Bundled materials share one size, so their grain keeps one scale.
    let materials = ModuleTheme.materials.map(\.theme)
    precondition(materials.map(\.rawValue) == ["Walnut", "Verde Alpi", "Leather", "Gold Leaf", "Crushed Velvet", "Damascus Steel"])
    for palette in materials {
        precondition(palette.usesSlabTexture && palette.craft == nil && !palette.drawsTitleStrip)
        precondition(palette.headerTexture?.representations.first.map { $0.pixelsWide == 2172 && $0.pixelsHigh == 724 } == true)
        precondition(palette.headerTexture?.size == CGSize(width: 2172, height: 724))
        precondition(IslandTheme(rawValue: palette.rawValue)?.hasBusyMaterial == palette.hasBusyMaterial)
    }
    for palette in materials.filter(\.hasBusyMaterial) {
        let paper = ModuleBackground.Color(hex: palette.scratchpadColors.paper).appKitColor
        precondition(contrast(palette.scratchpadAccent, paper) >= 4.5)
        precondition(contrast(ModuleBackground.Color(hex: palette.scratchpadColors.text).appKitColor, paper) >= 7)
        for stop in [palette.color] + palette.gradientStops {
            precondition(contrast(palette.accent, stop.appKitColor) >= 4.5 && contrast(palette.textColor!, stop.appKitColor) >= 7)
        }
    }
    precondition(ModuleTheme.leather.cardShade == 0.30 && ModuleTheme.damascusSteel.cardShade > ModuleTheme.crushedVelvet.cardShade)
    precondition(IslandTheme.goldLeaf.scheme(system: .dark) == .light && !IslandTheme.leather.hasBusyMaterial && !IslandTheme.aqua.hasBusyMaterial)
    for style in IslandRestStyle.allCases {
        precondition(IslandTheme.goldLeaf.usesRestPlate(for: style) == ![.clock, .calendar].contains(style))
        precondition(style.needsTightSpacing(small: true, notch: false, plate: false, stale: true) == (style == .weather))
        precondition(!style.needsTightSpacing(small: false, notch: true, plate: true, stale: true))
        let plain: CGFloat = style.visualization || style == .mempool ? 0 : 12
        precondition(style.sideInset(small: true, notch: true, plate: false) == plain && style.sideInset(small: false, notch: false, plate: true) == 0)
        precondition(!IslandTheme.honey.usesRestPlate(for: style) && !IslandTheme.damascusSteel.usesRestPlate(for: style))
    }
    let crafted: [ModuleTheme] = [.departures, .aqua]
    precondition(ModuleTheme.allCases.filter { $0.craft != nil } == crafted)
    for palette in crafted {
        let craft = palette.craft!
        precondition(craft.theme == palette && ModuleTheme(rawValue: palette.rawValue) == palette)
        precondition(IslandTheme(rawValue: palette.rawValue)?.scheme(system: .dark) == (craft == .aqua ? .light : .dark))
        if craft == .aqua { precondition(craft.cardRadius != nil && contrast(palette.accent, palette.color.appKitColor) >= 4.5) }
        precondition(IslandTheme(rawValue: palette.rawValue)?.craft == craft && palette.usesSlabTexture)
        precondition(contrast(NSColor(craft.ink), NSColor(craft.card)) >= 7)
        precondition(contrast(palette.accent, NSColor(craft.card)) >= 4.5)
        for texture in [palette.headerTexture, palette.panelTexture] {
            precondition(texture?.size == CGSize(width: CraftTexture.points.width * 2, height: CraftTexture.points.height * 2))
        }
    }
    precondition(ModuleTheme.aqua.panelTexture !== ModuleTheme.aqua.headerTexture)
    precondition(ModuleTheme.aqua.drawsTitleStrip && !ModuleTheme.walnut.drawsTitleStrip && !ModuleTheme.pine.drawsTitleStrip)
    // Saved layouts hold these names.
    precondition(crafted.map(\.rawValue) == ["Departures", "Aqua"])
    precondition(ModuleTheme.walnut.craft == nil && ModuleTheme.walnut.panelTexture === ModuleTheme.walnut.headerTexture)
    precondition(CraftTexture.points.height.truncatingRemainder(dividingBy: 14) == 0)
    precondition(IslandDashboardModule.photos.keepsOwnArtwork && !IslandDashboardModule.weather.keepsOwnArtwork)
    testCardSurfaces()
    testTabEdges()
    testAddTabPlacement()
    var boardCalendar = Calendar(identifier: .gregorian)
    boardCalendar.timeZone = TimeZone(identifier: "America/Toronto")!
    func boardDate(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        boardCalendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }
    let boardNow = boardDate(21, 9, 5)
    let boardHome = boardCalendar.timeZone
    precondition(DepartureBoard.clock(boardNow, zone: boardHome, period: true) == .init(hour: " 9", minute: "05", period: "AM"))
    precondition(DepartureBoard.clock(boardNow, zone: boardHome, period: false) == .init(hour: "09", minute: "05", period: ""))
    precondition(DepartureBoard.clock(boardDate(21, 0, 30), zone: boardHome, period: true).hour == "12")
    precondition(DepartureBoard.countdown(from: boardNow, to: boardDate(21, 9, 27), calendar: boardCalendar) == "in 22 min")
    precondition(DepartureBoard.countdown(from: boardNow, to: boardDate(21, 11, 5), calendar: boardCalendar) == "in 2 h")
    precondition(DepartureBoard.countdown(from: boardNow, to: boardDate(21, 10, 35), calendar: boardCalendar) == "in 1 h 30 min")
    precondition(DepartureBoard.countdown(from: boardNow, to: boardDate(22, 0, 10), calendar: boardCalendar) == "Tomorrow")
    let boardAway = TimeZone(identifier: "Asia/Tokyo")!
    precondition(DepartureBoard.dayOffset(of: boardAway, at: boardDate(21, 20, 0), from: boardHome) == 1)
    precondition(DepartureBoard.dayOffset(of: boardAway, at: boardDate(21, 5, 0), from: boardHome) == 0)
    precondition(DepartureBoard.dayOffset(of: boardHome, at: boardDate(21, 20, 0), from: boardAway) == -1)
    // Every weather symbol must be one macOS can draw, on light and dark cards.
    for code in [0, 1, 2, 3, 45, 61, 71, 95] {
        precondition(NSImage(systemSymbolName: IslandWeatherView.condition(code).icon + ".fill", accessibilityDescription: nil) != nil)
    }
    // Today's events show a time alone; later ones name the day.
    let todayLabel = AgendaCard.startLabel(boardDate(21, 14, 30), now: boardNow, calendar: boardCalendar)
    let tomorrowLabel = AgendaCard.startLabel(boardDate(22, 14, 30), now: boardNow, calendar: boardCalendar)
    precondition(!todayLabel.contains(",") && tomorrowLabel == "Tomorrow, " + todayLabel)
    // Gains and losses stay legible on light cards as well as dark ones.
    for color in [IslandColors.green, IslandColors.red] {
        for (name, card) in [(NSAppearance.Name.aqua, NSColor.white), (.darkAqua, NSColor(white: 0.16, alpha: 1))] {
            NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                precondition(contrast(NSColor(cgColor: NSColor(color).cgColor)!, card) >= 4.5)
            }
        }
    }
    // Native texture pixels map to two pixels per point at all panel sizes.
    let materialImageSize = CGSize(width: 2172, height: 724)
    let compactTiles = PremiumTextureGrid.tiles(in: CGSize(width: 210, height: 32), imageSize: materialImageSize)
    let regularTiles = PremiumTextureGrid.tiles(in: CGSize(width: 780, height: 340), imageSize: materialImageSize)
    let wideTiles = PremiumTextureGrid.tiles(in: CGSize(width: 1800, height: 500), imageSize: materialImageSize)
    precondition(compactTiles == regularTiles && compactTiles.count == 1)
    precondition(wideTiles.count == 4 && wideTiles[0] == compactTiles[0])
    precondition(wideTiles[0].rect == CGRect(x: 0, y: 0, width: 1086, height: 362))
    precondition(wideTiles[1].rect.minX == wideTiles[0].rect.maxX && wideTiles[1].mirrorX)
    precondition(wideTiles[2].rect.minY == wideTiles[0].rect.maxY && wideTiles[2].mirrorY)
    precondition(wideTiles[3].mirrorX && wideTiles[3].mirrorY)
    precondition(PremiumTextureGrid.tiles(in: .zero, imageSize: materialImageSize).isEmpty)
    let retired = try JSONDecoder().decode(ModuleTheme.self, from: Data(#""Forgery Bureau""#.utf8))
    precondition(retired == .wisteria)
    let legacy = try JSONDecoder().decode(ModuleBackground.self, from: Data(#"{"theme":"Graphite","transparency":12,"style":"Dots"}"#.utf8))
    precondition(legacy.theme == .macOSDark && legacy.transparency == 12 && legacy.style == .dots)
    // Removed themes open as their replacement, in its colors.
    precondition(ModuleTheme.retired.allSatisfy { ModuleTheme(rawValue: $0.key) == nil && IslandTheme(rawValue: $0.value.rawValue) != nil })
    for (name, next) in ModuleTheme.retired {
        func saved(_ style: String) throws -> ModuleBackground {
            let old = #"{"red":0.9,"green":0.1,"blue":0.1}"#
            return try JSONDecoder().decode(ModuleBackground.self, from: Data("""
                {"theme":"\(name)","transparency":7,"style":"\(style)","color":\(old),"gradientStrength":60,
                 "lookBeforeSample":{"theme":"\(name)","color":\(old)}}
                """.utf8))
        }
        let solid = try saved("Solid"), gradient = try saved("Diagonal Gradient"), dots = try saved("Dots")
        for background in [solid, gradient, dots] {
            precondition(background.theme == next && background.color == next.color && background.transparency == 7)
            precondition(background.lookBeforeSample == .init(color: next.color, theme: next))
        }
        precondition(solid.style == next.style && gradient.style == next.style && dots.style == .dots)
        precondition(gradient.gradientStrength == 60 && solid.gradientStrength == (next.style.isGradient ? 100 : 60))
    }
    var sync = ThemeSync()
    precondition(sync.update(.walnut) == nil && sync.update(.walnut) == nil)
    precondition(sync.update(.aqua) == .aqua && sync.update(.aqua) == nil)
    precondition(sync.update(nil) == nil && sync.update(.aqua) == .aqua)
    let suite = "ThemeTest." + UUID().uuidString
    if let defaults = UserDefaults(suiteName: suite) {
        defer { defaults.removePersistentDomain(forName: suite) }
        for (name, next) in ModuleTheme.retired {
            defaults.set(name, forKey: IslandTheme.key)
            StudioSettings.migrateRetiredTheme(in: defaults)
            precondition(defaults.string(forKey: IslandTheme.key) == next.rawValue)
        }
        for key in ["NewTheme", "NightSurface", "Surface.Playback"] { defaults.set("Graphite", forKey: key) }
        defaults.set("Default", forKey: IslandTheme.key)
        StudioSettings.migrateRetiredTheme(in: defaults)
        for key in ["NewTheme", "NightSurface", "Surface.Playback"] {
            precondition(defaults.string(forKey: key) == "macOS Dark")
        }
        precondition(defaults.string(forKey: IslandTheme.key) == "Default")
    }
    var nativeBackground = ModuleBackground()
    nativeBackground.applyTheme(.macOS)
    let savedNative = try JSONEncoder().encode(nativeBackground)
    let restoredNative = try JSONDecoder().decode(ModuleBackground.self, from: savedNative)
    precondition(restoredNative == nativeBackground && restoredNative.theme == .macOS)
    precondition(IslandTheme(rawValue: ModuleTheme.macOS.rawValue) == .macOS)
    nativeBackground.applyTheme(.macOSDark)
    let darkBackground = try JSONDecoder().decode(ModuleBackground.self, from: JSONEncoder().encode(nativeBackground))
    precondition(darkBackground.theme == .macOSDark && darkBackground.theme?.isMac == true)
    precondition(IslandTheme(rawValue: "macOS Dark") == .macOSDark)
    precondition(IslandTheme.standard.accent == nil && IslandTheme.standard.panel == IslandColors.footer)
    for theme in IslandTheme.allCases where theme != .standard {
        precondition((theme == .custom || ModuleTheme(rawValue: theme.rawValue) != nil) && theme.accent != nil)
    }
    precondition(IslandRestContent.example(.battery).summary.contains("72% charging"))
    for (name, label) in [("Magic Mouse", "Mouse"), ("Magic Keyboard", "Keyboard"),
                          ("Magic Trackpad", "Trackpad"), ("AirPods", "AirPods"), ("My Magic Mouse", "My Magic Mouse")] {
        let device = IslandBattery(id: name, name: name, icon: "battery.100", percent: 80, charging: false)
        precondition(device.cardName == label && device.name == name)
    }
    precondition(IslandBattery(id: "mouse", name: "Mouse", icon: "computermouse", percent: 21, charging: false).accent == IslandColors.green)
    precondition(IslandBattery(id: "mouse", name: "Mouse", icon: "computermouse", percent: 20, charging: false).accent == .red)
    precondition(IslandBattery(id: "mouse", name: "Mouse", icon: "computermouse", percent: 20, charging: true).accent == IslandColors.green)
    let grip = IslandGripDots().path(in: CGRect(x: 0, y: 0, width: 10, height: 10))
    for y: CGFloat in [1.25, 5, 8.75] {
        for x: CGFloat in [1.25, 5, 8.75] { precondition(grip.contains(CGPoint(x: x, y: y))) }
    }
    let noteSuite = "DesktopModules.NotepadTests." + UUID().uuidString
    let noteStore = UserDefaults(suiteName: noteSuite)!
    defer { noteStore.removePersistentDomain(forName: noteSuite) }
    for (i, text) in ["First", "Second", "Third", ""].enumerated() {
        noteStore.set(text, forKey: IslandNotes.key(i))
    }
    let middle = IslandNotes.remove(at: 1, count: 4, styles: "[0][2]", defaults: noteStore)
    precondition(middle == (1, 3, "[0][1]"))
    precondition(noteStore.string(forKey: IslandNotes.key(1)) == "Third")
    precondition(noteStore.object(forKey: IslandNotes.key(3)) == nil)
    let empty = IslandNotes.remove(at: 2, count: 3, styles: middle.styles, defaults: noteStore)
    precondition(empty == (1, 2, "[0][1]"))
    let firstDeletion = IslandNotes.remove(at: 0, count: 2, styles: empty.styles, defaults: noteStore)
    precondition(firstDeletion == (0, 1, "[0]") && noteStore.string(forKey: "IslandNotepadText") == "Third")
    let cleared = IslandNotes.remove(at: 0, count: 1, styles: firstDeletion.styles, defaults: noteStore)
    precondition(cleared == (0, 1, "") && noteStore.object(forKey: "IslandNotepadText") == nil)

    let focus = IslandModuleState()
    let focusStart = Date(timeIntervalSince1970: 100)
    focus.start(minutes: 5, at: focusStart)
    precondition(focus.remaining == "05:00" && focus.focusProgress == 0)
    focus.tick(at: focusStart.addingTimeInterval(150))
    precondition(focus.remaining == "02:30" && focus.focusProgress == 0.5)
    focus.tick(at: focus.end!)
    precondition(focus.finished && focus.end == nil && focus.focusProgress == 1)
    focus.tick(at: focusStart.addingTimeInterval(303))
    precondition(!focus.finished && focus.remaining == "00:00")
    focus.start(minutes: 15, at: focusStart)
    focus.reset()
    precondition(focus.end == nil && !focus.finished && focus.focusProgress == 0)
    var stackCandidates = mixedLayout
    precondition(!ModuleStacks.attach(island.id, to: restored[0].id, in: &stackCandidates))
    let backup = LayoutBackup(modules: mixedLayout)
    let backedUpIsland = try backup.restored().last
    precondition(backedUpIsland?.kind == .dynamicIsland && backedUpIsland?.frame == island.frame)
    precondition(backedUpIsland?.files.map(\.path) == [folder.path, moved.path])

    let copy = fixture.appendingPathComponent("Copy.txt")
    try TrayExport.write(moved, to: copy, as: nil, replaceExisting: false)
    let expected = try Data(contentsOf: moved)
    precondition(try! Data(contentsOf: copy) == expected)
    try Data("Old copy".utf8).write(to: copy)
    try TrayExport.write(moved, to: copy, as: nil, replaceExisting: true)
    precondition(try! Data(contentsOf: copy) == expected)

    let image = fixture.appendingPathComponent("Pixel.png")
    let pixel = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP476AAAAOhAWAv9IBkAAAAAElFTkSuQmCC"
    try Data(base64Encoded: pixel)!.write(to: image)
    let jpeg = fixture.appendingPathComponent("Pixel.jpg")
    try TrayExport.write(image, to: jpeg, as: .jpeg, replaceExisting: false)
    let exportedImage = CGImageSourceCreateWithURL(jpeg as CFURL, nil)!
    precondition(CGImageSourceGetType(exportedImage) as String? == UTType.jpeg.identifier)
    precondition(CGImageSourceCreateImageAtIndex(exportedImage, 0, nil)?.width == 1)

    precondition(IslandDashboardModule.restored(from: nil) == [.playback, .battery, .weather])
    precondition(IslandDashboardModule.restored(from: []) == [])
    precondition(IslandDashboardModule.restored(from: ["Weather", "Old card", "Battery", "Weather"])
                 == [.weather, .battery])

    let cards = IslandDashboardModule.defaults
    let cardTarget = IslandDashboardModule.destination(from: 0, count: cards.count, translation: CGSize(width: 500, height: 0))
    precondition(cardTarget == 2)
    precondition(IslandDashboardModule.moving(cards, from: 0, to: cardTarget) == [.battery, .weather, .playback])
    precondition(IslandDashboardModule.destination(from: 2, count: cards.count, translation: CGSize(width: -130, height: 0)) == 1)

    precondition(IslandDashboardModule.slots(from: ["Stocks", "Battery", "Notepad", "Weather"])
                 == [.bitcoin, .battery, .notepad])
    precondition(IslandDashboardModule.restored(from: ["Stocks", "BTC Price"]) == [.bitcoin])
    precondition(IslandDashboardModule.slots(from: ["World Clock", "Unknown", "World Clock"])
                 == [.worldClock, .playback, .battery])
    let six = IslandDashboardModule.slots(from: nil, count: 6)
    precondition(six == [.playback, .battery, .weather, .calculator, .notepad, .worldClock])
    let twoRowTarget = IslandDashboardModule.destination(from: 0, count: six.count,
                                                         translation: CGSize(width: 234, height: 190))
    precondition(twoRowTarget == 4)
    precondition(IslandDashboardModule.preservingHiddenSlots(visible: [.playback, .notepad, .weather], stored: six)
                 == [.playback, .notepad, .weather, .calculator, .battery, .worldClock])
    precondition(IslandDashboardModule.preservingHiddenSlots(visible: [.playback, .calculator, .worldClock],
                                                               stored: six, startingAt: 3)
                 == [.notepad, .battery, .weather, .playback, .calculator, .worldClock])
    precondition(IslandPlacement.settled(from: .zero, to: CGPoint(x: 3, y: 4)))
    precondition(!IslandPlacement.settled(from: .zero, to: CGPoint(x: 12, y: 7)))
    var outline = IslandOutline(notch: true, expanded: false, corner: 30)
    outline.animatableData = 0.5
    let bounds = CGRect(x: 0, y: 0, width: 340, height: 140)
    precondition(outline.path(in: bounds) != IslandOutline(notch: true, expanded: false, corner: 30).path(in: bounds))
    precondition(outline.path(in: bounds) != IslandOutline(notch: true, expanded: true, corner: 30).path(in: bounds))
    // The expanded corners follow the theme's cards, and the collapsed ones never change.
    precondition(IslandOutline.corner(around: nil) == 26)
    for craft in IslandTheme.allCases.compactMap(\.craft) {
        let corner: CGFloat = IslandOutline.corner(around: craft)
        precondition(corner == (craft.cardRadius ?? 16) + 10)
        for notch in [true, false] {
            precondition(IslandOutline(notch: notch, expanded: false, corner: corner).path(in: bounds)
                         == IslandOutline(notch: notch, expanded: false).path(in: bounds))
        }
    }
    precondition(IslandPage.status.nextTab(forward: false) == .camera)
    precondition(IslandPage.camera.nextTab(forward: true) == .status)
    precondition(IslandPage.clipboard.nextTab(forward: true) == .camera)
    precondition(IslandDashboardModule.replacing(cards, at: 0, with: .calculator)
                 == [.calculator, .battery, .weather])
    precondition(IslandDashboardModule.replacing(cards, at: 0, with: .weather)
                 == [.weather, .battery, .playback])
    precondition(IslandDashboardModule.replacing(cards, at: 3, with: .bitcoin) == cards)

    precondition(IslandDashboardModule.slots(from: ["Selfie Camera", "Word Clues", "News"])
                 == [.selfieCamera, .news, .playback])
    precondition(IslandDashboardModule.slots(from: nil, count: 9).count == 9 && !IslandDashboardModule.available.contains(.wordClues))
    let torontoZone = TimeZone(identifier: "America/Toronto")!
    let dateReader = ISO8601DateFormatter()
    let beforeMidnight = dateReader.date(from: "2026-03-08T04:59:00Z")!
    let afterMidnight = dateReader.date(from: "2026-03-08T05:01:00Z")!
    let followingMidnight = dateReader.date(from: "2026-03-09T04:01:00Z")!
    let day = IslandWordPuzzle.day(for: afterMidnight, timeZone: torontoZone)
    precondition(IslandWordPuzzle.day(for: beforeMidnight, timeZone: torontoZone) == day - 1)
    precondition(IslandWordPuzzle.day(for: followingMidnight, timeZone: torontoZone) == day + 1)
    precondition(IslandWordPuzzle.puzzles.allSatisfy {
        $0.answer.count == 5 && $0.answer.allSatisfy { $0.isASCII && $0.isUppercase } && $0.clues.count == 3
    })
    var word = IslandWordProgress(day: day)
    let puzzle = IslandWordPuzzle.forDay(day)
    word.type("a-1bcdef")
    precondition(word.entry == "ABCDE" && !word.submit(puzzle))
    for _ in 0..<4 { word.reveal() }
    precondition(word.clue == 2)
    word.type(puzzle.answer.lowercased())
    precondition(word.submit(puzzle))
    word.type("XXXXX")
    precondition(word.entry == puzzle.answer)
    let savedWord = try JSONEncoder().encode(word)
    precondition(IslandWordProgress.load(savedWord, forDay: day) == word)
    precondition(IslandWordProgress.load(savedWord, forDay: day + 1) == IslandWordProgress(day: day + 1))
    word.reset()
    precondition(word == IslandWordProgress(day: day))

    var calculator = IslandCalculator()
    ["9", "6", "+", "3", "2", "="].forEach { calculator.press($0) }
    precondition(calculator.display == "128" && calculator.expression == "96 + 32")
    ["÷", "0", "="].forEach { calculator.press($0) }
    precondition(calculator.display == "Error")
    ["0", ".", "1", "+", "0", ".", "2", "="].forEach { calculator.press($0) }
    precondition(calculator.display == "0.3")

    precondition(calculator.history.first == "0.1 + 0.2 = 0.3")
    calculator.press("C")
    precondition(calculator.history.count == 3 && calculator.display == "0")
    ["2","*","4","\r"].compactMap(IslandCalculator.key).forEach { calculator.press($0) }
    precondition(calculator.display == "8")
    precondition(IslandCalculator.key(" ") == nil)
    precondition(IslandClipboard.excluded("Mail, com.apple.Safari", name: "mail", bundle: nil))
    precondition(IslandClipboard.excluded("Mail, com.apple.Safari", name: nil, bundle: "com.apple.safari"))
    precondition(!IslandClipboard.excluded("Mail", name: "Mail Helper", bundle: nil))
    precondition(IslandClipboard.Clip(text: "#f6a", source: nil).swatch != nil)
    precondition(IslandClipboard.Clip(text: "a@example.com", source: nil).symbol == "envelope")
    precondition(IslandClipboard.Clip(text: "+1 (416) 555-0123", source: nil).symbol == "phone")
    precondition(IslandClipboard.Clip(text: "https://example.org", source: nil).symbol == "link")
    let instant = Date(timeIntervalSince1970: 1_800_000_000)
    let toronto = IslandWorldClockCard.localTime(at: instant, in: TimeZone(identifier: "America/Toronto")!)
    let london = IslandWorldClockCard.localTime(at: instant, in: TimeZone(identifier: "Europe/London")!)
    let tokyo = IslandWorldClockCard.localTime(at: instant, in: TimeZone(identifier: "Asia/Tokyo")!)
    precondition(Set([toronto, london, tokyo]).count == 3)
    let noon = ISO8601DateFormatter().date(from: "2026-07-01T12:20:35Z")!
    let torontoHands = IslandWorldClockCard.localClock(at: noon, in: TimeZone(identifier: "America/Toronto")!)
    let tokyoHands = IslandWorldClockCard.localClock(at: noon, in: TimeZone(identifier: "Asia/Tokyo")!)
    precondition(torontoHands == (8, 20, 35) && tokyoHands == (21, 20, 35))

    let chart = """
        {"chart":{"result":[{"meta":{"currency":"CAD","regularMarketPrice":125000,"chartPreviousClose":100000,
                                    "regularMarketTime":123456},"timestamp":[100,200,300],
                            "indicators":{"quote":[{"close":[100000,null,125000]}]}}]}}
        """
    let quote = try IslandBitcoin.decode(Data(chart.utf8))
    precondition(quote.price == 125000 && quote.change == 25)
    precondition(quote.series == [100000, 125000])
    precondition(quote.times.map { $0?.timeIntervalSince1970 } == [100,300])
    precondition(IslandBitcoin.Span.allCases.map { $0.query.0 } == ["1d","7d","1mo","1y"])
    precondition(quote.timestamp == Date(timeIntervalSince1970: 123456))
    precondition((try? IslandBitcoin.decode(Data(#"{"chart":{"result":null}}"#.utf8))) == nil)
    precondition((try? IslandBitcoin.decode(Data(chart.replacingOccurrences(of: "CAD", with: "USD").utf8))) == nil)
    // A stock that can't be refreshed keeps its last price until a new one arrives.
    var stocks = StockQuotes()
    stocks.receive(nil, for: "AAPL")
    precondition(stocks.quotes.isEmpty && stocks.outdated.isEmpty)
    stocks.receive(Data(chart.utf8), for: "AAPL")
    stocks.receive(Data(chart.utf8), for: "SHOP.TO")
    precondition(stocks.quotes["AAPL"]?.price == 125000 && stocks.currencies["AAPL"] == "CAD" && stocks.outdated.isEmpty)
    stocks.receive(nil, for: "AAPL")
    precondition(stocks.quotes["AAPL"]?.price == 125000 && stocks.outdated == ["AAPL"])
    stocks.receive(Data("Too many requests".utf8), for: "SHOP.TO")
    precondition(stocks.quotes["SHOP.TO"]?.price == 125000 && stocks.outdated == ["AAPL", "SHOP.TO"])
    stocks.receive(Data(chart.replacingOccurrences(of: "125000", with: "130000").utf8), for: "AAPL")
    precondition(stocks.quotes["AAPL"]?.price == 130000 && stocks.outdated == ["SHOP.TO"])
    let accessoryPower = """
        Now drawing from 'AC Power'
         -Master Controller (id=26476544)\t12%; charging present: true
         -Magic Keyboard (id=26476545)\t80%; charging present: false
         -Unknown (id=26476546)\t70%
        """
    precondition(IslandAccessoryPower.chargingStates(from: accessoryPower)
                 == ["Master Controller": true, "Magic Keyboard": false])

    precondition(IslandDashboardModule.slots(from: ["News", "Battery", "Weather"]) == [.news, .battery, .weather])
    let newsFeed = """
        <rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/"><channel>
        <item><title>Toronto &amp; its libraries</title><link>https://www.cbc.ca/story/first</link>
        <pubDate>Thu, 10 Dec 2026 20:50:20 EST</pubDate>
        <description><![CDATA[<img src='https://i.cbc.ca/lead.jpg?a=1&amp;b=2'/>]]></description></item>
        <item><title>Duplicate story</title><link>https://www.cbc.ca/story/first</link></item>
        <item><title>Unexpected host</title><link>javascript:alert(1)</link></item>
        <item><title>Another article</title><link>https://www.cbc.ca/story/second</link>
        <media:group><media:content url="https://i.cbc.ca/video.mp4" medium="video"/>
        <media:thumbnail url="https://i.cbc.ca/second.jpg"/></media:group></item>
        <item><title>Third article</title><link>https://www.cbc.ca/story/third</link></item>
        </channel></rss>
        """
    let headlines = try IslandNews.decode(Data(newsFeed.utf8))
    precondition(headlines.map(\.title) == ["Toronto & its libraries", "Another article", "Third article"])
    precondition(headlines[0].published == ISO8601DateFormatter().date(from: "2026-12-11T01:50:20Z")!)
    precondition(headlines[0].thumbnail?.absoluteString == "https://i.cbc.ca/lead.jpg?a=1&b=2")
    precondition(headlines[1].thumbnail?.absoluteString == "https://i.cbc.ca/second.jpg")
    precondition(headlines[1].published == nil && headlines[2].thumbnail == nil)
    precondition((try? IslandNews.decode(Data("<rss/>".utf8))) == nil)

    let untypedImage = newsFeed.replacingOccurrences(of: "media:thumbnail url=", with: "media:content url=")
    let pictures = try IslandNews.decode(Data(untypedImage.utf8))
    precondition(pictures[1].thumbnail == headlines[1].thumbnail)
    let apFeed = """
        <rss><channel>
        <item><title>Sample report - AP News</title><link>https://news.google.com/rss/articles/one</link>
        <source url="https://apnews.com">AP News</source></item>
        <item><title>Another outlet</title><link>https://news.google.com/rss/articles/two</link>
        <source url="https://example.com">Other</source></item>
        </channel></rss>
        """
    let apItems = try IslandNews.decode(Data(apFeed.utf8), feed: .ap)
    precondition(apItems.map(\.title) == ["Sample report"])
    precondition(IslandNewsFeed.allCases.filter { $0 != .custom }.allSatisfy { $0.url(custom: "")?.scheme == "https" })
    precondition(IslandNewsFeed.bbcTech.publisher == "BBC News" && IslandNewsFeed.guardianWorld.publisher == "The Guardian")
    let display = CGRect(x: 0, y: 0, width: 1440, height: 900)
    for scale: CGFloat in [1, 2] {
        let compact = IslandPlacement.frame(for: CGSize(width: 176, height: 40), in: display,
                                            scale: scale, cameraInset: 0)
        let expanded = IslandPlacement.frame(for: CGSize(width: 716, height: 213), in: display,
                                             scale: scale, cameraInset: 0)
        precondition(compact.midX == display.midX && expanded.midX == display.midX)
        precondition(compact.maxY == expanded.maxY)
        precondition(IslandPlacement.contentSize(in: expanded, cameraInset: 0, notch: false)
                     == CGSize(width: 716, height: 213))
        let oversized = IslandPlacement.frame(for: display.size, in: display, scale: scale, cameraInset: 0)
        let available = IslandPlacement.contentSize(in: oversized, cameraInset: 0, notch: false)
        precondition(available.width < display.width && available.height < display.height)
        precondition((display.maxY - expanded.maxY + IslandPlacement.edgeInset) * scale == 10)
        for cameraInset: CGFloat in [0, 32] {
            let notch = IslandPlacement.frame(for: CGSize(width: 176, height: 40), in: display,
                                              scale: scale, cameraInset: cameraInset, notch: true)
            let expandedNotch = IslandPlacement.frame(for: CGSize(width: 716, height: 213), in: display,
                                                      scale: scale, cameraInset: cameraInset, notch: true)
            precondition(notch.maxY == display.maxY && expandedNotch.maxY == display.maxY)
            precondition(notch.midX == display.midX && expandedNotch.midX == display.midX)
            precondition(IslandPlacement.contentSize(in: expandedNotch, cameraInset: cameraInset, notch: true)
                         == CGSize(width: 716 - 2 * IslandPlacement.expandedNotchGutter, height: 213))
            precondition(notch.height == 40 + cameraInset + IslandPlacement.edgeInset)
            if cameraInset > 0 {
                let floating = IslandPlacement.frame(for: CGSize(width: 210, height: 40),
                    in: display, scale: scale, cameraInset: cameraInset)
                precondition(display.maxY - cameraInset - floating.maxY + IslandPlacement.edgeInset
                             == IslandPlacement.detachedCameraGap)
            }
        }
    }
    precondition(!IslandWeatherView.showsCloud(for: nil) && !IslandWeatherView.showsCloud(for: 1))
    precondition(IslandWeatherView.showsCloud(for: 2) && IslandWeatherView.showsCloud(for: 3))

    func track(playing: Bool) -> IslandPlayback.Track {
        IslandPlayback.Track(title: "Track", artist: "", playing: playing, elapsed: 0,
                             duration: 30, artworkData: nil, artworkURL: nil)
    }
    let playing = track(playing: true)
    let paused = track(playing: false)
    precondition(IslandPlayback.activePlayer(in: [.music: paused, .spotify: playing],
                                             previous: [:], selected: .music) == .spotify)
    precondition(IslandPlayback.activePlayer(in: [.music: playing, .spotify: playing],
                                             previous: [.music: playing, .spotify: paused],
                                             selected: .music) == .spotify)
    precondition(IslandPlayback.activePlayer(in: [.music: playing, .spotify: playing],
                                             previous: [.music: playing, .spotify: playing],
                                             selected: .spotify) == .spotify)

    let mediaStarted = Date(timeIntervalSince1970: 100)
    let mediaPaused = mediaStarted.addingTimeInterval(1)
    let islandState = IslandModuleState()
    islandState.tick(at: mediaStarted)
    islandState.observePlayback(isPlaying: true, hasTrack: true, at: mediaStarted)
    islandState.observePlayback(isPlaying: false, hasTrack: true, at: mediaPaused)
    islandState.tick(at: mediaPaused.addingTimeInterval(2))
    precondition(islandState.compactRetainsPlayback)
    islandState.observePlayback(isPlaying: false, hasTrack: true, at: mediaPaused.addingTimeInterval(2))
    islandState.tick(at: mediaPaused.addingTimeInterval(3))
    precondition(!islandState.compactRetainsPlayback)
    islandState.observePlayback(isPlaying: true, hasTrack: true, at: mediaPaused.addingTimeInterval(4))
    islandState.observePlayback(isPlaying: false, hasTrack: false, at: mediaPaused.addingTimeInterval(5))
    precondition(!islandState.compactRetainsPlayback)

    let weatherJSON = """
        {
          "current": {"time":"2026-12-10T23:30","temperature_2m":1,"weather_code":3},
          "daily": {
            "time":["2026-12-10","2026-12-11","2026-12-12","2026-12-13","2026-12-14","2026-12-15","2026-12-16"],
            "temperature_2m_max":[8,7,6,5,4,3,2],"temperature_2m_min":[0,-1,-2,-3,-4,-5,null],
            "weather_code":[3,2,1,0,3,61,null]
          }
        }
        """
    let forecast = try JSONDecoder().decode(IslandWeather.Forecast.self, from: Data(weatherJSON.utf8))
    precondition(forecast.current.temperature == 1 && forecast.current.code == 3)
    let days = forecast.daily.days
    precondition(days.count == 7 && days[0].high == 8 && days[1].code == 2)
    precondition(days[6].id == "2026-12-16" && days[6].high == 2 && days[6].low == nil && days[6].code == nil)

    print("Passed layout, appearance, file actions, scratchpad storage, move undo, and Dynamic Island checks.")
}

/// The full-screen clock reads like the menu bar's.
@MainActor private func testFullScreenClock() {
    let zone = TimeZone(identifier: "America/Toronto")!, date = Date(timeIntervalSince1970: 1_798_180_156)
    func text(_ style: FullScreenClock.Style, _ locale: String = "en_US") -> String {
        FullScreenClock.text(date, style: style, locale: Locale(identifier: locale), timeZone: zone)
            .replacingOccurrences(of: "\u{202F}", with: " ")
    }
    precondition(text(.init()) == "Fri Dec 25  1:29 AM")
    precondition(text(.init(date: false, seconds: true)) == "Fri  1:29:16 AM")
    precondition(text(.init(weekday: false, dayPeriod: false)) == "Dec 25  1:29")
    precondition(text(.init(date: false, weekday: false)) == "1:29 AM")
    precondition(text(.init(date: false, weekday: false), "en_GB") == "01:29")
}

/// The selected tab keeps its whole edge at both ends of the strip.
private func testTabEdges() {
    let strip = DividerTabs(frame: CGRect(x: 0, y: 0, width: 310, height: DividerTabs.height))
    let ids = [UUID(), UUID()]
    for (selected, edges) in [(0, [CGFloat(25), 137]), (1, [CGFloat(141), 253])] {
        strip.show(ids.enumerated().map { index, id in
            ModuleStackTab(id: id, name: "Tab", selected: index == selected, color: nil, theme: .walnut)
        })
        strip.needsLayout = true
        strip.layoutSubtreeIfNeeded()
        guard let opening = ModuleSurface.bandOpening(for: strip) else { preconditionFailure("No selected tab") }
        for x in edges { precondition(opening.contains(CGPoint(x: x, y: 12))) }
        precondition(!opening.contains(CGPoint(x: edges[0] - 2, y: 12)) && !opening.contains(CGPoint(x: edges[1] + 2, y: 12)))
    }
}

/// The plus follows the last tab, and stays inside the strip when the tabs scroll or the module is narrow.
private func testAddTabPlacement() {
    for (width, count, left) in [(CGFloat(560), 3, CGFloat(372)), (320, 5, 266), (224, 2, 170), (224, 1, 140)] {
        let strip = DividerTabs(frame: CGRect(x: 0, y: 0, width: width, height: DividerTabs.height))
        strip.show((0..<count).map { index in
            ModuleStackTab(id: UUID(), name: "Tab", selected: index == count - 1, color: nil, theme: nil)
        })
        strip.layoutSubtreeIfNeeded()
        let add = strip.addButton.frame
        precondition(add.minX == left && add.maxX <= width - 26)
        // The selected tab is in view and clear of the plus.
        guard let tab = strip.selectedOpening?.boundingBox else { preconditionFailure("No selected tab") }
        precondition(tab.width == DividerTabs.tabWidth && tab.maxX < add.minX)
        precondition(strip.hitTest(CGPoint(x: add.midX, y: add.midY)) === strip.addButton)
    }
}

/// Desktop cards follow the panel's theme by the Island's rules.
private func testCardSurfaces() {
    func desktop(_ card: IslandDashboardModule, _ panel: ModuleTheme?, _ custom: IslandTheme? = nil) -> CardSurface {
        CardSurface(card, panel: panel, custom: custom)
    }
    for palette in ModuleTheme.allCases {
        let match = IslandTheme(rawValue: palette.rawValue)
        for card in IslandDashboardModule.allCases {
            let surface = desktop(card, palette)
            precondition(surface.themed == (match?.usesPanelStyle == true && !card.keepsOwnArtwork))
            precondition(surface.craft == (card.keepsOwnArtwork ? nil : palette.craft))
            guard let match else { continue }
            let island = CardSurface(card, theme: match, custom: nil)
            for system in [ColorScheme.light, .dark] {
                precondition(surface.scheme(system: system) == island.scheme(system: system))
                precondition(surface.edge(system: system) == island.edge(system: system))
                // Dynamic colors only compare once they are resolved.
                var values = EnvironmentValues()
                values.colorScheme = surface.scheme(system: system)
                precondition(surface.headerInk(system: system).resolve(in: values)
                             == island.headerInk(system: system).resolve(in: values))
            }
        }
    }
    // Panel-style themes show through; the others keep the sky and colored battery readings.
    precondition([ModuleTheme.walnut, .pine, .honey, .macOS, .macOSDark].allSatisfy { desktop(.weather, $0).themed })
    precondition([ModuleTheme.vaporwave, .deepOcean].allSatisfy { !desktop(.weather, $0).themed && !desktop(.battery, $0).themed })
    precondition(desktop(.battery, .vaporwave).headerInk(system: .light) == IslandTheme.vaporwave.accent)
    precondition(desktop(.weather, .macOS).scheme(system: .light) == .light && desktop(.weather, .macOS).scheme(system: .dark) == .dark)
    precondition(desktop(.weather, .macOSDark).scheme(system: .light) == .dark)
    precondition(desktop(.weather, .honey).edge(system: .dark) == 0.68 && desktop(.weather, .walnut).edge(system: .light) == 0.20)
    // Matcha, Terracotta, custom colors and plain panels have no Island equivalent.
    for panel in [ModuleTheme.matcha, .terracotta, nil] {
        let surface = desktop(.weather, panel)
        precondition(surface.theme == .standard && !surface.themed && surface.macAccent == nil)
        precondition(surface.scheme(system: .light) == .dark && surface.headerInk(system: .light) == .white)
        precondition(surface.background(weather: nil) == IslandWeatherView.sky(nil))
    }
    // A card's own surface wins in either direction, but never repaints full-bleed artwork.
    precondition(!desktop(.weather, .walnut, .vaporwave).themed && desktop(.weather, .vaporwave, .walnut).themed)
    precondition(desktop(.weather, .walnut, .aqua).craft == .aqua && desktop(.weather, .aqua, .walnut).craft == nil)
    precondition(desktop(.weather, .aqua, .walnut).cardTheme == .walnut && desktop(.weather, nil, .honey).scheme(system: .dark) == .light)
    precondition(!desktop(.photos, .walnut).themed && !desktop(.photos, .vaporwave, .walnut).themed)
    precondition(desktop(.life, .aqua, .aqua).craft == nil && desktop(.life, .aqua).cardTheme.craft == .aqua)
    precondition(desktop(.weather, nil).opacity(0.5) == 0.5 && desktop(.weather, .walnut).opacity(1) == 1)
    precondition(abs(desktop(.calendar, nil).opacity(0.5) - (CardArtwork.stationery(.calendar) ? 0.925 : 0.5)) < 0.0001)
    for card in [IslandDashboardModule.calculator, .notepad, .news] {
        precondition(CardArtwork.showsDark(card, at: 0.35) && !CardArtwork.showsDark(card, at: 0.5) && !CardArtwork.showsDark(card, at: 1))
    }
    precondition(CardArtwork.showsDark(.notepad, at: 0.45) && !CardArtwork.showsDark(.news, at: 0.45))
    precondition(CardArtwork.fade(0.73, at: 1) == 0.73 && CardArtwork.fade(0.73, at: 0.7) == 0.73 && CardArtwork.fade(0.73, at: 0.5) == 1)
    precondition(abs(desktop(.stackReader, nil).opacity(0.5) - (CardArtwork.keepsPaper(.stackReader) ? 0.925 : 0.5)) < 0.0001)
    // Night has its own sky.
    let night = IslandWeather.Forecast.Current(isDay: 0, time: "", temperature: 0, code: 0)
    precondition(IslandWeatherView.sky(night) != IslandWeatherView.sky(nil))
    precondition(DesktopCardReadings.scheme(for: NSAppearance(named: .darkAqua)!) == .dark)
    let firstTick = Date(timeIntervalSince1970: 100)
    precondition(CardTicks(resting: false).entries(from: firstTick, mode: .normal).prefix(3).map(\.timeIntervalSince1970) == [100, 101, 102])
    precondition(Array(CardTicks(resting: true).entries(from: firstTick, mode: .normal)) == [firstTick])
    precondition(DesktopCardReadings.scheme(for: NSAppearance(named: .aqua)!) == .light)
}

private func testModuleStacks(in fixture: URL) throws {
    let original = CGRect(x: 200, y: 200, width: 400, height: 300)
    let limits = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let minimum = CGSize(width: 224, height: 200)
    for corner in ModuleCorner.allCases {
        let delta = CGPoint(x: corner.left ? -50 : 50, y: corner.top ? 40 : -40)
        let grown = corner.resized(original, delta: delta, minimum: minimum, within: limits)
        precondition(grown.size == CGSize(width: 450, height: 340))
        precondition(corner.left ? grown.maxX == original.maxX : grown.minX == original.minX)
        precondition(corner.top ? grown.minY == original.minY : grown.maxY == original.maxY)
        let small = corner.resized(original, delta: CGPoint(x: -delta.x * 10, y: -delta.y * 10),
                                   minimum: minimum, within: limits)
        precondition(small.size == minimum)
    }

    let frame = CGRect(x: 50, y: 30, width: 340, height: 215)
    let studio = DesktopModule(name: "Studio", frame: frame, color: 0, positionLocked: true)
    let reference = DesktopModule(name: "Reference", frame: frame.offsetBy(dx: 300, dy: 30), color: 1)
    let archive = DesktopModule(name: "Archive", frame: frame.offsetBy(dx: 300, dy: -40), color: 2)
    var cards = ModuleCardSidebar()
    cards.insert(.battery)
    cards.insert(.weather)
    cards.insert(.battery)
    precondition(cards.showsCards && cards.cards == [.battery, .weather])
    cards.move(.weather, by: -1)
    cards.move(.weather, by: -1)
    var withCards = studio
    withCards.cardSidebar = cards
    let cardBackup = LayoutBackup(modules: [withCards], home: fixture, desktop: fixture)
    let restoredCards = try JSONDecoder().decode(LayoutBackup.self, from: JSONEncoder().encode(cardBackup))
    precondition(restoredCards.modules.first?.cardSidebar?.cards == [.weather, .battery])
    precondition(restoredCards.modules.first?.cardSidebar?.showsCards == true)
    cards.toggleDouble(.battery)
    cards.toggleDouble(.life)
    precondition(cards.doubled == [.battery])
    let restoredDouble = try JSONDecoder().decode(ModuleCardSidebar.self, from: JSONEncoder().encode(cards))
    precondition(restoredDouble == cards)
    cards.move(.battery, by: -1)
    cards.insert(.battery, at: 2)
    precondition(cards.doubled == [.battery])
    cards.remove(.battery)
    precondition(cards.cards == [.weather] && cards.doubled.isEmpty)
    cards.insert(.battery)
    precondition(cards.doubled.isEmpty)
    var allCards = ModuleCardSidebar()
    for card in IslandDashboardModule.available { allCards.insert(card) }
    let encodedCards = try JSONEncoder().encode(allCards)
    let decodedCards = try JSONDecoder().decode(ModuleCardSidebar.self, from: encodedCards)
    precondition(decodedCards.cards == IslandDashboardModule.available)
    cards.insert(.wordClues)
    precondition(cards.cards == [.weather, .battery])
    var ordered = ModuleCardSidebar()
    ordered.insert(.battery, at: 5)
    ordered.insert(.weather, at: 0)
    ordered.insert(.life, at: 1)
    precondition(ordered.cards == [.weather, .life, .battery])
    ordered.insert(.weather, at: 3)
    precondition(ordered.cards == [.life, .battery, .weather])
    ordered.insert(.weather, at: 1)
    precondition(ordered.cards == [.life, .weather, .battery])
    ordered.insert(.weather, at: 2)
    ordered.insert(.weather)
    precondition(ordered.cards == [.life, .weather, .battery])
    let column: [CardDropGap.Slot] = (0..<3).map { ($0, CGRect(x: 0, y: CGFloat($0) * 158, width: 224, height: 152)) }
    precondition(CardDropGap(at: CGPoint(x: 200, y: 10), among: column)?.index == 0)
    precondition(CardDropGap(at: CGPoint(x: 10, y: 140), among: column)?.index == 1)
    precondition(CardDropGap(at: CGPoint(x: 10, y: 900), among: column)?.index == 3)
    precondition(CardDropGap(at: CGPoint(x: 10, y: 170), among: Array(column[1...]))?.index == 1)
    let rows: [CardDropGap.Slot] = (0..<3).map {
        ($0, CGRect(x: CGFloat($0 % 2) * 232, y: CGFloat($0 / 2) * 160, width: 224, height: 152))
    }
    precondition(CardDropGap(at: CGPoint(x: 20, y: 80), among: rows)?.index == 0)
    precondition(CardDropGap(at: CGPoint(x: 240, y: 80), among: rows)?.index == 1)
    precondition(CardDropGap(at: CGPoint(x: 440, y: 80), among: rows)?.index == 2)
    precondition(CardDropGap(at: CGPoint(x: 440, y: 240), among: rows)?.index == 3)
    precondition(CardDropGap(at: CGPoint(x: 20, y: 600), among: rows)?.index == 3)
    precondition(CardDropGap(at: .zero, among: []) == nil)
    // Beside a double-size card, the marker goes with the card under the pointer.
    let mixed: [CardDropGap.Slot] = [(0, CGRect(x: 0, y: 0, width: 456, height: 312)), (1, CGRect(x: 464, y: 0, width: 224, height: 152)),
                                     (2, CGRect(x: 464, y: 160, width: 224, height: 152))]
    precondition(CardDropGap(at: CGPoint(x: 500, y: 240), among: mixed)?.index == 2)
    precondition(CardDropGap(at: CGPoint(x: 670, y: 240), among: mixed)?.index == 3)
    precondition(CardDropGap(at: CGPoint(x: 500, y: 80), among: mixed)?.marker.height == 152)
    precondition(CardDropGap(at: CGPoint(x: 20, y: 240), among: mixed)?.index == 0)
    let staleCards = Data(#"{"cards":["Weather","Unknown Future Card","Weather","Word Clues","Pixel Garden","Battery"],"showsCards":true}"#.utf8)
    let recoveredCards = try JSONDecoder().decode(ModuleCardSidebar.self, from: staleCards)
    precondition(recoveredCards.cards == [.weather, .battery] && recoveredCards.showsCards)
    let staleDouble = Data(#"{"cards":["Weather"],"doubled":["Battery","Weather","Unknown Future Card"]}"#.utf8)
    let recoveredDouble = try JSONDecoder().decode(ModuleCardSidebar.self, from: staleDouble)
    precondition(recoveredDouble.doubled == [.weather])
    let legacySidebar = try JSONDecoder().decode(ModuleCardSidebar.self, from: Data("{}".utf8))
    precondition(legacySidebar.cards.isEmpty && !legacySidebar.showsCards)
    precondition(ModuleCardSidebar.displayWidth(in: 204) == 204)
    precondition(ModuleCardSidebar.displayWidth(in: 425) == IslandWidth.medium.card)
    precondition(ModuleCardSidebar.displayWidth(in: 0) == 0)
    precondition(ModuleScratchpad().width == IslandWidth.medium.card)
    for (width, expected) in [(CGFloat(226), CGFloat(224)), (216, 224), (232, 224), (215, 215), (233, 233)] {
        precondition(ScratchpadDivider.snapped(width, to: 224) == expected)
    }

    // Full screen picks the arrangement with the largest cards, and scrolls rather than shrinking them.
    let laptop = CGSize(width: 1420, height: 846)
    precondition(CardFit.grid(4, in: laptop, inset: 5).columns == 2 && CardFit.grid(3, in: laptop, inset: 5).columns == 2)
    precondition(CardFit.grid(1, in: laptop, inset: 5) == CardFit(columns: 1, scale: CardFit.largest))
    for count in 1...31 {
        for size in [laptop, CGSize(width: 2540, height: 1386), CGSize(width: 1060, height: 1866)] {
            let fit = CardFit.grid(count, in: size, inset: 5)
            precondition((1...CardFit.largest).contains(fit.scale))
            let width = CGFloat(fit.columns) * (CardFit.card.width * fit.scale + CardFit.spacing) - CardFit.spacing
            precondition(width <= size.width + 0.5)
        }
    }
    precondition(CardFit.grid(200, in: laptop, inset: 5).scale == 1)
    // At a module's own size too. The width sets the scale, then the height, then cards scroll with room beside them.
    precondition(CardFit.grid(2, in: CGSize(width: 336, height: 900), inset: 5) == CardFit(columns: 1, scale: 1.5))
    precondition(CardFit.grid(2, in: CGSize(width: 900, height: 220), inset: 5) == CardFit(columns: 2, scale: 1.5))
    precondition(CardFit.grid(3, in: CGSize(width: 388, height: 300), inset: 5) == CardFit(columns: 1, scale: 1))
    precondition(CardFit.grid(3, in: CGSize(width: 168, height: 300), inset: 5) == CardFit(columns: 1, scale: 0.75))
    precondition(CardFit.grid(2, in: CGSize(width: 1400, height: 90), inset: 5) == CardFit(columns: 2, scale: 1))
    precondition(CardFit.grid(3, in: .zero, inset: 5).scale > 0)
    // Larger text raises the size that cards scroll at, but not past the module's width.
    precondition(CardFit.grid(200, in: laptop, inset: 5, usual: 1.15).scale == 1.15)
    precondition(CardFit.grid(3, in: CGSize(width: 388, height: 300), inset: 5, usual: 1.15) == CardFit(columns: 1, scale: 1.15))
    precondition(CardFit.grid(3, in: CGSize(width: 168, height: 300), inset: 5, usual: 1.15) == CardFit(columns: 1, scale: 0.75))
    // A double-size card and two others fill three columns and two rows.
    precondition(CardFit.grid(spans: [2, 1, 1], in: laptop, inset: 5).columns == 3)
    let around = CardGrid.places([1, 2, 1, 1], columns: 3)
    precondition(around.map(\.column) == [0, 1, 0, 0] && around.map(\.row) == [0, 0, 1, 2])
    precondition(CardGrid.places([2, 1], columns: 1).map(\.row) == [0, 1])
    // A card alone in a module follows the tighter dimension, so spare width or height never stretches it.
    precondition(CardFit.single(in: laptop, inset: 5) == CardFit.grid(1, in: laptop, inset: 5))
    precondition(CardFit.single(in: CGSize(width: 224, height: 150), inset: 5).scale == 1)
    precondition(CardFit.single(in: CGSize(width: 900, height: 290), inset: 5).scale == 2)
    precondition(CardFit.single(in: CGSize(width: 448, height: 900), inset: 5).scale == 2)
    precondition(CardFit.single(in: CGSize(width: 900, height: 80), inset: 5).scale == 0.5)
    precondition(CardFit.single(in: .zero, inset: 5).scale > 0)
    precondition(ModuleIconSize.standard.enlarged(for: 900).percentage == 140)
    precondition(ModuleIconSize(160).enlarged(for: 1440).percentage == ModuleIconSize.largest)
    precondition(CardFit.column(in: CGSize(width: 448, height: 500)) == CardFit(columns: 1, scale: 2))
    precondition(CardFit.column(in: CGSize(width: 168, height: 500)).scale == 0.75)
    let display = CGRect(x: -1512, y: 0, width: 1512, height: 982)
    let belowMenu = CGRect(x: -1512, y: 60, width: 1512, height: 884)
    MainActor.assumeIsolated {
        precondition(ModulePanelController.fullScreenArea(screen: display, visible: belowMenu, cameraInset: 0) == display)
        let belowCamera = ModulePanelController.fullScreenArea(screen: display, visible: belowMenu, cameraInset: 32)
        precondition(belowCamera == CGRect(x: -1512, y: 0, width: 1512, height: 944))
        // The menu bar still shows its own clock there.
        precondition(!ModulePanelController.showsClock(screen: display, area: belowCamera))
        precondition(ModulePanelController.showsClock(screen: display, area: display))
        testFullScreenClock()
        precondition(ModulePanelController.cameraStrip(screen: display, visible: belowMenu, cameraInset: 32) == 0)
        precondition(ModulePanelController.cameraStrip(screen: display, visible: display, cameraInset: 0) == 0)
        // With the menu bar hidden the background reaches the top and the content stays below the camera.
        // The visible area may stop at the camera or run past it.
        for top: CGFloat in [950, 982] {
            let visible = CGRect(x: -1512, y: 0, width: 1512, height: top)
            precondition(ModulePanelController.fullScreenArea(screen: display, visible: visible, cameraInset: 32) == display)
            precondition(ModulePanelController.cameraStrip(screen: display, visible: visible, cameraInset: 32) == 32)
        }
    }

    // Card-only modules are ordinary desktop panels for layout and stack
    // purposes; file moves and searches must never treat them as destinations.
    var cardPanel = DesktopModule.cardPanel(name: "Weather station", frame: frame, color: 1, initialCard: .weather)
    precondition(cardPanel.isCardOnly && !cardPanel.acceptsFileContent && studio.acceptsFileContent)
    precondition(cardPanel.kind == nil && cardPanel.cardSidebar?.cards == [.weather])
    precondition(cardPanel.scratchpad?.isOpen == true && cardPanel.cardSidebar?.showsCards == true)
    cardPanel.cardSidebar?.insert(.worldClock)
    cardPanel.add([fixture.appendingPathComponent("not-a-card.txt")])
    precondition(cardPanel.files.isEmpty)
    let cardPanelLayout = try JSONDecoder().decode(LayoutBackup.self, from: JSONEncoder().encode(
        LayoutBackup(modules: [studio, cardPanel], home: fixture, desktop: fixture)))
    precondition(cardPanelLayout.modules[0].cardOnly == nil && !cardPanelLayout.modules[0].isCardOnly)
    precondition(cardPanelLayout.modules[1].isCardOnly && cardPanelLayout.modules[1].cardSidebar?.cards == [.weather, .worldClock])
    var cardStack = [studio, cardPanel]
    precondition(ModuleStacks.attach(cardPanel.id, to: studio.id, in: &cardStack))
    precondition(cardStack[1].isCardOnly && cardStack[1].stack?.selected == true)
    precondition(ModuleStacks.detach(cardPanel.id, in: &cardStack))
    precondition(cardStack.allSatisfy { $0.stack == nil } && cardStack[1].isCardOnly)
    let emptyCardPanel = DesktopModule.cardPanel(name: "Blank", frame: frame, color: 0)
    precondition(emptyCardPanel.isCardOnly && emptyCardPanel.cardSidebar?.cards.isEmpty == true)
    MainActor.assumeIsolated { testCardPicker() }

    var sorted = studio
    precondition(sorted.usesFreePlacementLayout)
    sorted.sortColumn = "Kind"
    precondition(sorted.usesFreePlacement && !sorted.usesFreePlacementLayout)
    sorted.sortColumn = nil
    precondition(sorted.usesFreePlacementLayout)
    // One menu item turns free placement on from a list or a sort, and off again to the grid.
    var placed = studio
    placed.usesListView = true
    precondition(!placed.placesIconsFreely)
    placed.toggleFreePlacement()
    precondition(placed.placesIconsFreely && placed.usesListView == false)
    placed.sortColumn = "Kind"
    placed.descending = true
    precondition(!placed.placesIconsFreely)
    placed.toggleFreePlacement()
    precondition(placed.placesIconsFreely && placed.sortColumn == nil && placed.descending == nil)
    placed.toggleFreePlacement()
    precondition(!placed.placesIconsFreely && placed.freePlacement == false && placed.usesListView == false)

    var modules = [studio, reference, archive]
    precondition(ModuleStacks.attach(reference.id, to: studio.id, in: &modules))
    precondition(ModuleStacks.attach(archive.id, to: reference.id, in: &modules))
    precondition(!ModuleStacks.attach(reference.id, to: archive.id, in: &modules))
    let stack = modules[2].stack!
    precondition(stack.frame.height == frame.height + ModuleStacks.tabHeight && stack.locked && stack.selected)
    precondition(ModuleStacks.adjacent(to: archive.id, offset: 1, in: modules) == studio.id)
    precondition(ModuleStacks.select(reference.id, in: &modules))
    precondition(ModuleStacks.move(archive.id, to: 0, in: &modules))
    precondition(!ModuleStacks.move(studio.id, to: 3, in: &modules))
    let backup = LayoutBackup(modules: modules, home: fixture, desktop: fixture.appendingPathComponent("Desktop"))
    let decoded = try JSONDecoder().decode(LayoutBackup.self, from: JSONEncoder().encode(backup))
    var restored = try decoded.restored(home: fixture, desktop: fixture.appendingPathComponent("Desktop"))
    ModuleStacks.normalize(&restored)
    precondition(ModuleStacks.members(stack.id, in: restored).map { restored[$0].id } == [archive.id, studio.id, reference.id])
    precondition(restored.filter { $0.stack?.selected == true }.map(\.id) == [reference.id])
    precondition(ModuleStacks.detach(reference.id, in: &restored) && restored[1].frame == reference.frame)
    precondition(ModuleStacks.detach(archive.id, in: &restored) && restored[2].frame == archive.frame)
    precondition(restored.allSatisfy { $0.stack == nil } && restored[0].frame == studio.frame)
}
@MainActor
private func testRecentlyRemoved(in fixture: URL) throws {
    let file = fixture.appendingPathComponent("removed/recently-removed.json")
    let frame = CGRect(x: 40, y: 60, width: 300, height: 220)
    var studio = DesktopModule(name: "Studio", frame: frame, color: 0)
    var note = ScratchpadNote()
    note.text = "Paint colors\nHall: Harbor Grey"
    studio.scratchpad = ModuleScratchpad(isOpen: true, note: note)
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let list = RecentlyRemoved(file: file)
    let first = RemovedItem(removed: start, module: studio)
    list.add(first)
    list.add(RemovedItem(removed: start, moduleNote: .init(note: note, owner: studio.id, ownerName: "Studio")))
    list.add(RemovedItem(removed: start, islandNote: .init(text: "Call the framer", bold: true)))
    let reopened = RecentlyRemoved(file: file)
    precondition(reopened.items.map(\.title) == ["Call the framer", "Paint colors", "Studio"])
    precondition(reopened.items[0].detail.hasPrefix("Island note, deleted "))
    precondition(reopened.items[1].detail.hasPrefix("Note from Studio, deleted "))
    precondition(reopened.items[2].detail.hasPrefix("Module, removed "))
    precondition(reopened.take(first.id)?.module?.scratchpad?.note.text == note.text && reopened.take(first.id) == nil)
    for hour in 1...12 {
        reopened.add(RemovedItem(removed: start.addingTimeInterval(Double(hour) * 3600), islandNote: .init(text: "Note \(hour)", bold: false)))
    }
    precondition(reopened.items.count == RecentlyRemoved.limit && reopened.items[0].title == "Note 12")
    reopened.prune(at: start.addingTimeInterval(RecentlyRemoved.lifetime + 5 * 3600 + 1))
    precondition(RecentlyRemoved(file: file).items.map(\.title) == (6...12).reversed().map { "Note \($0)" })
    reopened.clear()
    precondition(!FileManager.default.fileExists(atPath: file.path) && RecentlyRemoved(file: file).items.isEmpty)

    // A tab goes back between the others, and a dissolved pair becomes a stack again.
    let reference = DesktopModule(name: "Reference", frame: frame, color: 1)
    let archive = DesktopModule(name: "Archive", frame: frame, color: 2)
    for others in [[studio, archive], [studio]] {
        var modules = [others[0], reference] + others.dropFirst()
        for guest in modules.dropFirst() { precondition(ModuleStacks.attach(guest.id, to: studio.id, in: &modules)) }
        let order = ModuleStacks.members(modules[0].stack!.id, in: modules).map { modules[$0].id }
        let removed = modules.remove(at: 1)
        ModuleStacks.normalize(&modules)
        ModuleStacks.bringBack(removed, stackmates: others.map(\.id), in: &modules)
        let stack = modules.last!.stack!
        precondition(stack.selected && ModuleStacks.members(stack.id, in: modules).map { modules[$0].id } == order)
        precondition(stack.frame == removed.stack!.frame)
    }
    var alone = [archive]
    var loose = reference
    loose.stack = ModuleStackMembership(id: UUID(), order: 1, selected: true, frame: frame, locked: false)
    ModuleStacks.bringBack(loose, stackmates: [studio.id], in: &alone)
    precondition(alone.count == 2 && alone[1].stack == nil && alone[1].frame == frame && alone[0].stack == nil)

    let domain = "local.desktopmodules.selftest." + UUID().uuidString
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    IslandNotes.bringBack(.init(text: "First", bold: false), defaults: defaults)
    precondition(defaults.string(forKey: IslandNotes.key(0)) == "First" && defaults.integer(forKey: "IslandNoteCount") == 1)
    IslandNotes.bringBack(.init(text: "Second", bold: true), defaults: defaults)
    precondition(defaults.string(forKey: IslandNotes.key(1)) == "Second" && defaults.integer(forKey: "IslandNoteCount") == 2)
    precondition(defaults.integer(forKey: "IslandNoteIndex") == 1 && defaults.string(forKey: "IslandNoteStyles") == "[1]")
}

/// Uses preferences of its own, never the app's.
private func testBackupSettings(in fixture: URL) throws {
    let domain = "local.desktopmodules.selftest." + UUID().uuidString
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    let preferences = BackupSettings(defaults: defaults, domain: domain)
    let desktop = fixture.appendingPathComponent("Desktop", isDirectory: true)
    let module = DesktopModule(name: "Studio", frame: CGRect(x: 20, y: 30, width: 300, height: 220), color: 0)
    let workspace = try JSONEncoder().encode(["Editing": [WorkspacePlacement(module)]])
    let station = try JSONEncoder().encode([RadioStation(name: "Test", address: "https://example.com/live.mp3")!])
    let stamp = try JSONEncoder().encode([RubberStamp(name: "Thanks", text: "Thank you")])
    let launch = try JSONEncoder().encode([FileLink(url: desktop.appendingPathComponent("Plan.txt"), captureBookmark: false)])
    let chosen: [String: Any] = ["WorkspaceLayouts": workspace, "WorkspaceApplications": ["com.example.editor": "Editing"],
                                 "RadioStations": station, "RubberStamps": stamp, "ShelfLaunch": launch,
                                 "IslandCardRows": 2, "IslandMotion": false, "IslandOpacity": 0.9,
                                 "HiddenCards": ["Bitcoin"], "IslandNotepadText": "Call the framer",
                                 "StackReaderPath": desktop.appendingPathComponent("Pond.stack").path]
    let passing: [String: Any] = ["NSWindow Frame Main": "1 2 3 4", "IslandWeatherLast": Data([1]),
                                  "IslandBitcoinLast-Day": Data([2]), "PreviewLastUpdateCheck": Date(timeIntervalSince1970: 9)]
    for (key, value) in chosen.merging(passing, uniquingKeysWith: { $1 }) { defaults.set(value, forKey: key) }

    let theme = SavedModuleTheme(name: "Harbor", background: ModuleBackground(), noteColor: nil)
    let backup = LayoutBackup(modules: [module], settings: try preferences.capture(), themes: [theme], home: fixture, desktop: desktop)
    let file = try JSONEncoder().encode(backup)
    let decoded = try JSONDecoder().decode(LayoutBackup.self, from: file)
    let settings: [String: Any] = try decoded.restoredSettings(home: fixture, desktop: desktop)!
    precondition(NSDictionary(dictionary: settings).isEqual(to: chosen))
    precondition(decoded.themes?.map(\.name) == ["Harbor"])

    // Later choices return to the backup's, and what the backup leaves out stays put.
    defaults.set(3, forKey: "IslandCardRows")
    defaults.set("Tomorrow", forKey: "IslandNoteText-1")
    defaults.set("5 6 7 8", forKey: "NSWindow Frame Main")
    defaults.removeObject(forKey: "RadioStations")
    preferences.restore(settings.merging(["NSQuitAlwaysKeepsWindows": true]) { $1 })
    precondition(defaults.integer(forKey: "IslandCardRows") == 2 && defaults.object(forKey: "IslandNoteText-1") == nil)
    precondition(defaults.string(forKey: "NSWindow Frame Main") == "5 6 7 8")
    precondition(defaults.persistentDomain(forName: domain)?["NSQuitAlwaysKeepsWindows"] == nil)
    precondition(RubberStamp.read(defaults.data(forKey: "RubberStamps")!)[0].text == "Thank you")
    precondition(defaults.data(forKey: "RadioStations") == station && defaults.object(forKey: "IslandMotion") as? Bool == false)

    // Another Mac has other folders.
    let newDesktop = fixture.appendingPathComponent("Other Desktop", isDirectory: true)
    let moved: [String: Any] = try decoded.restoredSettings(home: fixture, desktop: newDesktop)!
    precondition(moved["StackReaderPath"] as? String == newDesktop.appendingPathComponent("Pond.stack").path)
    let links = try JSONDecoder().decode([FileLink].self, from: moved["ShelfLaunch"] as! Data)
    precondition(links.first?.path == newDesktop.appendingPathComponent("Plan.txt").path)

    // Backups from 0.20.38 and earlier hold modules only.
    var older = try JSONSerialization.jsonObject(with: file) as! [String: Any]
    older["settings"] = nil
    older["themes"] = nil
    let previous = try JSONDecoder().decode(LayoutBackup.self, from: JSONSerialization.data(withJSONObject: older))
    precondition(try! previous.restored(home: fixture, desktop: desktop).map(\.id) == [module.id])
    precondition(try! previous.restoredSettings() == nil && previous.themes == nil)
    let damaged = LayoutBackup(modules: [module], settings: Data([0, 1, 2]), home: fixture, desktop: desktop)
    precondition((try? damaged.restoredSettings()) == nil)

    let storage = ModuleStorage(file: fixture.appendingPathComponent("backup/layout.json"))
    try storage.save([module])
    try storage.checkpoint(settings: try preferences.capture(), themes: [theme])
    let daily = try FileManager.default.contentsOfDirectory(at: storage.recoveryDirectory, includingPropertiesForKeys: nil)
    let snapshot = try JSONDecoder().decode(LayoutBackup.self, from: Data(contentsOf: daily[0]))
    precondition(try! snapshot.restoredSettings()?["IslandNotepadText"] as? String == "Call the framer" && snapshot.themes?.count == 1)
}

private func testFolderReading(in folder: URL, module: DesktopModule) throws {
    let manager = FileManager.default
    let now = Date()
    // An old date stands in for a folder that hasn't changed lately.
    func settle(_ date: Date) throws { try manager.setAttributes([.modificationDate: date], ofItemAtPath: folder.path) }
    func names(_ reading: FolderReading) -> [String]? { reading.items?.map(\.lastPathComponent) }

    try settle(now.addingTimeInterval(-600))
    let first = FolderReading.read(module, now: now)
    precondition(first.isAvailable && names(first) == ["Notes.txt", "Photos"])
    let notes = first.items![0]
    let quiet = FolderReading.read(module, visible: [notes], since: first.stamp, now: now.addingTimeInterval(2))
    precondition(quiet.items == nil && quiet.isAvailable && quiet.details[notes]?.bytes == 14)

    // A changed date, a changed order and an old reading each call for a full read.
    try settle(now.addingTimeInterval(-500))
    precondition(names(FolderReading.read(module, since: first.stamp, now: now.addingTimeInterval(2))) == ["Notes.txt", "Photos"])
    try settle(now.addingTimeInterval(-600))
    precondition(FolderReading.read(module, since: first.stamp, now: now.addingTimeInterval(2)).items == nil)
    precondition(FolderReading.read(module, since: first.stamp, now: now.addingTimeInterval(60)).items != nil)
    var ordered = module
    ordered.setItemOrder(["Photos", "Notes.txt"], in: "")
    precondition(first.matches(module) && !first.matches(ordered))
    precondition(names(FolderReading.read(ordered, since: first.stamp, now: now.addingTimeInterval(2))) == ["Photos", "Notes.txt"])
    var filtered = module
    filtered.rules = ModuleRules(kind: "Folders")
    precondition(names(FolderReading.read(filtered, now: now)) == ["Photos"])

    // A folder that changed moments ago is read again, because its date may be too coarse to show a second change.
    try settle(now)
    let fresh = FolderReading.read(module, now: now)
    precondition(FolderReading.read(module, since: fresh.stamp, now: now.addingTimeInterval(2)).items != nil)

    let inside = FolderReading.read(module, trail: ["Photos"], now: now)
    precondition(inside.trail == ["Photos"] && names(inside) == ["captions.txt"])
    let fallback = FolderReading.read(module, trail: ["Photos", "Missing"], now: now)
    precondition(fallback.trail == ["Photos"] && names(fallback) == ["captions.txt"])
    var missing = module
    missing.linkedFolder = FileLink(url: folder.appendingPathComponent("Missing"))
    let unavailable = FolderReading.read(missing, now: now)
    precondition(!unavailable.isAvailable && unavailable.items == [] && unavailable.stamp == nil)
}
private func testLinkedFolder(in fixture: URL, storage: ModuleStorage, module: DesktopModule) throws {
    let manager = FileManager.default
    let desktop = fixture.appendingPathComponent("Desktop", isDirectory: true)
    let destination = desktop.appendingPathComponent("Projects", isDirectory: true)
    try manager.createDirectory(at: destination, withIntermediateDirectories: true)

    var linkedModule = module
    linkedModule.linkedFolder = FileLink(url: destination)
    try storage.save([linkedModule])
    let reloaded = try storage.load()![0]
    precondition(reloaded.files.count == module.files.count)
    let folder = try LinkedFolder(url: reloaded.linkedFolder!.url)

    let notes = desktop.appendingPathComponent("Notes.txt")
    let content = Data("Original notes".utf8)
    try content.write(to: notes)
    let moved = try folder.moveHere(notes)
    precondition(moved.path == destination.appendingPathComponent("Notes.txt").path)
    precondition(!manager.fileExists(atPath: notes.path))
    precondition(try! Data(contentsOf: moved) == content)

    let photos = desktop.appendingPathComponent("Photos", isDirectory: true)
    try manager.createDirectory(at: photos, withIntermediateDirectories: false)
    try content.write(to: photos.appendingPathComponent("captions.txt"))
    let movedPhotos = try folder.moveHere(photos)
    precondition(LinkedFolder.browsingChild(named: "Photos", in: destination)?.path == movedPhotos.path)
    precondition(LinkedFolder.browsingChild(named: "..", in: destination) == nil)
    precondition(LinkedFolder.browsingChild(named: "Notes.txt", in: destination) == nil)
    let source = ModuleSearch.Source(moduleID: module.id, module: module.name, folder: destination, shortcuts: [])
    let results = ModuleSearch.find(in: [source], matching: "captions")
    precondition(results.count == 1 && results[0].folderTrail == ["Photos"])
    precondition(results[0].url.lastPathComponent == "captions.txt")
    precondition(ModuleSearch.find(in: [source], matching: "").allSatisfy { $0.folderTrail.isEmpty })
    precondition(ModuleSearch.find(in: [source], matching: "captions", cancelled: { true }).isEmpty)
    let shortcuts = ["A plan.txt", "Plan b.txt", "plan.txt"].map { desktop.appendingPathComponent($0) }
    let ranked = ModuleSearch.find(in: [.init(moduleID: module.id, module: "Work", folder: nil, shortcuts: shortcuts)], matching: "plan")
    precondition(ranked.count == 3 && ranked.last?.url.lastPathComponent == "A plan.txt" && ranked[0].place == "Work")
    precondition(results[0].place == module.name + " › Photos")
    var ordering = linkedModule
    ordering.setItemOrder(["Notes.txt"], in: "")
    ordering.setItemOrder(["captions.txt"], in: "Photos")
    precondition(ordering.itemOrder(in: "") == ["Notes.txt"])
    precondition(ordering.linkedIconKey(name: "Notes.txt", subfolder: "") !=
        ordering.linkedIconKey(name: "Notes.txt", subfolder: "Photos"))
    precondition(!manager.fileExists(atPath: photos.path))
    precondition(manager.fileExists(atPath: movedPhotos.appendingPathComponent("captions.txt").path))
    precondition(try! folder.contents().map(\.lastPathComponent) == ["Notes.txt", "Photos"])

    try testFolderReading(in: destination, module: linkedModule)

    let conflictingContent = Data("Different notes".utf8)
    try conflictingContent.write(to: notes)
    precondition((try? folder.moveHere(notes)) == nil)
    precondition(try! Data(contentsOf: notes) == conflictingContent)
    precondition(try! Data(contentsOf: moved) == content)
    precondition((try? folder.moveHere(destination)) == nil)
    precondition(try! folder.moveHere(moved).path == moved.path)

    let otherFolder = fixture.appendingPathComponent("Downloads", isDirectory: true)
    try manager.createDirectory(at: otherFolder, withIntermediateDirectories: false)
    let video = otherFolder.appendingPathComponent("Demo Clip.mp4")
    try content.write(to: video)
    let movedVideo = try folder.moveHere(video)
    precondition(!manager.fileExists(atPath: video.path))
    precondition(try! Data(contentsOf: movedVideo) == content)

    let link = desktop.appendingPathComponent("Clip shortcut.mp4")
    try manager.createSymbolicLink(at: link, withDestinationURL: movedVideo)
    let movedLink = try folder.moveHere(link)
    precondition(!manager.fileExists(atPath: link.path))
    precondition(try! manager.destinationOfSymbolicLink(atPath: movedLink.path) == movedVideo.path)
    precondition(try! Data(contentsOf: movedVideo) == content)
    let folderDrop = try LinkedFolder.forDrop([destination])
    let desktopFile = desktop.appendingPathComponent("From Desktop.txt")
    try content.write(to: desktopFile)
    let fileDrop = try LinkedFolder.forDrop([desktopFile])
    let multiFileDrop = try LinkedFolder.forDrop([moved, movedVideo])
    let outsideDrop = try LinkedFolder.forDrop([otherFolder])
    precondition(folderDrop.url.path == destination.path)
    precondition(fileDrop.url.path == desktop.path && manager.fileExists(atPath: desktopFile.path))
    precondition(multiFileDrop.url.path == destination.path)
    precondition(outsideDrop.url.path == otherFolder.path)
    precondition((try? LinkedFolder.forDrop([desktopFile, moved])) == nil)
    precondition((try? LinkedFolder.forDrop([desktop.appendingPathComponent("missing")])) == nil)

    var pending = module
    pending.linkOnFirstDrop = true
    try storage.save([pending])
    precondition(try! storage.load()!.first?.linkOnFirstDrop == true)
    precondition(module.linkOnFirstDrop == nil)
    var external = module
    external.linkedFolder = FileLink(url: otherFolder)
    let backup = LayoutBackup(modules: [external], home: fixture, desktop: desktop)
    let imported = try backup.restored(home: fixture, desktop: desktop)
    precondition(imported[0].linkedFolder?.path == otherFolder.path)

    linkedModule.linkedFolder = nil
    try storage.save([linkedModule])
    let unlinked = try storage.load()![0]
    precondition(unlinked.linkedFolder == nil && unlinked.files.count == module.files.count)
    precondition(manager.fileExists(atPath: moved.path))
}

private func testItemControls(in fixture: URL, storage: ModuleStorage, module: DesktopModule) throws {
    let manager = FileManager.default
    let directory = fixture.appendingPathComponent("Item Controls", isDirectory: true)
    try manager.createDirectory(at: directory, withIntermediateDirectories: false)
    let first = directory.appendingPathComponent("First.txt")
    let second = directory.appendingPathComponent("Second.txt")
    try Data("first".utf8).write(to: first)
    try Data("second".utf8).write(to: second)
    precondition((try? FileItemOperations.rename(first, to: second.lastPathComponent)) == nil)
    precondition((try? FileItemOperations.rename(first, to: "../Moved.txt")) == nil)
    let renamed = try FileItemOperations.rename(first, to: "first.txt")
    precondition(try! Data(contentsOf: renamed) == Data("first".utf8))

    var shortcuts = module
    shortcuts.files = [FileLink(url: renamed), FileLink(url: second)]
    precondition(shortcuts.reorderItems(shortcuts.files.map(\.url), from: 0, before: 2) == 1)
    precondition(shortcuts.files.map { $0.url.lastPathComponent } == ["Second.txt", "first.txt"])
    var linked = module
    linked.linkedFolder = FileLink(url: directory)
    precondition(linked.usesListView == nil)
    linked.usesListView = true
    let legacyBackground = try JSONDecoder().decode(ModuleBackground.self, from: Data("{\"transparency\":37}".utf8))
    precondition(legacyBackground.resolvedStyle == .solid && legacyBackground.opacity == 0.63 && legacyBackground.strength == 24)
    linked.background = ModuleBackground(color: ModuleBackground.Color(.systemBlue), transparency: 37,
                                         style: .image, gradientStrength: 78, imageData: Data([1, 2, 3]))
    for sample in BackgroundSample.allCases {
        var sampled = ModuleBackground(transparency: 20, imageData: Data([1, 2, 3]), theme: .walnut)
        sampled.useSample(sample)
        precondition(sampled.resolvedStyle == .image && sampled.color == sample.color && sampled.theme == nil)
        let reloaded = try JSONDecoder().decode(ModuleBackground.self, from: JSONEncoder().encode(sampled))
        precondition(reloaded == sampled && reloaded.sample == sample && reloaded.percentage == 20)
        sampled.removeOwnImage()
        precondition(sampled.imageData == nil && sampled.resolvedStyle == .image && sampled.sample == sample)
        if Bundle.main.bundleURL.pathExtension == "app" {
            precondition(sample.image?.width == 1440 && sample.thumbnail != nil)
        }
    }
    let darkSamples: [BackgroundSample] = [.contours, .silk, .nightSky, .rainyWindow]
    precondition(BackgroundSample.allCases.filter(\.color.prefersLightText) == darkSamples)
    var ownImage = linked.background!
    ownImage.useSample(.silk)
    ownImage.useOwnImage(ownImage.imageData!)
    precondition(ownImage.sample == nil && ownImage.imageData == linked.background?.imageData)
    ownImage.removeOwnImage()
    precondition(ownImage.resolvedStyle == .solid)
    var styled = ModuleBackground(color: ModuleTheme.walnut.color, style: .dots, theme: .walnut)
    let original = styled
    styled.useStyle(.image)
    precondition(styled.sample == BackgroundSample.allCases.first && styled.theme == nil)
    styled.useSample(.dunes)
    styled.useStyle(.dots)
    precondition(styled.color == original.color && styled.theme == .walnut && styled.style == .dots)
    styled.applyTheme(.deepOcean)
    styled.useStyle(.image)
    precondition(styled.sample == .dunes && styled.color == BackgroundSample.dunes.color && styled.theme == nil)
    styled.useOwnImage(Data([1]))
    precondition(styled.theme == .deepOcean && styled.color == ModuleTheme.deepOcean.color && styled.sample == nil)
    let laterSample = try JSONDecoder().decode(ModuleBackground.self, from: Data(#"{"transparency":0,"style":"Image","sampleName":"Later"}"#.utf8))
    precondition(laterSample.sample == nil && laterSample.resolvedStyle == .image)
    linked.scratchpad = ModuleScratchpad(color: ModuleBackground.Color(.systemPurple))
    linked.iconSizePercent = 145
    precondition(linked.reorderItems([renamed, second], from: 1, before: 0) == 0)

    try storage.save([linked, shortcuts])
    let restored = try storage.load()!
    precondition(restored[0].usesListView == true)
    precondition(restored[0].background == linked.background)
    precondition(restored[0].background?.opacity == 0.63)
    precondition(restored[0].scratchpad?.color == linked.scratchpad?.color)
    var themed = linked
    var background = themed.background!
    background.applyTheme(.vaporwave)
    themed.background = background
    try storage.save([themed])
    let savedTheme = try storage.load()!.first!
    precondition(savedTheme.background?.theme == .vaporwave && savedTheme.background?.strength == 100)
    precondition(savedTheme.background?.opacity == 0.63 && savedTheme.background?.imageData == linked.background?.imageData)
    precondition(savedTheme.scratchpad?.color == linked.scratchpad?.color && savedTheme.iconSize == linked.iconSize)
    precondition(restored[1].background == nil)
    precondition(restored[0].iconSize.percentage == 145 && restored[1].iconSize == .standard)
    precondition(ModuleIconSize(1).percentage == 60 && ModuleIconSize(1000).percentage == 160)
    precondition(ModuleIconSize(60).thumbnailSize.width < ModuleIconSize.standard.thumbnailSize.width)
    precondition(ModuleIconSize(160).listRowHeight > ModuleIconSize.standard.listRowHeight)
    let later = directory.appendingPathComponent("Third.txt")
    precondition(restored[0].orderedFolderItems([renamed, second, later]) == [second, renamed, later])
    precondition(restored[1].files.map(\.id) == shortcuts.files.map(\.id))
    // Swift treats these two accents as one name, but some volumes hold both.
    let accents = ["Caf\u{e9}.txt", "Cafe\u{301}.txt"].map { directory.appendingPathComponent($0) }
    precondition(restored[0].orderedFolderItems(accents + [second]) == [second] + accents)
    // A shortcut whose original moved in Finder still goes when a transfer moves that original.
    let transferFolder = directory.appendingPathComponent("Transfer check")
    try FileManager.default.createDirectory(at: transferFolder, withIntermediateDirectories: true)
    let beforeMove = transferFolder.appendingPathComponent("Before.txt")
    let afterMove = transferFolder.appendingPathComponent("After.txt")
    try Data("transfer".utf8).write(to: beforeMove)
    var transferSource = DesktopModule(name: "Transfer", frame: .zero, color: 0)
    transferSource.files = [FileLink(url: beforeMove), FileLink(url: second)]
    try FileManager.default.moveItem(at: beforeMove, to: afterMove)
    let transferPaths = transferSource.shortcutPaths()
    let transferred = try LinkedFolder.sourceLocation(for: afterMove)
    try FileManager.default.removeItem(at: transferFolder)
    precondition(transferSource.files(removing: [transferred], recorded: transferPaths).map(\.id) == [transferSource.files[1].id])

    let targetDesktop = fixture.appendingPathComponent("New Desktop")
    var portable = linked
    portable.positionLocked = true
    portable.scratchpad?.note.text = "Notes from the original computer"
    portable.scratchpad?.note.references = [.init(location: 0, length: 5, file: FileLink(url: renamed))]
    shortcuts.id = UUID()
    let backup = LayoutBackup(modules: [portable, shortcuts], home: fixture, desktop: directory.deletingLastPathComponent())
    let decoded = try JSONDecoder().decode(LayoutBackup.self, from: JSONEncoder().encode(backup))
    let imported = try decoded.restored(home: fixture, desktop: targetDesktop)
    let mappedFolder = targetDesktop.appendingPathComponent(directory.lastPathComponent)
    precondition(imported[0].positionLocked == true && imported[0].frame == portable.frame)
    precondition(imported[0].linkedFolder?.path == mappedFolder.path)
    precondition(imported[0].scratchpad?.note.text == portable.scratchpad?.note.text)
    precondition(imported[0].scratchpad?.note.references.first?.file.path == mappedFolder.appendingPathComponent(renamed.lastPathComponent).path)
    precondition(imported[1].files.first?.path == mappedFolder.appendingPathComponent(second.lastPathComponent).path)
    let duplicate = LayoutBackup(modules: [portable, portable], home: fixture, desktop: directory.deletingLastPathComponent())
    precondition((try? duplicate.restored(home: fixture, desktop: targetDesktop)) == nil)
}

private func testScratchpad(in fixture: URL, storage: ModuleStorage, module: DesktopModule) throws {
    let file = fixture.appendingPathComponent("Scratchpad reference.txt")
    try Data("note reference".utf8).write(to: file)
    let prefix = "🎬 Notes\n☐ "
    let note = NSMutableAttributedString(string: prefix)
    let name = file.lastPathComponent
    note.append(NSAttributedString(string: name, attributes: ScratchpadNote.attributes(for: FileLink(url: file))))
    var owner = module
    owner.freePlacement = true
    owner.setIconPosition(CGPoint(x: 72.5, y: 138), for: "test-icon")
    owner.setIconPosition(CGPoint(x: 900, y: 400), for: "test-icon", fullScreen: true)
    owner.scratchpad = ModuleScratchpad(isOpen: true, width: 249, height: 117, note: ScratchpadNote(note))
    try storage.save([owner])
    let reopenedModule = try storage.load()![0]
    precondition(reopenedModule.freePlacement == true && reopenedModule.iconPositions?["test-icon"] == CGPoint(x: 72.5, y: 138))
    precondition(reopenedModule.iconPosition(for: "test-icon", fullScreen: true) == CGPoint(x: 900, y: 400))
    var renamedIcon = reopenedModule
    renamedIcon.moveIconPositions(from: "test-icon", to: "renamed")
    precondition(renamedIcon.iconPositions == ["renamed": CGPoint(x: 72.5, y: 138)])
    precondition(renamedIcon.fullScreenIconPositions == ["renamed": CGPoint(x: 900, y: 400)])
    renamedIcon.removeIconPositions(for: "renamed")
    precondition(renamedIcon.iconPositions?.isEmpty == true && renamedIcon.fullScreenIconPositions?.isEmpty == true)
    let restored = reopenedModule.scratchpad!
    precondition(restored.isOpen && restored.width == 249 && restored.height == 117)
    precondition(restored.note.text == prefix + name)
    precondition(restored.note.references.count == 1)
    let reference = restored.note.references[0]
    precondition(reference.location == (prefix as NSString).length)
    precondition(reference.length == (name as NSString).length)
    precondition(reference.file.url.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path)
    let reopened = ScratchpadNote(restored.note.attributedText(using: [:]))
    precondition(reopened.text == restored.note.text && reopened.references.first?.file.url.resolvingSymlinksInPath().path == file.resolvingSymlinksInPath().path)
}

private func testMoveUndo(in fixture: URL) throws {
    let manager = FileManager.default
    let original = fixture.appendingPathComponent("Undo Original", isDirectory: true)
    let destination = fixture.appendingPathComponent("Undo Target", isDirectory: true)
    try manager.createDirectory(at: original, withIntermediateDirectories: false)
    try manager.createDirectory(at: destination, withIntermediateDirectories: false)
    let source = original.appendingPathComponent("Plan.txt")
    let moved = destination.appendingPathComponent("Plan.txt")
    let contents = Data("original plan".utf8)
    try contents.write(to: source)
    try FileItemOperations.move(source, to: moved)
    let receipt = FileMoveReceipt(source: source, destination: moved)!
    let replacement = Data("replacement".utf8)
    try replacement.write(to: source)
    precondition((try? receipt.restore()) == nil)
    precondition(try! Data(contentsOf: source) == replacement)
    precondition(try! Data(contentsOf: moved) == contents)
    try manager.removeItem(at: source)
    try receipt.restore()
    precondition(try! Data(contentsOf: source) == contents)
    precondition(!manager.fileExists(atPath: moved.path))

    try FileItemOperations.move(source, to: moved)
    let changed = FileMoveReceipt(source: source, destination: moved)!
    try manager.moveItem(at: moved, to: destination.appendingPathComponent("Renamed.txt"))
    try replacement.write(to: moved)
    precondition((try? changed.restore()) == nil)
    precondition(!manager.fileExists(atPath: source.path))
    precondition(try! Data(contentsOf: moved) == replacement)
}

@MainActor
private func testStudioFeatures(in folder:URL,file:URL) throws {
    let projected = Data(#"[{"medianFee":0.17},{"medianFee":0.16}]"#.utf8)
    let blockID = String(repeating: "a", count: 64)
    let mined = Data(#"[{"height":980165,"id":"\#(blockID)","timestamp":1000}]"#.utf8)
    let fees = Data(#"{"hourFee":1,"halfHourFee":2,"fastestFee":4}"#.utf8)
    let snapshot = try MempoolSnapshot(projected: projected, blocks: mined, recommended: fees)
    precondition(snapshot.projectedRate(0) != snapshot.projectedRate(1))
    precondition(snapshot.projectedRate(2) == "—")
    precondition(snapshot.age(at: Date(timeIntervalSince1970: 1240)) == "4m ago")
    let newer = Data(#"[{"height":980166,"id":"\#(blockID)","timestamp":1240}]"#.utf8)
    let nextBlock = try MempoolSnapshot(projected: projected, blocks: newer, recommended: fees)
    precondition(!snapshot.isNewBlock(after: nil) && !snapshot.isNewBlock(after: snapshot))
    precondition(nextBlock.isNewBlock(after: snapshot) && !snapshot.isNewBlock(after: nextBlock))
    precondition(IslandRestContent.example(.mempool).summary.contains("5 satoshis"))
    precondition(snapshot.block.id == blockID && snapshot.fees.fastestFee == 4)
    precondition((try? MempoolSnapshot(projected: projected, blocks: Data("[]".utf8), recommended: fees)) == nil)
    precondition(IslandDashboardModule.restored(from: ["mempool.space"]) == [.mempool])
    // Pixel Garden was removed. Saved orders that name it keep their other cards.
    precondition(IslandDashboardModule.restored(from: ["News", "Pixel Garden", "Battery"]) == [.news, .battery])
    precondition(IslandRestStyle(rawValue: "Pixel Garden") == nil)

    precondition(IslandWidth.medium.compact == 210 && IslandWidth.medium.grid == 692)
    for width in IslandWidth.allCases {
        let delta = CGSize(width: (width.card + IslandDashboardModule.cardSpacing) * 0.51, height: 0)
        precondition(CardLayout.destination([.internet, .battery], from: 0, delta: delta, wide: [], cardWidth: width.card) == 1)
    }
    let initialTraffic = ["en0": InterfaceTraffic(received: UInt32.max - 99, sent: 50)]
    let nextTraffic = ["en0": InterfaceTraffic(received: 100, sent: 70), "en1": InterfaceTraffic(received: 5000, sent: 90)]
    precondition(InterfaceTraffic.rate(from: initialTraffic, to: nextTraffic, seconds: 8) == nil)
    precondition(InterfaceTraffic.rate(from: nextTraffic, to: ["en0": nextTraffic["en0"]!],
                                       seconds: 2)?.down == 0)
    let speed = InterfaceTraffic.rate(from: initialTraffic, to: nextTraffic, seconds: 2)
    precondition(speed?.down == 100 && speed?.up == 10)
    precondition(InterfaceTraffic.rate(from: [:], to: nextTraffic, seconds: 1) == nil)
    precondition(InterfaceTraffic.rate(from: ["en0": InterfaceTraffic(received: 5000, sent: 100)],
                                        to: nextTraffic, seconds: 1)?.down == 0)
    precondition(TrafficRate.display(1_200_000).unit == "MB/s")
    var oscillator = LifeBoard(columns: 34)
    oscillator.live = [33, 0, 1]
    oscillator.advance()
    precondition(oscillator.live == [374, 0, 34])
    oscillator.advance()
    precondition(oscillator.live == [33, 0, 1])
    precondition(oscillator.resized(74).resized(34) == oscillator)
    let life = LifeSession()
    life.load(.glider)
    let seed = life.board
    for _ in 0..<4 { life.step() }
    precondition(life.board.live == Set(seed.live.map { $0 + 35 }))
    life.reset()
    precondition(life.board == seed && life.generation == 0)
    life.load(.empty)
    precondition(life.board.live.isEmpty)
    let domain = "DesktopModules.CardTest." + UUID().uuidString
    let preferences = UserDefaults(suiteName: domain)!
    defer { preferences.removePersistentDomain(forName: domain) }
    precondition(IslandDisplayMode.saved(in: preferences) == .automatic)
    for enabled in [false, true] {
        preferences.set(enabled, forKey: "IslandUsesNotch")
        precondition(IslandDisplayMode.saved(in: preferences) == (enabled ? .notch : .island))
    }
    preferences.set("Automatic", forKey: IslandDisplayMode.key)
    let auto = IslandDisplayMode.saved(in: preferences)
    let display = CGRect(x: -1512, y: 240, width: 1512, height: 982)
    let leftArea = CGRect(x: -1512, y: 1185, width: 661, height: 37)
    let rightArea = CGRect(x: -661, y: 1185, width: 661, height: 37)
    let measured = IslandDisplay.measuredCameraWidth(left: leftArea, right: rightArea, screenWidth: 1512)
    precondition(measured == 190)
    precondition(IslandDisplay.measuredCameraWidth(left: nil, right: rightArea, screenWidth: 1512) == nil)
    precondition(IslandDisplay.measuredCameraWidth(left: rightArea, right: leftArea, screenWidth: 1512) == nil)
    let fixed = IslandDisplay(safeTop: 37, menuHeight: 38, builtIn: true, model: "Mac17,7", measuredCameraWidth: measured)
    precondition(auto.usesNotch(on: fixed) && !IslandDisplayMode.island.usesNotch(on: fixed))
    precondition(fixed.cameraHousingWidth == 190)
    let fallback = IslandDisplay(safeTop: 37, menuHeight: 38, builtIn: true, model: "Mac17,7")
    precondition(fallback.cameraHousingWidth > 190 && fallback.cameraHousingWidth < 200)
    for width in IslandWidth.allCases {
        let compact = IslandPlacement.compactWidth(preferred: width, content: width.compact, cameraWidth: 190, notch: true)
        let island = IslandPlacement.compactWidth(preferred: width, content: width.compact, cameraWidth: 190, notch: false)
        precondition(compact - 190 >= 2 * (IslandPlacement.compactNotchShoulderWidth + 20))
        precondition(compact > island && island >= width.compact)
        precondition(IslandPlacement.compactWidth(preferred: width, content: width.compact + 88,
            cameraWidth: 190, notch: true) >= compact + 88)
        precondition(IslandPlacement.compactWidth(preferred: width, content: width.compact,
            cameraWidth: 0, notch: true) == width.compact)
    }
    for model in ["Mac17,10", "Mac17,11", "Mac17,12", "Mac17,13"] {
        let external = IslandDisplay(safeTop: 0, menuHeight: 24, builtIn: false, model: model)
        precondition(!auto.usesNotch(on: external) && external.clearance == 0 && !external.systemIsland)
        precondition(IslandDisplayMode.notch.usesNotch(on: external))
        for top: CGFloat in [0, 32, 48] {
            let native = IslandDisplay(safeTop: top, menuHeight: 0, builtIn: true, model: model)
            precondition(!auto.usesNotch(on: native) && native.clearance >= max(40, top))
            precondition(native.cameraHousingWidth == 0)
            let panel = IslandPlacement.frame(for: CGSize(width: 210, height: 40), in: display,
                                              scale: 2, cameraInset: native.clearance)
            precondition(panel.maxY < display.maxY - native.clearance)
        }
    }
    preferences.set("Tray", forKey: "IslandLastTab")
    precondition(IslandPage.preferred(in: preferences) == .status)
    preferences.set(true, forKey: "IslandRememberTab")
    precondition(IslandPage.preferred(in: preferences) == .tray)
    preferences.set("Focus", forKey: "IslandLastTab")
    precondition(IslandPage.preferred(in: preferences) == .status)
    let silver = ModuleTheme.macOSDark.accent.usingColorSpace(.sRGB)!
    precondition(abs(silver.blueComponent - silver.redComponent) < 0.05)
    let sizing = IslandModuleState()
    let base = sizing.compactWidth(track: nil, notice: nil)
    let longNotice = LiveNotice(icon: "calendar", text: String(repeating: "Test", count: 60))
    precondition(sizing.compactWidth(track: nil, notice: longNotice) == base + 88)
    sizing.start(minutes: 10, at: Date(timeIntervalSince1970: 100))
    let timerWidth = sizing.compactWidth(track: nil, notice: nil)
    sizing.tick(at: Date(timeIntervalSince1970: 101))
    precondition(sizing.compactWidth(track: nil, notice: nil) == timerWidth)
    precondition(IslandWidth.saved(.collapsed, in: preferences) == .medium)
    precondition(IslandWidth.saved(.expanded, in: preferences) == .medium)
    preferences.set("Large", forKey: "IslandWidth")
    precondition(IslandWidth.saved(.collapsed, in: preferences) == .large)
    preferences.set("Small", forKey: IslandWidth.Mode.collapsed.rawValue)
    precondition(IslandWidth.saved(.expanded, in: preferences) == .large)
    for collapsed in IslandWidth.allCases {
        preferences.set(collapsed.rawValue, forKey: IslandWidth.Mode.collapsed.rawValue)
        for expanded in IslandWidth.allCases {
            preferences.set(expanded.rawValue, forKey: IslandWidth.Mode.expanded.rawValue)
            precondition(IslandWidth.saved(.collapsed, in: preferences) == collapsed)
            precondition(IslandWidth.saved(.expanded, in: preferences) == expanded)
        }
    }
    for wide in [false,true] {
        var board = BlockBoard(wide:wide)
        let width = board.columns
        precondition(width == (wide ? 30 : 20))
        let original = board.shape
        var blocked = board
        blocked.tiles[2 * width + board.x + 1] = .beam
        blocked.rotate()
        precondition(blocked.shape == original && blocked.x == board.x)
        var wall = board
        wall.rotate()
        wall.aim(at: width)
        wall.rotate()
        precondition(wall.x == width - 3 && wall.fits(wall.shape, wall.x, wall.y))
        for _ in 0..<4 { board.rotate() }
        precondition(board.shape == original)
        board.aim(at:0)
        precondition(board.x == 0)
        board.advance(drop:true)
        precondition(board.tiles.compactMap { $0 }.count == 5)
        board.aim(at:width)
        precondition(board.fits(board.shape,board.x,board.y))
        for _ in 0..<60 { board.advance(drop:true) }
        precondition(board.over)
        var strips = BlockBoard(wide:wide)
        let floor = (BlockBoard.height-1)*width
        for x in 0..<20 { strips.tiles[floor+x] = .hook }
        strips.tiles[floor-width+2] = .step
        if wide { strips.tiles[floor+20] = .cross }
        strips.clearStrips()
        precondition(strips.lines == 2 && strips.score == 400 && strips.tiles[floor+2] == .step)
        if wide { precondition(strips.tiles[floor+20] == .cross) }
    }
    let blockGame = BlockSession(defaults:preferences)
    precondition(!blockGame.handle(123,repeating:false))
    blockGame.play(wide:false)
    let initialX = blockGame.board.x
    precondition(blockGame.handle(124,repeating:false) && blockGame.board.x == initialX+1)
    precondition(blockGame.handle(49,repeating:false) && blockGame.best > 0)
    precondition(BlockSession(defaults:preferences).best == blockGame.best)
    preferences.set(blockGame.best + 10_000, forKey: "BlockfallBest")
    precondition(blockGame.handle(49,repeating:false))
    precondition(preferences.integer(forKey: "BlockfallBest") == blockGame.best)
    precondition(blockGame.handle(35,repeating:false) && !blockGame.running && !blockGame.handle(123,repeating:false))
    checkSweets(preferences)
    checkSoundCards(preferences)
    try checkDeskCards(preferences)
    checkQRMaker(preferences)
    checkBrowser(preferences)
    checkWhitePaper()
    checkGita(preferences)
    checkGames(preferences)
    checkBeatBox(preferences)
    checkRetroGames(preferences)
    try checkPictureCards(preferences, in: folder)
    try checkDrawingCards(preferences, in: folder)
    checkSmallTools(preferences)
    checkPuzzles(preferences)
    checkSky(preferences)
    checkStepSounds(preferences)
    checkPeaksAndGlass(preferences)
    checkArtGallery(preferences)
    checkTypewriter(preferences)
    checkFidgets(preferences)
    checkFidgetMotion()
    checkStackActions()
    try checkStackReader(preferences, in: folder)
    let cards=IslandDashboardModule.available
    preferences.set(cards.map(\.rawValue), forKey: IslandDashboardModule.preference)
    preferences.set(["Habit Tracker"], forKey: "HiddenCards")
    IslandOptions.hide(.life, in: preferences)
    precondition(!IslandOptions.visibleCards(in: preferences).contains(.life))
    precondition(preferences.stringArray(forKey: "HiddenCards") == ["Habit Tracker", "Game of Life"])
    preferences.set([], forKey: "HiddenCards")
    precondition(IslandOptions.visibleCards(in: preferences) == cards)
    for card in cards { IslandOptions.hide(card, in: preferences) }
    precondition(IslandOptions.visibleCards(in: preferences) == Array(cards.suffix(1)))
    precondition(cards.contains(.rarePepe))
    let collection = RarePepe.collection
    precondition(collection.count == 1774 && Set(collection.map(\.name)).count == collection.count)
    precondition(Set(collection.map(\.series)) == Set(1...36))
    precondition(Set(collection.map { "\($0.series)-\($0.number)" }).count == collection.count)
    var toronto = Calendar(identifier: .gregorian)
    toronto.timeZone = TimeZone(identifier: "America/Toronto")!
    let origin = toronto.date(from: DateComponents(year: 2026, month: 12, day: 13))!
    var previousOrder: [String] = []
    var order: [String] = []
    for day in (-collection.count)..<(2 * collection.count) {
        let start = toronto.date(byAdding: .day, value: day, to: origin)!
        let card = RarePepe.daily(start, zone: toronto.timeZone)
        let tomorrow = toronto.date(byAdding: .day, value: 1, to: start)!
        precondition(card.name == RarePepe.daily(tomorrow.addingTimeInterval(-1), zone: toronto.timeZone).name)
        order.append(card.name)
        if order.count == collection.count {
            let names = collection.map(\.name)
            precondition(Set(order) == Set(names) && order != names && order != previousOrder)
            previousOrder = order
            order.removeAll()
        }
        precondition(card.name != RarePepe.daily(start.addingTimeInterval(-1), zone: toronto.timeZone).name)
        precondition(card.url.absoluteString == "https://pepe.wtf/asset/" + card.name)
        precondition(card.artworkURL.scheme == "https")
    }
    precondition(cards.contains(.sahur))
    precondition(SahurVideos.ids.count > 1 && Set(SahurVideos.ids).count == SahurVideos.ids.count)
    precondition(SahurEmbed.Route.embed.afterFailure == .page)
    precondition(SahurEmbed.Route.page.afterFailure == .failed)
    precondition(SahurEmbed.allowsPage(SahurVideos.profile))
    precondition(!SahurEmbed.allowsPage(URL(string: "https://tiktok.com.example.org")!))
    precondition(!SahurEmbed.allowsPage(URL(string: "http://www.tiktok.com")!))
    let clips = SahurVideos.ids
    precondition(SahurVideos.adjacent(clips[0], step: -1) == clips.last)
    precondition(SahurVideos.adjacent(clips.last!, step: 1) == clips.first)
    precondition(SahurEmbed.document(id: "invalid", muted: false).isEmpty)
    let visible = CGRect(x: -1280, y: 40, width: 1280, height: 720)
    let anchor = CGRect(x: -110, y: 650, width: 100, height: 40)
    let playerFrame = SahurPlayer.frame(below: anchor, visible: visible)
    precondition(visible.contains(playerFrame) && playerFrame.maxY < anchor.minY)
    for id in SahurVideos.ids {
        precondition(SahurEmbed.document(id: id, muted: true).contains("/player/v1/\(id)?"))
        precondition(id.count == 19 && id.allSatisfy(\.isNumber))
        precondition(SahurVideos.url(for: id).absoluteString == "https://www.tiktok.com/@creativestorydiy/video/\(id)")
        let next = SahurVideos.next(after: id)
        precondition(next != id && SahurVideos.ids.contains(next))
    }
    if Bundle.main.bundleURL.pathExtension == "app" {
        precondition(SahurCard.scene?.height == 110)
        precondition(SahurCard.retinaScene?.height == 220)
        precondition(SahurCard.night.flatMap { NSSound(contentsOf: $0, byReference: false) } != nil)
        precondition(NSSound(named: "Sahur") != nil)
    }
    let saved: [IslandDashboardModule] = [.habits, .launch, .wordClues, .packages, .photos, .downloads]
    precondition(IslandDashboardModule.storedOrder([.downloads, .launch], previous: saved)
                 == [.habits, .downloads, .wordClues, .packages, .photos, .launch])
    let active = IslandDashboardModule.slots(from: saved.map(\.rawValue), count: 3)
    precondition(active == [.launch, .photos, .downloads])
    precondition(IslandDashboardModule.storedOrder([.photos,.launch], previous: saved)
                 == [.habits, .photos, .wordClues, .packages, .launch, .downloads])
    precondition(cards.count==74 && IslandDashboardModule.restored(from:cards.map(\.rawValue))==cards)
    for rows in 1...3 {
        for wide in [Set(cards),Set([.battery,.calendar,.weather]), Set()] {
            let pages=CardLayout.pages(cards,rows:rows,wide:wide)
            precondition(pages.flatMap{$0} == cards)
            for page in pages {
                let offsets=CardLayout.slots(page,wide:wide)
                var occupied=Set<Int>()
                for (offset,card) in zip(offsets,page) {
                    let width=wide.contains(card) ? 2 : 1
                    precondition(offset%3+width<=3 && offset+width<=rows*3)
                    for cell in offset..<(offset+width) { precondition(occupied.insert(cell).inserted) }
                }
            }
        }
    }
    checkDoubleSizeCards(cards)
    checkCardPages(cards)
    let start=Date()
    let state=IslandModuleState()
    state.startPomodoro(at:start)
    state.tick(at:start.addingTimeInterval(1500))
    precondition(state.resting && state.remaining=="05:00")
    state.tick(at:start.addingTimeInterval(1800))
    precondition(state.finished)
    state.reset()
    precondition(!state.pomodoro && !state.resting)
    var habit=TrackedItem(name:"Walk")
    habit.dates=[0,-1,-2,-4].map{ TrackedItem.day(Calendar.current.date(byAdding:.day,value:$0,to:start)!) }
    precondition(habit.streak(start)==3)
    precondition(ConverterCard.convert(32,"°F","°C")==0)
    precondition(ConverterCard.convert(2,"km","m")==2000)
    precondition(ConverterCard.convert(3,"USD","CAD")==nil)
    precondition([1, 2, 3, 6, 5000].map(ConverterCard.retryDelay) == [15, 30, 60, 300, 300])
    precondition(SlideshowStep.at(100, deadline: 0, active: true) == .start)
    precondition(SlideshowStep.at(110, deadline: 120, active: true) == .wait)
    precondition(SlideshowStep.at(120, deadline: 120, active: true) == .advance)
    precondition(SlideshowStep.at(220, deadline: 120, active: false) == .wait)
    precondition(SlideshowStep.at(220, deadline: 120, active: true) == .advance)
    precondition(SlideshowStep.at(50, deadline: 120, active: true) == .start)
    // A false exit over a button must not hide the photo's controls, and the real one still must.
    let photoHover = PhotoHoverArea.TrackingView()
    var pointerOnPhoto = true
    var hoverChanges: [Bool] = []
    photoHover.pointerInside = { pointerOnPhoto }
    photoHover.changed = { hoverChanges.append($0) }
    photoHover.refresh()
    for _ in 0..<5 { photoHover.refresh() }
    precondition(hoverChanges == [true])
    // Scrolling the photo away from a still pointer may report nothing at all.
    pointerOnPhoto = false
    RunLoop.main.run(until: Date().addingTimeInterval(0.35))
    precondition(hoverChanges == [true, false])
    photoHover.refresh()
    precondition(hoverChanges == [true, false])
    // Removing the photo under the pointer hides its controls too.
    pointerOnPhoto = true
    photoHover.refresh()
    photoHover.viewDidMoveToWindow()
    precondition(!photoHover.inside)
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    precondition(hoverChanges == [true, false, true, false])
    let portrait = PhotoCrop(image: CGSize(width: 100, height: 200), frame: CGSize(width: 100, height: 100))
    let top = portrait.position(from: .zero, drag: CGSize(width: 70, height: 500))
    precondition(portrait.offset(top) == CGSize(width: 0, height: 50))
    let moved = portrait.position(from: top, drag: CGSize(width: 0, height: -25))
    precondition(portrait.offset(moved).height == 25)
    let wide = PhotoCrop(image: CGSize(width: 300, height: 100), frame: CGSize(width: 180, height: 100))
    let left = wide.position(from: .zero, drag: CGSize(width: -500, height: 50))
    precondition(wide.offset(left) == CGSize(width: -60, height: 0))
    let resized = PhotoCrop(image: CGSize(width: 300, height: 100), frame: CGSize(width: 250, height: 100))
    precondition(resized.offset(left).width == -25)
    precondition(StockCard.clean("TSLA, aapl AAPL,, shop.to /path")=="TSLA,AAPL,SHOP.TO")
    let delivery=try JSONDecoder().decode(DeliveryUpdate.self,from:Data(#"{"status":"out_for_delivery","est_delivery_date":"2026-12-14T10:00:00Z"}"#.utf8))
    precondition(delivery.stage==3 && delivery.date != nil)
    let game=try JSONDecoder().decode(Scoreboard.self,from:Data(#"{"events":[{"status":{"type":{"state":"in"}},"competitions":[{"competitors":[{"team":{"abbreviation":"TOR"},"score":"2"},{"team":{"abbreviation":"BOS"},"score":"1"}]}]}]}"#.utf8))
    precondition(game.line(team:"tor")=="TOR 2  ·  BOS 1" && game.line(team:"NY")==nil)
    let pods=try IslandLive.parsePods(Data(#"{"SPBluetoothDataType":[{"device_connected":[{"AirPods Pro":{"device_batteryLevelLeft":"80%","device_batteryLevelRight":"70%"}}]}]}"#.utf8))
    precondition(pods=="L80%  R70%")
    var smart=DesktopModule(name:"Smart",frame:CGRect(x:0,y:0,width:290,height:220),color:0)
    smart.rules=ModuleRules(kind:"Documents",name:"notes",days:7)
    smart.tabSymbol="folder"
    smart.collapsed=true
    precondition(smart.visibleItems([folder,file])==[file])
    let restored=try JSONDecoder().decode(DesktopModule.self,from:JSONEncoder().encode(smart))
    precondition(restored.rules==smart.rules && restored.tabSymbol=="folder" && restored.collapsed==true)
    let scene=try JSONDecoder().decode(WorkspacePlacement.self,from:JSONEncoder().encode(WorkspacePlacement(smart)))
    precondition(scene.frame==smart.frame && scene.id==smart.id)
}

@MainActor
private func testIslandVisualizations() {
    let apps = ["music", "browser"]
    precondition(IslandPlayback.selection(preferred: "browser", current: "music", native: "music",
                                          active: apps, available: apps) == "browser")
    precondition(IslandPlayback.selection(preferred: nil, current: "music", native: "music",
                                          active: ["browser"], available: apps) == "browser")
    precondition(BrowserMedia.youtubeTitle(url: "https://www.youtube.com/watch?v=1",
                                            title: "(3) Song - YouTube") == "Song")
    precondition(BrowserMedia.youtubeTitle(url: "https://example.org/watch?v=1", title: "Song") == nil)
    var output = SustainedOutput()
    let source = PlaybackSource(id: "browser", name: "Browser", pid: 42)
    let start = Date()
    precondition(output.update([source], now: start).isEmpty)
    precondition(output.update([source], now: start.addingTimeInterval(2)) == [source])
    precondition(output.update([source], now: start.addingTimeInterval(6)).isEmpty)
    var checks = 0
    let deniedMeter = LiveMeter(hasAccess: { checks += 1; return false })
    for _ in 0..<3 {
        deniedMeter.setActive(true)
        deniedMeter.setActive(true)
        precondition(deniedMeter.needsAccess && deniedMeter.bands.isEmpty)
        deniedMeter.setActive(false)
    }
    precondition(checks == 3)

    let styles = IslandRestStyle.allCases.filter(\.visualization)
    precondition(styles.count == 7)
    precondition(styles.filter(\.usesAudio) == [.spectrum, .scope])
    for style in styles {
        precondition(!IslandRestContent.example(style).summary.isEmpty)
    }

    let noon = Date(timeIntervalSince1970: 1_750_507_200)
    let day = SolarArc(date: noon, latitude: 0, longitude: 0)
    precondition(day.day && abs(day.progress - 0.5) < 0.03)
    precondition(!SolarArc(date: noon, latitude: 0, longitude: 180).day)
    for latitude in [-90.0, -75, 0, 75, 90] {
        for hour in 0..<24 {
            let arc = SolarArc(date: noon.addingTimeInterval(Double(hour) * 3600), latitude: latitude, longitude: -79)
            precondition((0...1).contains(arc.progress))
        }
    }
    let newMoon = Date(timeIntervalSince1970: 947182440)
    precondition(MoonReading(newMoon).fraction < 0.001)
    precondition(MoonReading(newMoon.addingTimeInterval(14.765 * 86400)).fraction > 0.999)
    // The next full moon is always ahead, within a month, and fully lit.
    for day in 0..<60 {
        let date = newMoon.addingTimeInterval(Double(day) * 86400)
        let full = MoonReading.nextFull(after: date)
        precondition(full >= date && full.timeIntervalSince(date) <= MoonReading.month)
        precondition(MoonReading(full).fraction > 0.999)
    }
    precondition(MoonDialCard.fullMoon(from: newMoon.addingTimeInterval(7 * 86400)).hasPrefix("Full about "))
    precondition(MoonDialCard.fullMoon(from: newMoon.addingTimeInterval(14 * 86400)).hasPrefix("Peaks about "))
    precondition(MoonDialCard.fullMoon(from: newMoon.addingTimeInterval(15.5 * 86400)).hasPrefix("Next about "))
    let disc = CGRect(x: -10, y: -10, width: 20, height: 20)
    precondition(MoonReading(newMoon.addingTimeInterval(7.4 * 86400)).light(center: .zero, radius: 10).boundingRect.minX > -0.2)
    precondition(MoonReading(newMoon.addingTimeInterval(14.765 * 86400)).light(center: .zero, radius: 10).boundingRect.insetBy(dx: -0.1, dy: -0.1).contains(disc))
    precondition(MatrixTicker.columns("12:30 PM").contains { $0 != 0 })
    let analyzer = AudioAnalyzer()
    let silent = [Float](repeating: 0, count: 512)
    precondition(analyzer.bands(silent, rate: 48000) == Array(repeating: 0.0, count: 24))
    func peak(_ hz: Double) -> Int {
        let tone = (0..<1024).map { Float(sin(Double($0) * 2 * .pi * hz / 48000)) }
        let bands = analyzer.bands(tone, rate: 48000)
        precondition(bands.max()! > 0.8)
        let trace = AudioAnalyzer.trace(tone)
        precondition(trace.count == 96 && trace.min()! < -0.7 && trace.max()! > 0.7)
        return bands.firstIndex(of: bands.max()!)!
    }
    precondition(peak(375) < peak(3000))

    // Loud tones used to saturate every bar after five samples.
    for (index, hz) in [140.625, 375, 1500, 6000].enumerated() {
        let tone = (0..<1024).map { Float(0.6 * sin(Double($0) * 2 * .pi * hz / 48000)) }
        let bands = analyzer.bands(tone, rate: 48000)
        for bar in PlaybackBars.ranges.indices {
            let level = PlaybackBars.level(bar, bands: bands, time: 0, age: 0)
            precondition(bar == index ? (0.7..<1).contains(level) : level < 0.1)
            precondition(PlaybackBars.level(bar, bands: bands, time: 0, age: 0.5) == 0)
        }
    }
    for bar in PlaybackBars.ranges.indices {
        let cycle = (0..<60).map { PlaybackBars.level(bar, bands: [], time: Double($0) / 30, age: 0) }
        precondition(cycle.allSatisfy { (0...1).contains($0) })
        precondition(cycle.max()! - cycle.min()! > 0.5)
    }
}

/// Repeatable shuffles for the board checks.
private struct SteadySource: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 29)
    }
}

@MainActor private func checkReadabilityRules() {
    precondition(Readability.text(8, larger: false) == 11 && Readability.text(11, larger: false) == 11)
    precondition(Readability.text(13, larger: false) == 13 && Readability.text(16, larger: false) == 16)
    precondition(Readability.text(8, larger: true) == 13 && Readability.text(16, larger: true) == 19)
    let suite = "local.desktopmodules.readability-test-" + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    precondition(ModuleShortcut.isOn(in: defaults))
    defaults.set(false, forKey: ModuleShortcut.preference)
    precondition(!ModuleShortcut.isOn(in: defaults))
    precondition(ColumnRow.widths([30, 20, 20], in: 120, sizing: .natural) == [40, 40, 40])
    precondition(ColumnRow.widths([42, 30, 30], in: 120, sizing: .natural) == [40, 40, 40])
    precondition(ColumnRow.widths([50, 20, 20], in: 120, sizing: .natural) == [60, 30, 30])
    precondition(ColumnRow.widths([50, 20, 20], in: 120, sizing: .equal) == [40, 40, 40])
    precondition(ColumnRow.widths([80, 40, 40], in: 120, sizing: .natural) == [40, 40, 40] && ColumnRow.widths([], in: 9, sizing: .equal).isEmpty)
    let left = CGRect(x: 0, y: 500, width: 200, height: 300), right = CGRect(x: 300, y: 505, width: 200, height: 300)
    let below = CGRect(x: 0, y: 100, width: 200, height: 200)
    precondition([below, right, left].sorted(by: ModuleFocus.precedes) == [left, right, below])
}

@MainActor private func checkSweets(_ preferences: UserDefaults) {
    // One swap away from a line of three limes, then a drop that keeps the untouched sweets.
    let rows: [[Int]] = [[0, 1, 0, 1], [1, 0, 1, 0], [0, 1, 0, 1], [2, 2, 3, 2], [3, 4, 2, 4]]
    var board = SweetBoard(columns: 4, sweets: rows.flatMap { $0 }.compactMap(SweetBoard.Sweet.init(rawValue:)))
    precondition(board.matches().isEmpty && board.hasMove)
    precondition(board.adjacent(14, 18) && !board.adjacent(3, 4) && !board.adjacent(0, 5) && !board.adjacent(16, 20))
    precondition(board.matchesAfterSwapping(14, 18) && !board.matchesAfterSwapping(16, 17))
    board.swap(14, 18)
    precondition(board.matches() == [12, 13, 14, 15])
    let before = board.tiles
    var source = SteadySource(state: 7)
    board.remove(board.matches(), using: &source)
    precondition(board.tiles.count == 20 && Set(board.tiles.map(\.id)).count == 20)
    for index in 0..<12 { precondition(board.tiles[index + 4] == before[index]) }
    precondition(Array(board.tiles[16...]) == Array(before[16...]))
    for columns in [8, 20] {
        for seed in 1...20 {
            var source = SteadySource(state: UInt64(seed))
            let fresh = SweetBoard(columns: columns, using: &source)
            precondition(fresh.tiles.count == columns * SweetBoard.rows && fresh.matches().isEmpty && fresh.hasMove)
        }
    }
    let session = SweetSession(defaults: preferences)
    session.animated = false
    session.tap(0)
    precondition(session.selected == 0)
    session.tap(0)
    precondition(session.selected == nil)
    session.tap(0)
    session.tap(10)
    precondition(session.selected == 10 && session.moves == SweetSession.round && !session.busy)
    session.resize(true)
    precondition(session.board.columns == 20 && session.selected == nil && session.score == 0)
}

@MainActor private func checkSoundCards(_ preferences: UserDefaults) {
    for tune in MixerTune.allCases {
        precondition(tune.stems.count == 4 && Set(tune.stems).count == 4)
        precondition(tune.frames * tune.beatsPerMinute == 32 * 60 * MixerTune.rate)
        guard Bundle.main.bundleURL.pathExtension == "app" else { continue }
        // Every stem must be the same exact length, or the mix would drift apart as it loops.
        for stem in tune.stems {
            guard let loop = try? tune.loop(stem), let samples = loop.floatChannelData?[0] else {
                preconditionFailure("Missing stem \(tune.rawValue)-\(stem)")
            }
            precondition(Int(loop.frameLength) == tune.frames)
            var peak: Float = 0
            for index in 0..<Int(loop.frameLength) { peak = max(peak, abs(samples[index])) }
            precondition(peak > 0.05 && peak < 1)
        }
    }
    precondition(MixerMeter.position(0) == 0 && MixerMeter.position(1) == 1 && MixerMeter.position(0.1) > 0.4)
    let mixer = SoundMixer(defaults: preferences)
    mixer.set(1, to: 2)
    mixer.set(2, to: -1)
    mixer.set(9, to: 0.5)
    mixer.saveLevels()
    mixer.choose(.strut)
    let reopened = SoundMixer(defaults: preferences)
    precondition(reopened.levels == [0.75, 1, 0, 0.75] && reopened.tune == .strut && !reopened.playing)
    preferences.set([0.5], forKey: "MixerLevels")
    precondition(SoundMixer(defaults: preferences).levels.count == 4)

    precondition(RadioStation(name: "A", address: "http://example.com/live.mp3") == nil)
    precondition(RadioStation(name: "A", address: "file:///tmp/live.mp3") == nil)
    let first = RadioStation(name: "", address: " https://radio.example.com/live.mp3 ")!
    let list = RadioStation(name: "List", address: "https://radio.example.com/listen.PLS")!
    precondition(first.name == "radio.example.com" && !first.isPlaylist && list.isPlaylist)
    precondition(!RadioStation(name: "HLS", address: "https://radio.example.com/live.m3u8")!.isPlaylist)
    let playlist = "[playlist]\r\nNumberOfEntries=2\r\nFile1=http://example.com/a\r\nFile2=https://example.com/b?x=1\r\n"
    precondition(RadioStation.stream(inPlaylist: playlist)?.absoluteString == "https://example.com/b?x=1")
    precondition(RadioStation.stream(inPlaylist: "#EXTM3U\nhttps://example.com/c") == URL(string: "https://example.com/c"))
    precondition(RadioStation.stream(inPlaylist: "#EXTM3U\nhttp://example.com/c") == nil)
    for count in 1...RadioStation.limit {
        for station in 0..<count {
            let place = RadioDial.position(station, of: count)
            precondition(place > 0 && place < 1)
            precondition(RadioDial.station(at: place, of: count) == station && RadioDial.nearest(to: place, of: count) == station)
        }
    }
    precondition(RadioDial.station(at: 0.5, of: 2) == nil && RadioDial.nearest(to: 1, of: 3) == 2)
    precondition(RadioDial.nearest(to: 0.5, of: 0) == nil)
    let radio = RadioTuner(defaults: preferences)
    precondition(radio.stations == RadioStation.starters && radio.stations.count == 5 && radio.current == nil)
    while !radio.stations.isEmpty { radio.remove(0) }
    precondition(RadioTuner(defaults: preferences).stations.isEmpty)
    precondition(radio.add(first) && radio.add(list) && radio.current == nil && radio.signal == .off)
    precondition(RadioTuner(defaults: preferences).stations == [first, list])
    for _ in 2..<RadioStation.limit { precondition(radio.add(first)) }
    precondition(!radio.add(first) && radio.stations.count == RadioStation.limit)
    radio.remove(0)
    precondition(radio.stations.first == list)
}

@MainActor private func checkBrowser(_ preferences: UserDefaults) {
    func address(_ text: String) -> String? { BrowserAddress.url(for: text)?.absoluteString }
    precondition(address(" example.com ") == "https://example.com" && address("http://example.com/a") == "http://example.com/a")
    precondition(address("localhost:3000") == "https://localhost:3000" && address("192.168.1.1") == "https://192.168.1.1")
    precondition(address("example.com:8080/a?b=c.d") == "https://example.com:8080/a?b=c.d" && address("  ") == nil)
    precondition(address("weather toronto") == "https://duckduckgo.com/?q=weather%20toronto")
    precondition(address("c++") == "https://duckduckgo.com/?q=c%2B%2B" && address("3.14") == "https://duckduckgo.com/?q=3.14")
    // Nothing typed can open a file or start another app.
    for text in ["file:///etc/hosts", "javascript:alert(1)", "a@example.com"] {
        precondition(BrowserAddress.url(for: text)?.host == "duckduckgo.com")
    }
    precondition(["file:///tmp/a", "javascript:alert(1)", "zoommtg://join"].allSatisfy { !BrowserAddress.allows(URL(string: $0)!) })
    precondition(BrowserAddress.name(of: URL(string: "https://www.example.com/a")) == "example.com")
    precondition(!BrowserCard.isLive(width: 224, doubled: false) && BrowserCard.isLive(width: 366, doubled: true)
        && BrowserCard.isLive(width: 465, doubled: false))

    // Over a web page, only a gesture that starts sideways turns the Island's page.
    func swipe(_ deltas: [(CGFloat, CGFloat)], precise: Bool = true) -> Bool? {
        var direction = SwipeDirection()
        for delta in deltas { direction.add(CGSize(width: delta.0, height: delta.1), precise: precise) }
        return direction.isSideways
    }
    precondition(swipe([(0, 0), (1, 0), (2, 1)]) == nil)
    precondition(swipe([(0, 0), (-3, 1), (-9, 2), (0, 30)]) == true && swipe([(6, 0)]) == true)
    precondition(swipe([(1, 5), (40, 0)]) == false && swipe([(5, 5)]) == false)
    precondition(swipe([(1, 0)], precise: false) == true && swipe([(0, 1)], precise: false) == false)

    // The controls grow with the card, as on every other one.
    precondition(BrowserCard.scale(width: 224) == 1 && BrowserCard.scale(width: 1120) == 5)

    // GitHub's build needs this most: its older SDK gives layers a different owner.
    _ = NSApplication.shared
    ModuleCardsHost.checkSharpness()

    // The full-screen header follows deliberate scrolling, one way and the other.
    let bar = BrowserTopBar()
    var clock = Date(timeIntervalSinceReferenceDate: 0)
    @MainActor func scroll(_ tops: Double..., height: Double = 500, room: Double = 2000) -> Bool {
        for top in tops {
            clock += 0.1
            bar.scrolled(to: .init(top: top, height: height, room: room), at: clock)
        }
        return bar.isTucked
    }
    precondition(!scroll(10, 20, 30) && scroll(40))
    // The page moves as it takes the room, which must not bring the header back.
    precondition(scroll(200, 150, 100, 90))
    clock += 1
    precondition(scroll(300, 290, 280) && !scroll(270))
    clock += 1
    precondition(scroll(300, 400) && !scroll(0))
    clock += 1
    // A pull past the end springs back.
    precondition(scroll(1900, 1990))
    clock += 1
    precondition(scroll(2080, 2000))
    bar.show()
    clock += 1
    precondition(!scroll(20, 200, room: 240) && !bar.isTucked)

    let session = BrowserSession(defaults: preferences, store: { .nonPersistent() })
    precondition(session.tabs.count == 1 && session.current.isBlank && session.favorites == BrowserFavorite.starters)
    session.go("example.com")
    precondition(session.current.url?.host == "example.com" && session.current.web == nil && !session.isFavorite)
    session.toggleFavorite()
    precondition(session.isFavorite && session.favorites.count == 5)
    for _ in 0..<8 { session.addTab() }
    precondition(session.tabs.count == BrowserSession.tabLimit && session.index == 4 && !session.canAddTab)
    session.select(1)
    session.go("example.org")
    session.close(0)
    precondition(session.index == 0 && session.current.url?.host == "example.org" && session.tabs.count == 4)
    session.changeZoom(9)
    precondition(session.zoom == 2)

    let first = UUID(), second = UUID()
    session.claim(first)
    session.release(second)
    precondition(session.holder == first)
    session.release(first)
    precondition(session.holder == nil)

    let reopened = BrowserSession(defaults: preferences, store: { .nonPersistent() })
    precondition(reopened.tabs.map(\.url) == session.tabs.map(\.url) && reopened.index == 0 && reopened.zoom == 2)
    precondition(reopened.favorites == session.favorites)
    // Open pages stay out of backups. Favorites and the text size travel.
    precondition(!BackupSettings.belongs("BrowserTabs") && !BackupSettings.belongs("BrowserTabIndex"))
    precondition(BackupSettings.belongs("BrowserFavorites") && BackupSettings.belongs("BrowserZoom"))
    for _ in 0..<4 { reopened.close(reopened.tabs.count - 1) }
    precondition(reopened.tabs.count == 1 && reopened.current.isBlank && reopened.index == 0)
}

@MainActor private func checkGita(_ preferences: UserDefaults) {
    guard let book = GitaBook.shared else { preconditionFailure("The Gita's chapters are missing.") }
    precondition(book.chapters.count == 18)
    for (index, chapter) in book.chapters.enumerated() {
        // Longer lines would be cut off on a card at its usual size.
        precondition(!chapter.title.isEmpty && chapter.question.count <= 48 && chapter.answer.count <= 76, "Chapter \(index + 1) is too long")
        precondition(chapter.telling.count > chapter.answer.count && chapter.telling.count <= 225, "Chapter \(index + 1) has no fitting longer answer")
        guard let wide = GitaBook.picture(GitaBook.wide(index), pixels: 1100), let tall = GitaBook.picture(GitaBook.tall(index), pixels: 670) else {
            preconditionFailure("Chapter \(index + 1) has no painting")
        }
        precondition(wide.width > wide.height && tall.height > tall.width)
    }
    precondition(["Arjuna", "Krishna"].allSatisfy { GitaBook.picture($0, pixels: 240) != nil })
    precondition(GitaBook.turned(17, by: 1, of: 18) == 0 && GitaBook.turned(0, by: -1, of: 18) == 17 && GitaBook.turned(3, by: 1, of: 0) == 0)
    preferences.removeObject(forKey: GitaReader.preference)
    let reader = GitaReader(defaults: preferences)
    precondition(reader.chapter == 0)
    reader.turn(-1)
    reader.listing = true
    reader.open(4)
    precondition(reader.chapter == 4 && !reader.listing && GitaReader(defaults: preferences).chapter == 4)
    reader.open(18)
    precondition(reader.chapter == 4)
    preferences.set(99, forKey: GitaReader.preference)
    precondition(GitaReader(defaults: preferences).chapter == 17)
    preferences.removeObject(forKey: GitaReader.preference)
}

/// The text on small cards has to be the paper's own, and each section has to lead to its heading.
@MainActor private func checkWhitePaper() {
    guard let paper = WhitePaper.shared, let document = WhitePaper.document else { preconditionFailure("The whitepaper is missing.") }
    precondition(document.pageCount == 9 && paper.ends.count == 9 && paper.sections.count == 14 && paper.readable == 0..<13)
    precondition(paper.title(0) == "Abstract" && paper.title(4) == "4. Proof-of-Work" && paper.title(13) == "References")
    func letters(_ text: String) -> String { String(String.UnicodeScalarView(text.unicodeScalars.filter(CharacterSet.alphanumerics.contains))) }
    let printed = (0..<9).map { letters(document.page(at: $0)?.string ?? "") }.joined()
    for section in paper.sections {
        for words in section.text {
            // The page's own text may hold a list's numbers apart from its items.
            let unnumbered: String = words.replacingOccurrences(of: #"^\d\. "#, with: "", options: .regularExpression)
            precondition(printed.contains(letters(unnumbered)), "Not in the paper: \(words.prefix(60))")
        }
        guard let page = document.page(at: section.page) else { preconditionFailure("\(section.name) has no page") }
        let height = page.bounds(for: .mediaBox).height
        let heading = page.selection(for: CGRect(x: 100, y: height - section.top - 14, width: 420, height: 16))?.string ?? ""
        precondition(section.name == "Abstract" || letters(heading).contains(letters(section.name)), "\(section.name) is not at its place")
    }
    let steps: [String] = paper.sections[5].text.filter { $0.first?.isNumber == true }.map { String($0.prefix(3)) }
    precondition(steps == ["1. ", "2. ", "3. ", "4. ", "5. ", "6. "])
    let tops = paper.pageTops
    precondition(tops.count == 14 && zip(tops, tops.dropFirst()).allSatisfy(<))
    precondition(WhitePaper.section(at: 0, tops: tops, end: 9000, chosen: 5) == 0)
    precondition(WhitePaper.section(at: tops[4], tops: tops, end: 9000, chosen: 0) == 4)
    precondition(WhitePaper.section(at: tops[4] - 40, tops: tops, end: 9000, chosen: 4) == 3)
    precondition(WhitePaper.section(at: tops[11], tops: tops, end: tops[11], chosen: 13) == 13)
    // Ink on the page, and none at its cropped edge.
    guard let picture = WhitePaper.picture(3, height: paper.pageHeight(3), pixels: 404), let data = picture.dataProvider?.data as Data? else {
        preconditionFailure("The whitepaper can't be drawn")
    }
    precondition(picture.width == 404 && data.contains { $0 < 60 })
    precondition((0..<picture.height).allSatisfy { data[$0 * picture.bytesPerRow] > 250 && data[$0 * picture.bytesPerRow + 403] > 250 })
}

@MainActor private func checkQRMaker(_ preferences: UserDefaults) {
    precondition(QRKind.link("example.com/a") == "https://example.com/a" && QRKind.link("") == "")
    precondition(QRKind.link("http://example.com") == "http://example.com" && QRKind.link("mailto:a@example.com") == "mailto:a@example.com")
    precondition(QRKind.link("localhost:3000") == "https://localhost:3000")
    precondition(QRKind.wifi(name: "Cafe; \"Up\"", password: "a:b\\c") == #"WIFI:T:WPA;S:Cafe\; \"Up\";P:a\:b\\c;;"#)
    precondition(QRKind.wifi(name: "Open", password: "") == "WIFI:T:nopass;S:Open;;" && QRKind.wifi(name: "", password: "x") == "")
    precondition(QRCode("") == nil && QRCode(String(repeating: "a", count: QRCode.limit + 1)) == nil)

    // Read finished pictures back, so the whole path from text to pixels is covered.
    let reader = CIDetector(ofType: CIDetectorTypeQRCode, context: CIContext(options: [.useSoftwareRenderer: true]),
                            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])!
    for text in ["https://example.com", QRKind.wifi(name: "Guest", password: "sample-password"), "Café at 6:30 ☕️",
                 String(repeating: "Long note. ", count: 45)] {
        let code = QRCode(text)!
        precondition((code.count - 17) % 4 == 0 && code.dark.count == code.count * code.count && code.dark[0])
        let picture = code.picture()!
        precondition(picture.pixelsWide % (code.count + 2 * QRCode.margin) == 0)
        let found = reader.features(in: CIImage(cgImage: picture.cgImage!)).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
        precondition(found == [text], "The code for “\(text.prefix(30))” reads as \(found).")
    }

    let maker = QRMaker(defaults: preferences)
    precondition(maker.kind == .link && maker.code == nil)
    maker.set("example.com")
    let link = maker.code
    precondition(link != nil)
    maker.choose(.wifi)
    precondition(maker.code == nil)
    maker.set("Guest", password: "sample-password")
    precondition(maker.code != nil && maker.code != link && maker.title == "Guest")
    let reopened = QRMaker(defaults: preferences)
    precondition(reopened.kind == .wifi && reopened.network.isEmpty && reopened.password.isEmpty && reopened.code == nil)
    precondition(!preferences.dictionaryRepresentation().values.contains { "\($0)".contains("sample-password") })
    reopened.choose(.link)
    precondition(reopened.code == link)
    reopened.set("")
    precondition(reopened.code == nil)
}

@MainActor private func checkDeskCards(_ preferences: UserDefaults) throws {
    precondition(PaintFormat.hex.text(0x0a0bff) == "#0A0BFF" && PaintFormat.rgb.text(0x0a0bff) == "rgb(10, 11, 255)")
    precondition(PaintFormat.hsl.text(0xff0000) == "hsl(0, 100%, 50%)" && PaintFormat.hsl.text(0x808080) == "hsl(0, 0%, 50%)")
    precondition(PaintFormat.hsl.text(0x2e86ab) == "hsl(198, 58%, 43%)" && PaintFormat.hsl.text(0xffffff) == "hsl(0, 0%, 100%)")
    precondition(PaintRack.value(NSColor(srgbRed: 1, green: 0.5, blue: 0, alpha: 1)) == 0xff8000)
    let rack = PaintRack(defaults: preferences)
    precondition(rack.chips == PaintRack.starters)
    rack.keep(0x112233)
    rack.keep(PaintRack.starters[0])
    precondition(rack.chips.prefix(2) == [PaintRack.starters[0], 0x112233] && rack.chips.count == 6)
    for color in 0..<20 { rack.keep(UInt32(color)) }
    precondition(rack.chips.count == PaintRack.limit && rack.chips.first == 19)
    rack.remove(19)
    precondition(PaintRack(defaults: preferences).chips == rack.chips && rack.chips.count == PaintRack.limit - 1)

    precondition(RubberStamp.read(Data()).count == RubberStamp.slots && RubberStamp.read(Data()).allSatisfy(\.blank))
    let stamp = RubberStamp.make(name: "", text: "Thanks for\nthis. I’ll look today.")
    precondition(stamp.name == "Thanks for" && RubberStamp.make(name: "Hello", text: "Hi").name == "Hello")
    let stamps = try JSONEncoder().encode(Array(repeating: stamp, count: 6))
    precondition(RubberStamp.read(stamps).count == RubberStamp.slots && RubberStamp.read(stamps)[3] == stamp)

    var rings = 0
    var silenced = 0
    let timer = KitchenTimer(defaults: preferences, ring: { rings += 1 }, silence: { silenced += 1 })
    let start = Date()
    precondition(!timer.running && timer.remaining(at: start) == 600)
    timer.step(5)
    precondition(timer.setting == 900)
    timer.wind(to: 7 * 60)
    timer.step(5)
    precondition(timer.setting == 600)
    timer.step(-5)
    timer.step(-5)
    precondition(timer.setting == 60)
    timer.wind(to: 9_000)
    precondition(timer.setting == KitchenTimer.longest)
    timer.wind(to: 120)
    timer.start(at: start)
    precondition(timer.running && timer.remaining(at: start.addingTimeInterval(30)) == 90)
    timer.stop(at: start.addingTimeInterval(30))
    precondition(!timer.running && timer.setting == 90)
    timer.start(at: start)
    timer.tick(at: start.addingTimeInterval(89))
    precondition(timer.running && rings == 0)
    timer.tick(at: start.addingTimeInterval(90))
    precondition(!timer.running && timer.finished && timer.setting == 0 && rings == 1)
    timer.start(at: start)
    precondition(!timer.running)
    timer.reset()
    precondition(timer.setting == 90 && !timer.finished && silenced == 1)
    precondition(KitchenTimer(defaults: preferences).setting == 90)
    precondition(KitchenTimer.clock(600) == "10:00" && KitchenTimer.clock(59.2) == "1:00" && KitchenTimer.clock(0) == "0:00")
    if Bundle.main.bundleURL.pathExtension == "app" { precondition(KitchenTimer.bell != nil) }
}

@MainActor private func checkGames(_ preferences: UserDefaults) {
    // A known way round, which shows that every hole can be finished in par or better.
    let round: [[(Double, Double)]] = [
        [(-50, 0)], [(-91, -48)], [(-20, 0), (-68, -87)], [(-35, 0), (-79, 76)], [(-95, 0)],
        [(-71, -38), (-48, -99)], [(-91, -26)], [(-20, 0), (-79, -76)], [(-20, 0), (-25, -43)]
    ]
    let golf = GolfSession(defaults: preferences)
    golf.animated = false
    precondition(golf.best == 0 && !golf.holed)
    golf.next()
    precondition(golf.index == 0)
    for (index, putts) in round.enumerated() {
        precondition(golf.index == index && golf.putts == 0)
        for (x, y) in putts {
            precondition(!golf.holed)
            golf.putt(CGVector(dx: x, dy: y))
        }
        precondition(golf.holed && putts.count <= golf.hole.par && golf.green.ball == golf.hole.cup)
        golf.putt(CGVector(dx: 50, dy: 0))
        precondition(golf.putts == putts.count)
        golf.next()
    }
    precondition(golf.over && golf.total == round.reduce(0) { $0 + $1.count } && golf.best == golf.total)
    golf.restart()
    precondition(golf.index == 0 && golf.card.isEmpty && GolfSession(defaults: preferences).best == golf.best)
    // However hard it is hit, the ball stays on the green and comes to rest.
    for hole in GolfHole.course {
        for turn in 0..<24 {
            var green = GolfGreen(hole)
            let angle = Double(turn) * .pi / 12
            green.putt(CGVector(dx: cos(angle) * 500, dy: sin(angle) * 500))
            var steps = 0
            while green.step() == .rolling {
                steps += 1
                precondition(steps < 1_000)
                precondition(CGRect(x: 17, y: 17, width: 378, height: 138).insetBy(dx: -0.001, dy: -0.001).contains(green.ball))
                precondition(!hole.walls.contains { $0.contains(green.ball) })
            }
        }
    }
    precondition(GolfSession.score(1, par: 2) == "Hole in one!" && GolfSession.score(4, par: 3) == "In for 4, par 3"
                 && GolfSession.score(2, par: 3) == "In for 2, birdie" && GolfSession.score(3, par: 3) == "In for 3, par")

    // Mines at the ends of the top row. The rest opens in one go.
    var source = SteadySource(state: 3)
    var board = MineBoard(columns: 8, mines: [0, 7])
    precondition(board.neighbors(0) == [1, 8, 9] && board.neighbors(15) == [6, 7, 14, 22, 23] && board.neighbors(17).count == 8)
    precondition(board.count(1) == 1 && board.count(3) == 0 && board.unmarked == 2)
    board.toggleFlag(1)
    board.dig(1, using: &source)
    precondition(board.open.isEmpty && board.unmarked == 1)
    board.dig(20, using: &source)
    precondition(board.outcome == .cleared && board.open.count == 38 && board.flags == [0, 7])
    board = MineBoard(columns: 8, mines: [0, 7])
    board.dig(7, using: &source)
    board.dig(20, using: &source)
    precondition(board.outcome == .hit && board.struck == 7 && board.open.isEmpty)
    for (columns, mines) in [(8, 6), (18, 13)] {
        for seed in 1...30 {
            var source = SteadySource(state: UInt64(seed))
            var fresh = MineBoard(columns: columns)
            let first = seed % fresh.cells
            precondition(fresh.mineCount == mines)
            fresh.dig(first, using: &source)
            precondition(fresh.mines.count == mines && fresh.count(first) == 0 && fresh.outcome != .hit)
            precondition(fresh.open.isDisjoint(with: fresh.mines) && fresh.open.count > 3)
        }
    }
    let field = MineSession()
    field.flagging = true
    field.click(4)
    precondition(field.board.flags == [4] && field.board.open.isEmpty)
    field.resize(true)
    precondition(field.board.columns == 18 && field.board.flags.isEmpty && !field.flagging)

    let dice = DiceSession(count: 9)
    dice.animated = false
    precondition(dice.dice.count == DiceSession.most)
    dice.hold(2)
    let held = dice.dice[2]
    for _ in 0..<200 {
        dice.roll()
        precondition(dice.dice[2] == held && dice.dice.allSatisfy { (1...6).contains($0.value) })
        precondition(dice.total == dice.dice.map(\.value).reduce(0, +))
    }
    for _ in 0..<9 { dice.remove() }
    precondition(dice.dice.count == 1)
}

/// Renders the drum machine straight to memory, without opening a sound output.
@MainActor private func checkBeatBox(_ preferences: UserDefaults) {
    for drum in BeatDrum.allCases {
        let sound = drum.sound()
        let peak = sound.map(abs).max() ?? 0
        precondition((0.05...0.8).contains(peak) && abs(sound.last ?? 1) < 0.01)
    }
    let clock = BeatClock()
    func render(_ frames: Int) -> [Float] {
        var output = [Float](repeating: 1, count: frames)
        // Odd sizes show that steps don't depend on how the audio is cut up.
        output.withUnsafeMutableBufferPointer { buffer in
            var start = 0
            while start < frames {
                let count = min(509, frames - start)
                clock.render(into: buffer.baseAddress! + start, count: count)
                start += count
            }
        }
        return output
    }
    clock.set(pattern: BeatBox.pattern(["x.......", "", "..x.....", ""]), tempo: 120)
    precondition(render(1_000).allSatisfy { $0 == 0 } && clock.step == -1)
    clock.run(true)
    let step = 44_100 / 4
    let bar = render(step * 8)
    precondition(clock.step == 7)
    func loud(_ index: Int) -> Bool { bar[(index * step)..<(index * step + 2_000)].contains { abs($0) > 0.05 } }
    precondition(loud(0) && loud(2) && !loud(4) && !loud(5) && !loud(7))
    precondition(render(step * 8).elementsEqual(bar))
    clock.run(false)
    clock.reset()
    clock.hit(.clap)
    precondition(render(2_000).contains { abs($0) > 0.05 } && clock.step == -1)

    let beat = BeatBox(defaults: preferences)
    precondition(beat.pattern != 0 && beat.tempo == 104 && !beat.playing)
    beat.clear()
    beat.set(tempo: 500)
    beat.saveTempo()
    precondition(beat.pattern == 0 && beat.tempo == 160)
    let saved = BeatBox(defaults: preferences)
    precondition(saved.pattern == 0 && saved.tempo == 160)
}

@MainActor private func checkPictureCards(_ preferences: UserDefaults, in folder: URL) throws {
    precondition(Path(drawing: "M0 0C0 10 20 10 20 0z").contains(CGPoint(x: 10, y: 6)))
    precondition(Path(drawing: "M5 5c0 10 20 10 20 0z").currentPoint == CGPoint(x: 5, y: 5))
    var clock = CalmClock()
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    precondition(clock.step(to: start) == 0 && abs(clock.step(to: start.addingTimeInterval(0.02)) - 0.02) < 0.001)
    precondition(clock.step(to: start.addingTimeInterval(60)) == 0.05 && clock.step(to: start) == 0)
    let fit = SceneFit(CGSize(width: 224, height: 140), filling: CGSize(width: 448, height: 300))
    precondition(fit.scene(CGPoint(x: 224, y: 150)) == CGPoint(x: 112, y: 70))

    // Wax, rain and fish stay in their pictures however long they run.
    var lamp = LavaLamp()
    lamp.grab(CGPoint(x: 900, y: -900))
    for step in 0..<3_000 {
        if step == 600 { lamp.letGo() }
        lamp.advance(0.05)
    }
    precondition(lamp.held == nil && lamp.blobs.allSatisfy { (0...LavaLamp.width).contains($0.x) && (0...LavaLamp.height).contains($0.y) })
    for wax in LavaWax.allCases { precondition(lamp.picture(wax)?.width == LavaLamp.columns) }
    var rain = RainGlass()
    var trails = 0
    for _ in 0..<2_000 { trails += rain.advance(0.05, heavy: true).count }
    precondition(trails > 0 && rain.drops.count == 110 && rain.drops.allSatisfy { $0.y <= RainGlass.height + 5 && $0.radius <= 3.4 })
    var stillRain = RainGlass()
    precondition(RainSession.shared.frame(at: start, heavy: false).fog != nil && stillRain.advance(0, heavy: true).isEmpty)
    for loop in [RainSound.washLoop(), RainSound.patterLoop()] {
        precondition(loop.count > Int(RainSound.rate) && loop.allSatisfy { $0.isFinite && abs($0) <= 1 } && loop.contains { abs($0) > 0.02 })
    }
    var tank = FishTank(count: 99)
    precondition(tank.fish.count == FishTank.most && FishTank(count: -3).fish.count == 1)
    tank.tap(CGPoint(x: -500, y: 900))
    tank.tap(CGPoint(x: 112, y: 20))
    var eaten = 0
    for _ in 0..<1_200 { eaten += tank.advance(0.05) }
    precondition(eaten > 0 && tank.food.isEmpty)
    precondition(tank.fish.allSatisfy { (10...FishTank.width - 10).contains($0.x) && (30...FishTank.floor).contains($0.y) })
    let keeper = TankSession(defaults: preferences)
    keeper.stock(1)
    keeper.record(meals: 2, on: start)
    keeper.record(meals: 1, on: start)
    precondition(keeper.count == 6 && keeper.fed(on: start) == 3 && keeper.fed(on: start.addingTimeInterval(90_000)) == 0)
    precondition(TankSession(defaults: preferences).count == 6 && TankSession(defaults: preferences).fed(on: start) == 3)

    // A fish that heads the other way turns through its angles.
    precondition(tank.fish.allSatisfy { (0...180).contains($0.turn) && (0...1).contains($0.near) })
    if Bundle.main.bundleURL.pathExtension == "app" {
        let scenes = FishTank.kinds.map(\.picture) + ["Reef", "GrassLeft", "GrassRight", "Anemone", "Stone0", "Stone1", "Stone2", "Stone3",
                                                      "CookieWhole", "CookieLeft", "CookieRight", "RedCloth", "Metronome", "MetronomeWall", "MetronomeWeight", "Marble"]
            + SweetBoard.Sweet.allCases.flatMap { [$0.picture, $0.picture + "Shade"] }
        for name in scenes { precondition(ScenePicture.load(name) != nil, "Missing scene \(name)") }
        precondition(ScenePicture.pieces("Clownfish", across: 8, down: 7).count == 56)
        let strips = ScenePicture.pieces("Anemone", across: 1, down: 20, overlap: 1)
        precondition(strips.count == 20 && strips.last.map { abs($0.top + $0.height - 1) < 0.001 } == true)
    }

    // A rake leaves grooves and ridges. Sand out of its reach stays as it was.
    var bed = SandBed()
    func height(_ x: Int, _ y: Int) -> Float { bed.heights[y * Int(SandBed.fine) * SandBed.width + x * Int(SandBed.fine)] }
    let far = height(150, 20)
    var rake = SandBed.Rake(wide: true, from: CGPoint(x: 20, y: 50))
    precondition(bed.pull(&rake, to: CGPoint(x: 21, y: 50)) == nil)
    let changed = bed.pull(&rake, to: CGPoint(x: 60, y: 50))
    precondition(changed.map { $0.left < 120 && $0.right > 360 && $0.top < 300 && $0.bottom > 300 } == true)
    precondition(abs(height(40, 50) + 0.5) < 0.01 && height(150, 20) == far)
    let ringed = bed.ring(ZenTray.Stone(x: 100, y: 50, radius: 10, look: 0))
    precondition(ringed.left < ringed.right && abs(height(100, 50) + 0.4) < 0.01 && height(150, 20) == far)
    bed.light(bed.ring(ZenTray.Stone(x: -90, y: 300, radius: 14, look: 0)))
    var lost = SandBed.Rake(wide: false, from: CGPoint(x: -80, y: -80))
    if let outside = bed.pull(&lost, to: CGPoint(x: 400, y: 300)) { bed.light(outside) }
    precondition(bed.heights.allSatisfy(\.isFinite) && bed.picture?.width == SandBed.width)

    // Raked sand and its stones come back.
    let garden = ZenGarden(defaults: preferences)
    let raked = garden.tray.marks.count
    garden.press(CGPoint(x: 5, y: 95), wide: true)
    for x in stride(from: 10.0, through: 90, by: 8) { garden.move(to: CGPoint(x: x, y: 95)) }
    garden.release()
    precondition(garden.tray.marks.count == raked + 1 && garden.sand != nil)
    garden.press(garden.tray.stones[0].center, wide: true)
    precondition(garden.held == 0)
    garden.move(to: CGPoint(x: 300, y: 40))
    garden.release()
    precondition(garden.held == nil && garden.tray.stones.count == 1)
    for _ in 0..<20 { garden.addStone() }
    precondition(!garden.hasRoom && garden.tray.stones.count == ZenTray.mostStones)
    let before = garden.tray
    garden.smooth()
    precondition(garden.tray.marks.isEmpty && ZenGarden(defaults: preferences).tray == garden.tray)
    garden.smooth()
    precondition(garden.tray == before && ZenGarden(defaults: preferences).tray == before)
    var long = ZenTray(marks: (0..<100).map { _ in ZenTray.Mark(path: Array(repeating: .zero, count: 100)) })
    long.trim()
    precondition(long.marks.count == 59)
}

@MainActor private func checkDrawingCards(_ preferences: UserDefaults, in folder: URL) throws {
    var sheet = PaintSheet()
    let white = sheet
    sheet.line(CGPoint(x: 0, y: 40), CGPoint(x: 303, y: 40), 1, 0)
    sheet.fill(10, 10, 0x1fb4e8)
    let blue = PaintSheet.packed(0x1fb4e8)
    precondition(sheet.pixels[10 * PaintSheet.width + 300] == blue && sheet.pixels[100 * PaintSheet.width + 10] == PaintSheet.packed(0xffffff))
    let filled = sheet
    sheet.fill(-1, 400, 0)
    sheet.fill(10, 10, 0x1fb4e8)
    sheet.line(.zero, CGPoint(x: 1e9, y: 0), 1, 0)
    precondition(sheet == filled)
    guard let picture = sheet.image, let data = CardPicture.png(picture) else { preconditionFailure("No picture") }
    precondition(PaintSheet(png: data) == sheet && PaintSheet(png: Data([1, 2, 3])) == nil)

    let studio = PaintStudio(defaults: preferences)
    precondition(!studio.canUndo && studio.sheet == .sample)
    studio.clear()
    studio.press(CGPoint(x: 20, y: 20), tool: .brush, color: 0xe8261c)
    studio.move(to: CGPoint(x: 80, y: 60))
    studio.release()
    precondition(studio.sheet != white && PaintStudio(defaults: preferences).sheet == studio.sheet)
    studio.undo()
    precondition(studio.sheet == white)
    studio.undo()
    precondition(studio.sheet == .sample && !studio.canUndo)
    for _ in 0..<40 { studio.clear() }
    var undone = 0
    while studio.canUndo { studio.undo(); undone += 1 }
    precondition(undone == PaintStudio.mostUndo && studio.finished?.width == PaintSheet.width * 4)

    precondition(PixelPad.valid(PixelPad.sample) && !PixelPad.valid([]) && !PixelPad.valid(Array(repeating: [9], count: 4)))
    let pad = PixelPad(defaults: preferences)
    pad.clear(all: true)
    precondition(PixelPad.next(after: 2, in: pad.frames) == 2)
    pad.press(CGPoint(x: 0.5, y: 3.5), ink: 4)
    pad.move(to: CGPoint(x: 900, y: 3.5), ink: 4)
    pad.release()
    precondition(pad.frames[0].filter { $0 == 4 }.count == PixelPad.side && pad.cleared == nil)
    pad.show(1)
    pad.copyPrevious()
    precondition(pad.frames[1] == pad.frames[0] && PixelPad.next(after: 1, in: pad.frames) == 0)
    pad.clear()
    precondition(pad.frames[1] == PixelPad.blank)
    pad.undoClear()
    precondition(pad.frames[1] == pad.frames[0] && PixelPad(defaults: preferences).frames == pad.frames && pad.finished?.width == 640)

    // Dripped paint flies outward and leaves the paper.
    var paint = SpinPaint()
    paint.spin(toward: 12, 1)
    paint.drip(at: CGPoint(x: 60, y: 0), count: 400, color: 0)
    precondition(paint.drips.count == 260)
    var marks = 0
    for _ in 0..<1_200 {
        paint.spin(toward: 12, 1 / 60)
        marks += paint.flow(1 / 60).count
    }
    precondition(marks > 260 && paint.drips.isEmpty)
    let spinner = SpinArt(defaults: preferences)
    spinner.press(CGPoint(x: 30, y: 30), color: 0xff2f4e)
    precondition(spinner.running)
    spinner.release()
    spinner.rest()
    precondition(!spinner.running && preferences.data(forKey: "SpinArtPaper") != nil && spinner.finished != nil)

    // Photo Frame keeps its photos and shows the new one.
    let own = FileLink(url: folder)
    preferences.set(try JSONEncoder().encode([own]), forKey: "ShelfPhotos")
    try CardPicture.addToFrame(picture, name: "Paint picture", folder: folder.appendingPathComponent("Pictures"), defaults: preferences)
    let photos = try JSONDecoder().decode([FileLink].self, from: preferences.data(forKey: "ShelfPhotos") ?? Data())
    precondition(photos.count == 2 && photos[0].id == own.id && preferences.string(forKey: "ShelfPhotoSelection") == photos[1].id.uuidString)
    let copies = try FileManager.default.contentsOfDirectory(at: folder.appendingPathComponent("Pictures"), includingPropertiesForKeys: nil)
    let copied = try Data(contentsOf: copies[0])
    precondition(copies.count == 1 && PaintSheet(png: copied) == sheet)
    // A list that can't be read is never replaced.
    preferences.set(Data([1]), forKey: "ShelfPhotos")
    precondition((try? CardPicture.addToFrame(picture, name: "Lost", folder: folder.appendingPathComponent("Pictures"), defaults: preferences)) == nil)
    precondition(preferences.data(forKey: "ShelfPhotos") == Data([1]))
    preferences.removeObject(forKey: "ShelfPhotos")
}

@MainActor private func checkSmallTools(_ preferences: UserDefaults) {
    for voice in SynthVoice.allCases {
        for key in [0, 12] {
            var note = SynthNote(voice, pitch: PocketSynth.pitch(key, octave: key == 0 ? -2 : 2))
            let held = (0..<8_000).map { _ in note.next() }
            precondition(held.allSatisfy { $0.isFinite && abs($0) < 1.2 } && held.contains { abs($0) > 0.03 } && !note.finished)
            note.release()
            let tail = (0..<150_000).map { _ in note.next() }
            precondition(note.finished && abs(tail.last ?? 1) < 0.001)
        }
    }
    precondition(abs(PocketSynth.pitch(9, octave: 0) - 440) < 0.1)
    precondition(PocketSynth.key(at: 0.01, 0.9) == 0 && PocketSynth.key(at: 0.125, 0.3) == 1 && PocketSynth.key(at: 0.125, 0.8) == 2)
    precondition(PocketSynth.key(at: 5, 0.9) == 12 && PocketSynth.key(at: -5, 0.9) == 0)
    let desk = SynthDesk()
    var out = [Float](repeating: 0, count: 2_048)
    desk.press(0, SynthNote(.organ, pitch: 262))
    out.withUnsafeMutableBufferPointer { desk.render(into: $0.baseAddress!, count: $0.count) }
    precondition(!desk.silent && desk.wave.count == SynthDesk.shown && desk.wave.last == out.last && out.contains { abs($0) > 0.05 })
    desk.reset()
    precondition(desk.silent)
    let synth = PocketSynth(defaults: preferences)
    synth.choose(.bells)
    for _ in 0..<9 { synth.shift(1) }
    precondition(synth.octave == 2 && PocketSynth(defaults: preferences).octave == 2 && PocketSynth(defaults: preferences).voice == .bells)

    let split = TipSplit(bill: 8_640, rate: 18, people: 3, whole: false)
    precondition(split.tip == 1_557 && split.total == 10_197 && split.share == 3_399 && split.percent == 18)
    let even = TipSplit(bill: 8_640, rate: 18, people: 3, whole: true)
    precondition(even.share == 3_400 && even.total == 10_200 && even.tip == 1_560)
    let nothing = TipSplit(bill: -5, rate: 20, people: 0, whole: true)
    precondition(nothing.total == 0 && nothing.share == 0 && nothing.percent == nil)
    for (text, cents) in [("86.40", 8_640), ("$1,234.5", 123_450), ("86,40", 8_640), ("1,234", 123_400), ("", 0), (".", 0), ("abc", 0), (".5", 50),
                          ("99999999999", TipSplit.mostBill)] {
        precondition(TipSplit.cents(text) == cents, text)
    }

    var last: Int?
    for _ in 0..<500 {
        let next = LuckyAnswer.next(after: last)
        precondition(next != last && LuckyAnswer.all.indices.contains(next))
        last = next
    }
    precondition(LuckyAnswer.all.count == 20 && LuckyAnswer.sentence(13) == "Who’s asking?" && LuckyAnswer.sentence(16) == "Nope.")

    // The web app shows the same fortunes on the same days.
    let days: [(String, String, [Int])] = [
        ("2026-12-26", "Luck likes people who show up twice.", [1, 20, 28, 34, 37]),
        ("2027-01-01", "Rest is part of the work.", [2, 15, 19, 45, 47]),
        ("2027-03-14", "Rest is part of the work.", [7, 29, 37, 48, 49])
    ]
    for (day, text, lucky) in days {
        let fortune = Fortune(day: day)
        precondition(fortune.text == text && fortune.lucky == lucky, day)
    }
    guard let utc = TimeZone(identifier: "UTC"), let tokyo = TimeZone(identifier: "Asia/Tokyo") else { return }
    let evening = Date(timeIntervalSince1970: 1_798_318_800) // 2026-12-26 21:00 UTC
    precondition(CalendarDay.key(evening, in: utc) == "2026-12-26" && CalendarDay.key(evening, in: tokyo) == "2026-12-27")
}

@MainActor private func checkSky(_ preferences: UserDefaults) {
    let sky = SkyData.shared
    precondition(sky.stars.count == 350 && sky.stars.allSatisfy { $0.count == 3 } && Set(sky.patterns.map(\.name)).count == sky.patterns.count)
    precondition(sky.patterns.count == 30 && sky.patterns.allSatisfy { $0.lines.allSatisfy { $0.count == 2 && $0.allSatisfy(sky.stars.indices.contains) } })
    func at(_ text: String) -> Date {
        guard let date = ISO8601DateFormatter().date(from: text) else { preconditionFailure(text) }
        return date
    }
    guard let toronto = SkyPlace(zone: "America/Toronto"), let sydney = SkyPlace(zone: "Australia/Sydney"),
          let north = SkyPlace(zone: "Arctic/Longyearbyen") else { preconditionFailure("Cities are missing") }
    func clock(_ date: Date?, _ place: SkyPlace) -> String {
        guard let date else { return "none" }
        let parts = Calendar(identifier: .gregorian).dateComponents(in: place.zone, from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
    func times(_ day: String, _ place: SkyPlace) -> [String] {
        [Sky.passes(Sky.horizon, rising: true, on: at(day), place), Sky.passes(6, rising: false, on: at(day), place),
         Sky.passes(Sky.horizon, rising: false, on: at(day), place)].map { clock($0, place) }
    }
    // The web app's tests expect these same times.
    precondition(times("2026-12-26T17:00:00Z", toronto) == ["07:49", "15:59", "16:46"])
    precondition(times("2026-06-21T02:00:00Z", sydney) == ["07:00", "16:15", "16:53"])
    precondition(times("2026-06-21T12:00:00Z", north) == ["none", "none", "none"] && Sky.sunHeight(at("2026-06-21T00:00:00Z"), north) > 5)
    for day in ["2026-03-08", "2026-11-01"] { precondition(clock(toronto.noon(at(day + "T15:00:00Z")), toronto) == "12:00") }
    precondition(Sky.shade(-40) == ([13, 22, 54], [22, 34, 78]) && Sky.shade(60) == ([22, 100, 176], [30, 110, 180]))
    precondition(Sky.shade(8) == ([40, 84, 156], [178, 80, 30]))
    precondition(SunClockCard.level(90) > 35 && SunClockCard.level(0) == 65 && SunClockCard.level(-90) < 85)

    let chart = StarChart(at("2026-12-27T03:00:00Z"), toronto)
    let names = Set(chart.up.map(\.name))
    precondition(names.isSuperset(of: ["Orion", "Big Dipper", "Gemini"]) && names.isDisjoint(with: ["Southern Cross", "Scorpius"]))
    precondition(chart.up.first?.name == "Orion" && chart.up.first.map { Sky.whereabouts(chart.middle($0)) } == "Midway, southeast")
    for pattern in chart.up {
        guard let corner = pattern.corners.first else { preconditionFailure(pattern.name) }
        // Two patterns can share a star.
        precondition(chart.nearest(to: chart.points[corner])?.corners.contains(corner) == true, pattern.name)
    }
    precondition(StarChart(at("2026-06-21T11:00:00Z"), sydney).up.contains { $0.name == "Southern Cross" })
    let pole = Sky.look(ra: 37.95, dec: 89.26, at: at("2026-12-27T03:00:00Z"), from: toronto)
    precondition(abs(pole.height - toronto.latitude) < 1 && (pole.toward < 2 || pole.toward > 358))
    precondition(Sky.startingHour(at("2026-12-26T19:00:00Z"), toronto) == 3 && Sky.startingHour(at("2026-12-27T07:00:00Z"), toronto) == 8)
    precondition(Sky.startingHour(at("2026-12-26T23:30:00Z"), toronto) == 0.5)

    let now = at("2026-12-26T12:00:00Z")
    let ottawa = IslandWeather.Place(id: 7, name: "Ottawa", admin1: nil, country: nil, latitude: 45.4, longitude: -75.7)
    let near = SkyCity.automatic(home: "America/New_York", weather: (ottawa, "America/Toronto"), at: now)
    precondition(near.name == "Ottawa" && near.latitude == 45.4 && near.zone.identifier == "America/New_York")
    precondition(SkyCity.automatic(home: "Europe/Lisbon", weather: (ottawa, "America/Toronto"), at: now).name == "Lisbon")
    precondition(SkyCity.automatic(home: "Etc/Nowhere", weather: nil, at: now).name == "London")
    let city = SkyCity(defaults: preferences)
    precondition(city.zone == nil)
    city.choose("Asia/Tokyo")
    precondition(SkyCity(defaults: preferences).place(at: now).name == "Tokyo")
    city.choose(nil)
    precondition(SkyCity(defaults: preferences).zone == nil)
    precondition(SkyCity.regions.count > 5 && SkyCity.regions.flatMap(\.zones).contains("America/Toronto"))
}

@MainActor private func checkStepSounds(_ preferences: UserDefaults) {
    let clock = StepClock(sounds: [StepClock.bell([(440, 0.5, 0.05)]), StepClock.bell([(880, 0.5, 0.05)])])
    func render(_ frames: Int) -> [Float] {
        var output = [Float](repeating: 1, count: frames)
        output.withUnsafeMutableBufferPointer { buffer in
            var start = 0
            while start < frames {
                let count = min(509, frames - start)
                clock.render(into: buffer.baseAddress! + start, count: count)
                start += count
            }
        }
        return output
    }
    clock.set(steps: [1, 0, 2, 0], tempo: 120)
    precondition(render(1_000).allSatisfy { $0 == 0 } && clock.now.step == -1)
    clock.run()
    let step = 22_050
    let bar = render(step * 4)
    precondition(clock.now.step == 3 && clock.now.part > 0.95)
    func loud(_ index: Int) -> Bool { bar[(index * step)..<(index * step + 1_000)].contains { abs($0) > 0.1 } }
    precondition(loud(0) && !loud(1) && loud(2) && !loud(3) && render(step * 4) == bar)
    // A faster tempo takes hold within the step.
    clock.set(steps: [1, 0, 2, 0], tempo: 240)
    _ = render(step / 2 * 4)
    precondition(clock.now.step == 3)
    _ = render(200)
    clock.fade()
    let tail = render(6_000)
    precondition(abs(tail.last ?? 1) < 0.0001 && clock.now.step == -1)
    clock.reset()
    clock.hit(1)
    precondition(render(1_000).contains { abs($0) > 0.1 })

    var taps = TapTempo()
    precondition(taps.tap(1) == nil && taps.tap(1.5) == 120 && taps.tap(2.01) == 119 && taps.tap(2.5) == 120)
    precondition(taps.tap(5) == nil && taps.tap(5.01) == 208)
    precondition([40, 60, 76, 108, 120, 168, 208].map(Metronome.word) == ["Largo", "Adagio", "Andante", "Moderato", "Allegro", "Presto", "Presto"])
    precondition(Metronome.lean(0, 0) == 24 && Metronome.lean(1, 0) == -24 && abs(Metronome.lean(0, 1) + 24) < 0.001)
    // The weight stays on the arm, and lower means faster.
    let heights = [40, 120, 208].map(MetronomeWorks.height)
    precondition(heights[0] < MetronomeWorks.rod && heights[0] > heights[1] && heights[1] > heights[2] && heights[2] - 0.26 > 0.1)
    let metronome = Metronome(defaults: preferences)
    precondition(metronome.tempo == 96 && !metronome.playing)
    metronome.set(tempo: 900)
    precondition(Metronome(defaults: preferences).tempo == 208)

    // Every line at once still fits.
    let loudest = MusicPaper.notes.map { note in
        StepClock.bell([(note.pitch, 0.16, 1.3), (note.pitch * 3.01, 0.05, 0.35), (note.pitch * 5.4, 0.03, 0.1)]).map(abs).max() ?? 1
    }
    precondition(loudest.allSatisfy { $0 > 0.1 && $0 < 0.25 })
    let box = MusicBox(defaults: preferences)
    precondition(box.paper == .first && box.tempo == 132 && box.paper.isPunched(0, 5) && box.paper.isPunched(2, 2) && box.paper.isPunched(2, 3))
    box.clearOrRestore()
    precondition(box.paper == .blank && MusicBox(defaults: preferences).paper == .blank)
    box.clearOrRestore()
    precondition(box.paper == .first && box.cleared == nil && MusicBox(defaults: preferences).paper == .first)
    box.set(tempo: 1)
    box.saveTempo()
    precondition(MusicBox(defaults: preferences).tempo == 70)
    precondition(MusicPaper(saved: [1]) == nil && MusicPaper(saved: Array(repeating: 64, count: 12)) == nil)
}

@MainActor private func checkPeaksAndGlass(_ preferences: UserDefaults) {
    var won = 0
    for seed in 1...60 {
        var source = SteadySource(state: UInt64(seed))
        var game = PeaksGame(using: &source)
        precondition(game.isSound && Set(game.table.compactMap { $0 } + game.stock + [game.waste]).count == 52)
        precondition(game.table.indices.filter(game.isOpen).count == 10)
        while game.left > 0, !game.isStuck {
            if let next = game.table.indices.first(where: game.fits) { precondition(game.play(next)) } else { precondition(game.turn()) }
            precondition(game.isSound)
        }
        if game.left == 0 {
            won += 1
            precondition(!game.turn())
        }
    }
    precondition(won > 0)
    let king = PeaksGame(table: Array(repeating: nil, count: 18) + [12, 0, 1, 14] + Array(repeating: nil, count: 6), stock: [], waste: 13)
    precondition([18, 19, 20, 21, 0].map(king.fits) == [true, false, true, true, false])
    var source = SteadySource(state: 3)
    let fresh = PeaksGame(using: &source)
    precondition(!PeaksGame(table: fresh.table, stock: fresh.stock, waste: fresh.stock[0]).isSound)
    precondition(!PeaksGame(table: [nil] + fresh.table.dropFirst(), stock: fresh.stock, waste: fresh.waste).isSound)
    precondition(!PeaksGame(table: [1], stock: [], waste: 2).isSound)
    let session = PeaksSession(defaults: preferences)
    let dealt = session.game
    session.turn()
    precondition(session.game != dealt && PeaksSession(defaults: preferences).game == session.game)
    session.undo()
    precondition(session.game == dealt && session.past.isEmpty)
    session.deal()
    session.undo()
    precondition(session.game == dealt)

    let glass = Kaleidoscope(seed: 11)
    // The web app makes the same pattern from the same number.
    precondition(glass.shards.count == 26 && abs(glass.shards[0].far - 294.398) < 0.001 && abs(glass.shards[25].cover - 0.900) < 0.001)
    precondition(glass.shards.allSatisfy { (3...5).contains($0.sides) && (30...460).contains($0.far) })
    let toy = KaleidoSession(defaults: preferences)
    toy.choose(.sea)
    toy.turn(by: 1)
    toy.shuffle()
    let again = KaleidoSession(defaults: preferences)
    precondition(again.glass == .sea && again.seed == toy.seed && abs(again.angle - 1.6) < 0.001)
    precondition(toy.finished?.width == 1_200)
}

@MainActor private func checkPuzzles(_ preferences: UserDefaults) {
    let puzzles = PuzzleSet.shared
    precondition(Set(puzzles.grids).count == 100 && Set(puzzles.sayings).count == 100 && puzzles.tiles.count == 12 && puzzles.scenes.count == 3)
    for text in puzzles.grids {
        let game = MiniCrossword(text)
        precondition(text.count == 25 && game.entries.count >= 6 && Set(game.entries.map(\.word)).count == game.entries.count, text)
        precondition(game.entries.allSatisfy { $0.word.count > 2 && puzzles.clues[$0.word]?.isEmpty == false }, text)
        precondition(Set(game.entries.flatMap(\.cells)).count == text.filter { $0 != "#" }.count, text)
    }
    for picture in puzzles.tiles + puzzles.scenes {
        let shapes = picture.shapes.compactMap(PuzzleShape.init)
        precondition(shapes.count == picture.shapes.count && shapes.allSatisfy { !$0.path.isEmpty }, picture.name)
    }

    // The web app shows the same crossword on the same day.
    precondition(MiniCrossword.index(day: "1970-01-02", count: 100) == 1 && MiniCrossword.index(day: "2026-12-26", count: 100) == 13)
    precondition(MiniCrossword.index(day: "bad", count: 100) == 0 && MiniCrossword.index(day: "2026-12-26", count: 0) == 0)
    let grid = "##DIE#TONYWROTEHERO#YES##"
    var crossword = MiniCrossword(grid)
    precondition(crossword.entries.map { $0.title + " " + $0.word } == ["1 Across DIE", "4 Across TONY", "5 Across WROTE", "6 Across HERO", "7 Across YES",
                                                                       "1 Down DOORS", "2 Down INTO", "3 Down EYE", "4 Down TREE", "5 Down WHY"])
    crossword.pick(2)
    precondition(crossword.cell == 2 && crossword.current?.word == "DOORS")
    crossword.put("X")
    crossword.check()
    precondition(crossword.cell == 7 && crossword.wrong == [2])
    crossword.erase()
    precondition(crossword.cell == 2 && crossword.letters[2] == nil && crossword.wrong.isEmpty)
    crossword.move(0, -1)
    crossword.move(1, 0)
    precondition(crossword.cell == 3 && crossword.current?.word == "DIE")
    crossword.choose(-1)
    precondition(crossword.current?.word == "WHY")
    for entry in crossword.entries {
        for (cell, letter) in zip(entry.cells, entry.word) {
            crossword.pick(cell)
            crossword.put(letter)
        }
    }
    precondition(crossword.solved && MiniCrossword(grid, letters: ["Z", "", "D", "q", "EE"]).letters.prefix(5) == [nil, nil, "D", nil, nil])
    let daily = CrosswordSession(defaults: preferences)
    daily.open(day: "2026-12-26")
    let square = daily.game.cell
    daily.reveal()
    precondition(daily.game.letters[square] == daily.game.grid[square])
    let again = CrosswordSession(defaults: preferences)
    again.open(day: "2026-12-26")
    precondition(again.game.letters == daily.game.letters)
    again.open(day: "2026-12-27")
    precondition(again.game.letters.allSatisfy { $0 == nil } && again.game.grid != daily.game.grid)

    var source = SteadySource(state: 5)
    for _ in 0..<40 {
        let key = Array(Cryptogram.makeKey(using: &source))
        precondition(Set(key).count == 26 && zip(key.map(String.init), Cryptogram.alphabet).allSatisfy { $0 != $1 })
        let deal = Cryptogram.deal(puzzles.sayings, after: puzzles.sayings[0], using: &source)!
        precondition(deal.fits(puzzles.sayings) && deal.text != puzzles.sayings[0] && [2, 3].contains(deal.guesses.count))
        precondition(deal.rows.count == 2 && deal.rows.allSatisfy { (1...14).contains($0.count) })
    }
    var code = Cryptogram(text: "ALL IS|WELL", key: Cryptogram.makeKey(using: &source), guesses: ["A": "A"])
    precondition(code.letters == ["A", "L", "I", "S", "W", "E"] && code.at == "L" && code.left == 5)
    code.put("Q")
    code.put("Q")
    precondition(code.guesses == ["A": "A", "I": "Q"] && code.at == "S")
    precondition(!code.fits(puzzles.sayings) && code.fits(["ALL IS|WELL"]))
    for _ in 0..<5 { code.hint() }
    precondition(code.solved)
    let secret = CryptogramSession(defaults: preferences)
    secret.hint()
    precondition(CryptogramSession(defaults: preferences).game.guesses == secret.game.guesses)

    for _ in 0..<12 {
        var sudoku = MiniSudoku.make(using: &source)
        precondition(sudoku.isSound && sudoku.givens.filter { $0 > 0 }.count < 20)
        var answer = sudoku.givens
        precondition(MiniSudoku.solutions(&answer, limit: 1, keep: true) == 1)
        for (cell, digit) in answer.enumerated() where sudoku.values[cell] == 0 {
            sudoku.pick(cell)
            sudoku.put(digit)
        }
        precondition(sudoku.solved && sudoku.isSound && sudoku.placed(4))
    }
    precondition(MiniSudoku.related(0, 8) && MiniSudoku.related(0, 5) && MiniSudoku.related(0, 30) && !MiniSudoku.related(0, 9) && !MiniSudoku.related(4, 4))
    var sudoku = MiniSudoku(givens: [1] + Array(repeating: 0, count: 35))
    sudoku.put(1)
    precondition(sudoku.at == 1 && sudoku.clashes(0) && sudoku.clashes(1) && !sudoku.isSound)
    sudoku.put(1)
    sudoku.pick(0)
    sudoku.put(3)
    precondition(sudoku.values == sudoku.givens)
    let numbers = SudokuSession(defaults: preferences)
    let started = numbers.game.at
    numbers.press(.digit(2))
    numbers.press(.digit(2))
    precondition(numbers.game.values[started] == 2 && SudokuSession(defaults: preferences).game == numbers.game)
    let old = numbers.game
    numbers.restart()
    precondition(numbers.game.givens != old.givens && numbers.replaced == old)
    // Neither erasing an empty square nor a number on a printed one loses the last sudoku.
    numbers.press(.erase)
    numbers.pick(numbers.game.givens.firstIndex { $0 != 0 }!)
    numbers.press(.digit(2))
    precondition(numbers.replaced == old)
    numbers.undoRestart()
    precondition(numbers.game == old && numbers.replaced == nil)

    let names = puzzles.tiles.map(\.name)
    var memory = MemoryBoard(names: names, using: &source)
    let twin = memory.deck.lastIndex(of: memory.deck[0])!, other = memory.deck.firstIndex { $0 != memory.deck[0] }!
    precondition(memory.fits(names) && memory.flip(0) == .first && memory.flip(0) == nil && memory.flip(other) == .miss && memory.flip(twin) == nil)
    memory.turnBack()
    precondition(memory.flip(0) == .first && memory.flip(twin) == .pair && memory.turns == 2 && memory.shows(twin) && memory.up.isEmpty)
    for name in Set(memory.deck) {
        memory.flip(memory.deck.firstIndex(of: name)!)
        memory.flip(memory.deck.lastIndex(of: name)!)
    }
    precondition(memory.done && memory.turns == 10 && !MemoryBoard(deck: Array(repeating: "Sun", count: 18)).fits(names))
    let pairs = MemorySession(defaults: preferences)
    pairs.flip(0)
    pairs.flip(pairs.board.deck.lastIndex(of: pairs.board.deck[0])!)
    precondition(MemorySession(defaults: preferences).board == pairs.board && pairs.board.found.count == 1)

    for size in [3, 4] {
        for _ in 0..<60 {
            let board = SlidingBoard(shuffled: size, using: &source)
            precondition(!board.solved && board.isSound && board.moves == 0)
            // Two swapped pieces can never be put right.
            var tiles = board.tiles
            let places = tiles.indices.filter { tiles[$0] != board.gap }
            tiles.swapAt(places[0], places[1])
            precondition(!SlidingBoard(size: size, tiles: tiles).isSound)
        }
    }
    var board = SlidingBoard(size: 3, tiles: [0, 1, 2, 3, 4, 5, 8, 6, 7])
    precondition(!board.slide(1) && !board.push(1, 0) && board.push(-1, 0) && board.moves == 1 && board.push(1, 0))
    precondition(board.slide(8) && board.solved && board.moves == 4 && !board.slide(0))
    let sliding = SlidingSession(defaults: preferences)
    precondition(sliding.image?.width == 960 && sliding.picture == "Lighthouse")
    sliding.nextPicture()
    sliding.shuffle(size: 4)
    let kept = SlidingSession(defaults: preferences)
    precondition(kept.board == sliding.board && kept.picture == "Balloon")

    precondition(PuzzleKey(code: 0, characters: "a") == .letter("A") && PuzzleKey(code: 18, characters: "1") == .digit(1))
    precondition(PuzzleKey(code: 123, characters: nil) == .move(-1, 0) && PuzzleKey(code: 51, characters: "\u{7f}") == .erase && PuzzleKey(code: 49, characters: " ") == nil)
    for card in [IslandDashboardModule.crossword, .cryptogram, .sudoku, .memoryMatch, .slidingTiles] {
        precondition(card.keepsOwnArtwork && CardArtwork.ink(card) != nil && CardCategory.games.cards.contains(card))
    }
}

@MainActor private func checkTypewriter(_ preferences: UserDefaults) {
    // The web app's tests expect the same lines.
    var page = TypedPage()
    precondition(page.startsSentence && page.text.isEmpty && page.fits)
    for letter in "Dear Ada, the harbor was loud all night." { precondition(page.type(letter, red: false) != nil) }
    precondition(page.text == "Dear Ada, the harbor was\nloud all night." && page.row == 1 && page.column == 15 && page.startsSentence)
    precondition(page.stepBack() && page.type("!", red: true) == .struck && page.text.hasSuffix("night!") && page.marks.count == 34)
    precondition(page.marks.last?.red == true && page.type("\u{1b}", red: false) == nil && page.type("🙂", red: false) == nil && page.type("é", red: false) == .struck)
    for _ in 0..<8 { precondition(page.stepBack() && page.type("x", red: false) == .struck) }
    precondition(page.marks.filter { $0.row == page.row && $0.column == page.column - 1 }.count == TypedPage.deepest && page.fits)

    page = TypedPage()
    precondition(!page.stepBack())
    var rings = 0
    for _ in 0..<TypedPage.columns {
        precondition(page.type("m", red: false) == .struck)
        if page.ringsBell { rings += 1 }
    }
    precondition(rings == 1 && page.row == 0 && page.type("m", red: false) == .struck && page.row == 1 && page.column == 1)
    while page.row < TypedPage.rows - 1 { precondition(page.startLine() == .returned) }
    precondition(page.startLine() == .full)
    for _ in 0..<TypedPage.columns { precondition(page.type("w", red: false) == .struck) }
    precondition(page.type("w", red: false) == .full && page.type(" ", red: false) == .full && page.fits)

    let machine = Typewriter(defaults: preferences)
    precondition(machine.page.isBlank && !machine.red)
    for letter in "hi. yo" { machine.tap(letter) }
    machine.changeRibbon()
    precondition(machine.page.text == "Hi. Yo")
    let kept = Typewriter(defaults: preferences)
    precondition(kept.page == machine.page && kept.red)
    kept.showsPage = true
    kept.tap("z")
    precondition(kept.page == machine.page)
    kept.newOrBringBack()
    precondition(kept.page.isBlank && kept.canBringBack && !kept.showsPage)
    kept.newOrBringBack()
    precondition(kept.page == machine.page && !kept.canBringBack)
    preferences.set(Data("{\"marks\":[{\"row\":99,\"column\":0,\"letter\":\"a\",\"red\":false}],\"row\":0,\"column\":0}".utf8), forKey: Typewriter.preference)
    precondition(Typewriter(defaults: preferences).page.isBlank)

    precondition(TypewriterFont.ready && NSFont(name: TypewriterFont.name, size: 12) != nil)
    let paper = TypewriterSize.big.sheet
    guard let picture = kept.picture, let bytes = picture.dataProvider?.data as Data? else { preconditionFailure("The typed page has no picture.") }
    precondition(picture.width == Int(paper.width * 4) && picture.height == Int((paper.height * 4).rounded(.up)))
    // Black letters on the first line, and blank paper below it.
    let line = picture.bytesPerRow * Int(TypewriterSize.big.head + TypewriterSize.big.letter.height) * 4
    precondition(bytes.prefix(line).contains { $0 < 90 } && !bytes[(line * 2)...].contains { $0 < 200 })
    for size in [TypewriterSize.usual, .big] {
        let half = size.key / 2
        precondition(size.places.allSatisfy { $0.at.x > half && $0.at.x < size.card.width - half && $0.at.y > size.top + half && $0.at.y + half < size.low - size.lowHeight / 2 + 2 })
        precondition(Set(size.places.map(\.key)).count == size.places.count)
    }
    for sound in TypeSound.allCases {
        let samples = TypeSound.samples(sound)
        precondition(samples.contains { abs(Int($0)) > 2_000 } && abs(Int(samples.last ?? 9_999)) < 200)
    }
    precondition(IslandDashboardModule.typewriter.keepsOwnArtwork && CardArtwork.ink(.typewriter) != nil && CardCategory.create.cards.contains(.typewriter))
}

@MainActor private func checkFidgets(_ preferences: UserDefaults) {
    FidgetSound.silent = true
    defer { FidgetSound.silent = false }
    let center = CGPoint(x: 224, y: 168)
    var sheet = BubbleSheet()
    let places = BubbleSheet.places
    precondition(places.count == 43 && sheet.left == 43 && sheet.press(from: places[0], to: places[0]) == 1)
    // A quick drag pops the whole row.
    precondition(sheet.press(from: places[0], to: places[8]) == 8 && BubbleSheet(popped: sheet.popped).popped == sheet.popped)
    for place in places { _ = sheet.press(from: place, to: place) }
    precondition(sheet.left == 0 && sheet.press(from: places[0], to: places[0]) == 0)
    var steps = 0
    while sheet.step(1 / 60), steps < 300 { steps += 1 }
    precondition((60...90).contains(steps) && sheet.left == 43 && sheet.ready && BubbleSheet(popped: Array(0..<43)).left == 43)
    let wrap = BubbleWrap(defaults: preferences)
    wrap.press(places[4])
    wrap.lift()
    wrap.popNext()
    precondition(wrap.left == 41 && wrap.moving && BubbleWrap(defaults: preferences).sheet.popped == [0, 4])
    wrap.finish()
    precondition(!wrap.moving && wrap.left == 41)

    var spin = SpinnerSpin()
    spin.flick()
    precondition(spin.turnsAMinute == 700 && spin.blur(shutter: 1 / 86).frames.count == 12)
    var time = 0.0
    while spin.step(1 / 60), time < 200 { time += 1 / 60 }
    precondition(time > 35 && time < 50 && spin.speed == 0 && abs(spin.time - time) < 3 && spin.blur(shutter: 1).frames.count == 1)
    // A flick by hand, back the other way.
    spin.hold()
    for index in 0..<6 { spin.turn(-10, at: Double(index) / 60) }
    spin.letGo(at: 5 / 60)
    precondition(spin.speed < -1500 && spin.time == 0)
    for _ in 0..<9 { spin.flick() }
    precondition(spin.speed == -SpinnerSpin.fastest && Set(spin.blur(shutter: 1 / 60).frames).count == 30)
    let spinner = FidgetSpinner(defaults: preferences)
    spinner.flick()
    for _ in 0..<130 { _ = spinner.advance(1 / 60) }
    spinner.show()
    precondition(spinner.reading.seconds == 2 && spinner.reading.best == 2 && FidgetSpinner(defaults: preferences).reading.best == 2)
    spinner.finish()
    precondition(spinner.reading.turns == 0 && !spinner.moving && FidgetSpinner.clock(61) == "1:01")
    guard let pictures = SpinnerPictures(), let sharp = pictures.image([0]), let soft = pictures.image(Array(5..<17)) else { preconditionFailure("No spinner") }
    precondition(sharp.width == SpinnerPictures.side && soft.height == SpinnerPictures.side)

    let panel = SwitchPanel(defaults: preferences)
    precondition(panel.state == PanelState() && PanelState(on: [true], dial: 2).valid == false && !PanelState(dial: 11).valid)
    panel.flip(1)
    panel.takeDial(170)
    // Past the half turn, where angles change sign.
    for angle in [176.0, -178, -170, -150] { panel.turnDial(angle) }
    panel.leaveDial()
    precondition(panel.state.on[1] && panel.state.dial == 4 && SwitchPanel(defaults: preferences).state == panel.state)
    panel.takeDial(0)
    panel.leaveDial()
    precondition(panel.state.dial == 5)
    panel.step(99)
    precondition(panel.state.dial == 10)
    panel.push(true)
    precondition(panel.pressed)
    panel.push(false)

    let names = ["BubblesPaper", "BubblesFull", "BubblesPopped", "CradleWall", "CradleFrame", "CradleBall", "SpinnerTable", "SwitchesOff", "SwitchesOn",
                 "BeadCloth", "BeadCap", "MagnetFlat", "MagnetUpright"] + (0..<3).flatMap { ["BeadAmber\($0)", "BeadTurquoise\($0)"] }
    for name in names { precondition(ScenePicture.load(name) != nil, name) }
    precondition(ScenePicture.pieces("SwitchesDial", across: 4, down: 3).count == 12)
    for sound in FidgetSound.allCases {
        let recipe = sound.recipe
        for version in 0..<recipe.versions {
            let samples = sound.samples(version: version)
            let most = samples.map { abs(Int($0)) }.max() ?? 0
            precondition(abs(Double(most) / 32_767 - recipe.peak) < 0.002 && samples.count < 22_050 && abs(Int(samples.last ?? 9_999)) < 700, sound.rawValue)
        }
    }
    for card in CardCategory.fidget.cards {
        precondition(card.keepsOwnArtwork && card.isFidget && CardArtwork.ink(card) != nil)
    }
    precondition(SceneFit(FidgetToy.size, filling: CGSize(width: 224, height: 140)).scene(CGPoint(x: 112, y: 84)) == center)
}

@MainActor private func checkFidgetMotion() {
    // As many balls swing out as came in.
    for pulled in 1...3 {
        var swing = CradleSwing()
        for index in 0..<pulled { swing.angles[index] = -0.6 }
        var out = [Double](repeating: 0, count: 5)
        var knock = 0.0
        for _ in 0..<40 {
            knock = max(knock, swing.step(1 / 60).knock)
            for index in 0..<5 { out[index] = max(out[index], swing.angles[index]) }
        }
        precondition(out.filter { $0 > 0.4 }.count == pulled && knock > 3)
    }
    var swing = CradleSwing()
    precondition(!swing.grab(CGPoint(x: 10, y: 60)) && swing.grab(swing.place(4)) && swing.held == 4)
    swing.pull(CGPoint(x: 440, y: 100))
    for _ in 0..<30 { _ = swing.step(1 / 60) }
    precondition(abs(swing.angles[4] - CradleSwing.most) < 0.02)
    swing.letGo()
    var steps = 0
    while swing.step(1 / 30).moving, steps < 6_000 { steps += 1 }
    precondition(steps < 5_400)

    var bed = PinBed(.flat)
    func raised() -> Int { bed.pins.filter { $0.out > 0.3 }.count }
    let left = CGPoint(x: 100, y: 100), right = CGPoint(x: 200, y: 100)
    precondition(raised() == 0 && bed.push(from: left, to: right) > 40)
    // Pins stay where they were pushed.
    precondition(bed.push(from: left, to: right) == 0)
    while bed.step(1 / 60) {}
    precondition(raised() > 40)
    bed.press(.heart)
    bed.rest()
    func out(_ x: Double, _ y: Double) -> Double { bed.pins.min { hypot($0.x - x, $0.y - y) < hypot($1.x - x, $1.y - y) }?.out ?? -1 }
    precondition(out(181, 180) > 0.5 && out(40, 90) == 0 && out(181, 105) < 0.3)

    var cord = BeadCord.pair[0]
    func gap() -> Double { zip(cord.beads.dropFirst(), cord.beads).map { $0.x - $1.x }.min() ?? 0 }
    cord.beads[2].speed = 700
    var knock = 0.0
    steps = 0
    while steps < 600 {
        let result = cord.step(1 / 60)
        knock = max(knock, result.knock)
        guard result.moving else { break }
        steps += 1
    }
    precondition(knock > 200 && steps < 300 && gap() > 47.4)
    // One bead pushes all the others to the end.
    cord.grab(0)
    cord.goal = 900
    for _ in 0..<90 { _ = cord.step(1 / 60) }
    precondition(abs(cord.beads[5].x - BeadCord.right) < 1 && abs(cord.beads[0].x - 161.5) < 1 && gap() > 47)

    var filings = FilingBed()
    func near() -> Int {
        filings.filings.filter { min(hypot($0.x - 126, $0.y - 172), hypot($0.x - 266, $0.y - 172)) < 60 }.count
    }
    let before = near()
    filings.rest()
    precondition(near() * 10 > before * 14)
    precondition(!filings.filings.contains { abs($0.x - 196) < 77 && abs($0.y - 172) < 19 })
    precondition(filings.filings.allSatisfy { (3...445).contains($0.x) && (58...277).contains($0.y) })
    precondition(filings.covers(CGPoint(x: 196, y: 172)) && !filings.covers(CGPoint(x: 196, y: 230)))
    filings.put(CGPoint(x: 999, y: 999))
    precondition(filings.magnet == FilingBed.Magnet(x: 364, y: 254))
    filings.turn()
    precondition(filings.magnet == FilingBed.Magnet(x: 364, y: 196, upright: true))

    var slime = SlimeBody()
    func width() -> Float { (slime.points.map(\.x).max() ?? 0) - (slime.points.map(\.x).min() ?? 0) }
    let usual = width()
    precondition(!slime.grab(CGPoint(x: 20, y: 60)) && slime.grab(CGPoint(x: 340, y: 168)))
    slime.pull(CGPoint(x: 420, y: 168))
    for _ in 0..<60 { _ = slime.step(1 / 60) }
    precondition(width() > usual + 25)
    slime.letGo()
    steps = 0
    while slime.step(1 / 60), steps < 1_800 { steps += 1 }
    precondition((30...720).contains(steps) && abs(width() - usual) < 1.5 && slime.dents.isEmpty)
    var surface = SlimeSurface()
    guard let picture = surface.picture(slime) else { preconditionFailure("No slime") }
    precondition(picture.place.width > 240 && picture.place.width < 320 && picture.image.width == Int(picture.place.width * 1.5))
}

@MainActor private func checkRetroGames(_ preferences: UserDefaults) {
    // Both spellings of a drawing give the same outline.
    precondition(Path(drawing: "M10 10h20v10H10z").boundingRect == CGRect(x: 10, y: 10, width: 20, height: 10))
    precondition(Path(drawing: "M-1.5.5l3-1 1 2").boundingRect == CGRect(x: -1.5, y: -0.5, width: 4, height: 2))
    let tune = GameSound.Tune(notes: [440, 660])
    let samples = GameSound.samples(tune)
    precondition(samples.count == Int(0.53 * 22_050) && samples.contains { $0 > 2_000 } && abs(Int(samples.last ?? 9_999)) < 200)
    precondition(GameSound.wave(samples).count == 44 + samples.count * 2)

    // Every event can be met, and both answers move the trip along.
    precondition(TrailEvent.all.map(\.mile) == TrailEvent.all.map(\.mile).sorted() && TrailEvent.all.allSatisfy { (1..<Trail.length).contains($0.mile) })
    for event in TrailEvent.all {
        for choice in [event.first, event.second] {
            var trail = Trail(events: [event])
            while trail.event == nil { trail.travel(.walk) }
            precondition(trail.mile == event.mile && trail.line == event.text)
            let day = trail.day
            trail.travel(.walk)
            precondition(trail.mile == event.mile)
            precondition(trail.choose(choice) && trail.event == nil && trail.line == choice.result && trail.day == day + choice.days)
        }
    }
    // Careful travelers always make it, whichever events come up. Nothing ever goes below zero.
    var source = SteadySource(state: 11)
    var arrivals = 0
    for trip in 0..<400 {
        var trail = Trail(using: &source)
        var turns = 0
        while trail.outcome == .traveling {
            turns += 1
            precondition(turns < 60)
            if let event = trail.event {
                let wise = trip < 200 ? event.mile == 25 && trail.goods.honey > 1 || event.mile == 38 || event.mile == 63 && trail.goods.honey > 0
                    : Bool.random(using: &source)
                if !trail.choose(wise ? event.first : event.second) { trail.choose(event.second) }
            } else if trip < 200 {
                if trail.goods.honey < 2, trail.goods.oats > 6, trail.day < 9 { trail.feedBees() } else { trail.travel(.walk) }
            } else {
                switch Int.random(in: 0..<3, using: &source) {
                case 0: trail.feedBees()
                case 1: trail.travel(.walk)
                default: trail.travel(.hurry)
                }
            }
            precondition(trail.goods.oats >= 0 && trail.goods.honey >= 0 && trail.goods.blankets >= 0 && trail.goods.hives >= 0)
            precondition(trail.mile <= Trail.length)
        }
        if trail.outcome == .arrived { arrivals += 1 }
        precondition(trip >= 200 || trail.outcome == .arrived)
    }
    precondition(arrivals < 400)
    var heard: [GameSound.Tune] = []
    let journey = TrailSession(defaults: preferences, trail: Trail(events: []), play: { heard.append($0) })
    journey.animated = false
    while journey.trail.outcome == .traveling { journey.travel(.walk) }
    precondition(journey.trail.outcome == .arrived && journey.best == 5 && journey.shown == 100 && heard.count == journey.trail.day)
    journey.restart()
    precondition(journey.trail.mile == 0 && TrailSession(defaults: preferences, play: { _ in }).best == 5)

    // Left alone, the glims take every lamp. A keeper who aims clears waves of all three shapes.
    for keeper in [false, true] {
        var bay = Bay()
        var dark = false
        var steps = 0
        while !dark, steps < 60 * 120 {
            steps += 1
            let wanted = bay.glims.first { $0.mood != .drifting } ?? bay.glims.first
            dark = bay.advance(toward: keeper ? (wanted?.at.x ?? 206) - 11 : 40, firing: keeper, using: &source).contains(.dark)
            precondition(Bay.reach.contains(bay.boat) && bay.shots.count <= Bay.flares && bay.lit.count == Bay.lamps.count)
            precondition(bay.glims.allSatisfy { (-60...472).contains($0.at.x) && (-27...140).contains($0.at.y) })
        }
        precondition(keeper ? bay.wave > 3 && bay.score > 300 : dark && bay.score == 0 && !bay.lit.contains(true))
    }
    let harbour = BaySession(defaults: preferences, play: { _ in })
    precondition(!harbour.handle(49, repeating: false) && harbour.mode == .ready)
    harbour.start()
    precondition(harbour.handle(124, repeating: false) && harbour.handle(49, repeating: false) && !harbour.handle(0, repeating: false))
    harbour.advance(1)
    precondition(harbour.bay.shots.count == 1 && harbour.bay.boat > 176)
    harbour.advance(10)
    precondition(harbour.bay.shots.count == 1)
    precondition(harbour.handle(35, repeating: false) && harbour.mode == .paused)
    let frozen = harbour.bay.time
    harbour.advance(10)
    precondition(harbour.bay.time == frozen)
    harbour.start()
    precondition(harbour.bay.time == frozen && harbour.mode == .playing)
    harbour.pause()
    // A click on the bay before the game begins doesn't fire once it does.
    let early = BaySession(defaults: preferences, play: { _ in })
    early.fire(true)
    early.fire(false)
    early.start()
    early.advance(1)
    precondition(early.bay.shots.isEmpty)
    early.pause()
}

@MainActor private func checkArtGallery(_ preferences: UserDefaults) {
    guard let catalog = ArtCatalog.shared else { preconditionFailure("The paintings are missing.") }
    precondition(catalog.artists.count == 9 && Set(catalog.artists.map(\.id)).count == 9)
    let files = catalog.artists.flatMap(\.works).map(\.file)
    precondition(Set(files).count == files.count)
    let bundled = Bundle.main.urls(forResourcesWithExtension: "jpg", subdirectory: "Art") ?? []
    precondition(Set(bundled.map { $0.deletingPathExtension().lastPathComponent }) == Set(files))
    for file in files {
        // Sharp enough to cover a double-size card.
        guard let image = ArtPictures.picture(file), image.width >= 900, image.height >= 560 else { preconditionFailure("\(file) is missing or small.") }
    }
    precondition(ArtCatalog.Work(file: "", title: "Senecio", year: "1922").line == "Senecio, 1922")
    precondition(ArtCatalog.Work(file: "", title: "Farmhouse in Provence", year: "1888").line == "Farmhouse in Provence")

    precondition(catalog.artists.flatMap(\.works).allSatisfy { (0...1).contains($0.down(at: 0)) && (0...1).contains($0.down(at: 1)) })

    let card = CGSize(width: 224, height: 140)
    for image in [CGSize(width: 1_120, height: 1_700), CGSize(width: 2_000, height: 700), CGSize(width: 1_120, height: 700)] {
        for progress in [0, 0.5, 1] {
            let place = ArtGalleryCard.place(image, in: card, across: progress, down: progress)
            precondition(place.minX <= 0.001 && place.minY <= 0.001 && place.maxX >= 223.999 && place.maxY >= 139.999)
            precondition(abs(place.width / place.height - image.width / image.height) < 0.001)
        }
    }

    let start = Date(timeIntervalSince1970: 1_000)
    let tour = GallerySession(defaults: preferences, catalog: catalog, now: start)
    precondition(tour.artists[tour.artist].id == "vangogh" && tour.index == 0 && !tour.paused && tour.before == nil)
    tour.tick(now: start.addingTimeInterval(6.9))
    precondition(tour.index == 0)
    // Two cards ask at the same time, and only one moves on.
    tour.tick(now: start.addingTimeInterval(7))
    tour.tick(now: start.addingTimeInterval(7))
    precondition(tour.index == 1 && tour.before == tour.works[0])
    // A painting replaced early fades out from where it had drifted to.
    tour.step(1, now: start.addingTimeInterval(9))
    precondition(ArtGalleryCard.progress(since: tour.appeared, at: tour.changed) == 0.25)
    precondition(ArtGalleryCard.progress(since: tour.changed, at: tour.changed) == 0)
    tour.step(-1)
    tour.step(-1)
    tour.step(-1)
    precondition(tour.index == tour.works.count - 1)
    tour.toggle(now: start)
    tour.tick(now: start.addingTimeInterval(1_000))
    precondition(tour.paused && tour.index == tour.works.count - 1)
    tour.choose(2)
    tour.step(1)
    let again = GallerySession(defaults: preferences, catalog: catalog)
    precondition(again.artist == 2 && again.index == 1 && again.paused)
    let empty = GallerySession(defaults: preferences, catalog: nil)
    empty.step(1)
    precondition(empty.work == nil)
}

private func checkStackActions() {
    func action(_ line: String) -> StackAction { StackAction(script: "on mouseUp\n  \(line)\nend mouseUp") }
    precondition(action("go to next card") == .offset(1) && action("go prev") == .offset(-1) && action("GO TO LAST CARD") == .last)
    precondition(action("go to card \"Grey Heron\" -- the bird") == .named("Grey Heron") && action("go card id 4021") == .id(4021))
    precondition(action("go to first card") == .position(0) && action("go to card 7") == .position(6) && action("go back") == .back)
    precondition(action("go next card with visual effect dissolve") == .offset(1))
    precondition(action("go to stack \"Addresses\"") == .otherStack && action("go home") == .otherStack && action("go \"Addresses\"") == .otherStack)
    precondition(action("go to card theNumber") == .unsupported && action("put 3 into it") == .unsupported)
    precondition(action("visual effect wipe left\n  go to next card") == .offset(1) && action("beep") == .none)
    // A script that does more than move is left alone, wherever the extra step comes.
    precondition(action("go to next card\n  add 1 to field \"Count\"") == .unsupported)
    precondition(action("if the shiftKey is down then beep\n  go to next card") == .unsupported)
    precondition(StackAction(script: "") == .none && StackAction(script: "on mouseEnter\n  go next\nend mouseEnter") == .none)
}

@MainActor private func checkStackReader(_ preferences: UserDefaults, in folder: URL) throws {
    // Each packing instruction, on a picture 32 pixels wide.
    func rows(_ bytes: [UInt8], _ count: Int) -> [[UInt8]] {
        let flat = StackFile.unpack(bytes, rowBytes: 4, rows: count)
        return (0..<count).map { Array(flat[($0 * 4)..<($0 * 4 + 4)]) }
    }
    precondition(rows([0x80, 1, 2, 3, 4, 0x82, 0x81, 0x87], 4) == [[1, 2, 3, 4], [255, 255, 255, 255], [0, 0, 0, 0], [1, 2, 3, 4]])
    precondition(rows([0x84, 0x83, 7, 0x85, 0x86], 4) == [[0xaa, 0xaa, 0xaa, 0xaa], [7, 7, 7, 7], [7, 7, 7, 7], [7, 7, 7, 7]])
    precondition(rows([0x21, 9, 8, 0x10, 5], 1) == [[0, 9, 8, 5]] && rows([0x10, 6, 0xe1, 0x82], 2) == [[6, 0, 0, 0], [255, 255, 255, 255]])
    precondition(rows([0xa3, 0x82, 0x81], 4) == [[255, 255, 255, 255], [255, 255, 255, 255], [255, 255, 255, 255], [0, 0, 0, 0]])
    precondition(rows([0x8f, 0x13, 0xff, 0x10, 0x80], 1) == [[0, 0, 0, 0xff]])
    precondition(rows([0x8f, 0x10, 0x81, 0x03], 1) == [[0x81, 0x81, 0x81, 0x81]])
    precondition(rows([0x82, 0x8a, 0x10, 0x0f, 0x03], 2) == [[255, 255, 255, 255], [0xf0, 255, 255, 255]])
    precondition(StackFile.unpack([0xc1, 1, 2, 3, 4, 5, 6, 7, 8], rowBytes: 8, rows: 1) == [1, 2, 3, 4, 5, 6, 7, 8])
    precondition(rows([0x80, 1], 2) == [[0, 0, 0, 0], [0, 0, 0, 0]])

    func failure(_ data: Data) -> StackFile.Failure? {
        do { _ = try StackFile(data: data) } catch { return error as? StackFile.Failure }
        return nil
    }
    precondition(failure(Data()) == .notAStack && failure(Data("A plain note".utf8)) == .notAStack)
    guard Bundle.main.bundleURL.pathExtension == "app" else { return }
    guard let sample = StackSample.pondNotes.url else { preconditionFailure("The sample stack is missing.") }
    let data = try Data(contentsOf: sample)
    let stack = try StackFile(contentsOf: sample)
    precondition(stack.width == 512 && stack.height == 342 && stack.cards.map(\.name) == ["Cover", "Contents", "Newt", "Heron", "Skater"])
    precondition(stack.backgrounds.count == 3 && stack.fonts == [2: "New York", 3: "Geneva"] && !stack.hidesScripts && !stack.script.isEmpty)
    let newt = stack.cards[2]
    precondition(stack.searchable(newt).contains("Hides under the\nflat stone") && newt.parts.isEmpty)
    let art = stack.picture(newt.picture)
    precondition(art?.pixels.count == 512 * 342 && art?.pixels[0] == 0 && art?.pixels[72 * 512 + 24] == 2 && art?.pixels.contains(1) == true)

    // Old, locked and cut-off files are refused or read as far as they go, and never crash the app.
    func edited(_ at: Int, _ bytes: [UInt8]) -> Data {
        var copy = data
        copy.replaceSubrange(at..<(at + bytes.count), with: bytes)
        return copy
    }
    precondition(failure(edited(16, [0, 0, 0, 8])) == .tooOld && failure(edited(76, [0x30, 0])) == .locked)
    let quiet = try StackFile(data: edited(76, [0x14, 0]))
    precondition(quiet.hidesScripts)
    precondition(failure(data.prefix(2_800)) == .damaged)
    let short = try StackFile(data: data.prefix(3_500))
    precondition(short.cards.count == 2)
    var source = SteadySource(state: 5)
    for _ in 0..<150 {
        var broken = data
        for _ in 0..<12 { broken[Int.random(in: 2_048..<4_400, using: &source)] = UInt8.random(in: 0...255, using: &source) }
        broken[Int.random(in: 4_400..<data.count, using: &source)] = UInt8.random(in: 0...255, using: &source)
        guard let stack = try? StackFile(data: broken) else { continue }
        for card in stack.cards {
            _ = stack.searchable(card)
            _ = stack.picture(card.picture)
        }
    }

    // A MacBinary copy keeps the icons that a plain copy loses.
    func big(_ value: Int, _ width: Int) -> [UInt8] { (0..<width).reversed().map { UInt8(value >> ($0 * 8) & 0xff) } }
    let image = [UInt8](repeating: 0x81, count: 128)
    var fork: [UInt8] = big(256, 4) + big(388, 4) + big(132, 4) + big(50, 4) + [UInt8](repeating: 0, count: 240)
    fork += big(128, 4) + image + [UInt8](repeating: 0, count: 24) + big(28, 2) + big(50, 2)
    fork += big(0, 2) + Array("ICON".utf8) + big(0, 2) + big(10, 2) + big(1007, 2) + big(0xffff, 2) + big(0, 4) + big(0, 4)
    var wrapped = [UInt8](repeating: 0, count: 128)
    wrapped.replaceSubrange(83..<91, with: big(data.count, 4) + big(fork.count, 4))
    wrapped += [UInt8](data) + [UInt8](repeating: 0, count: (128 - data.count % 128) % 128) + fork
    let binary = try StackFile(data: Data(wrapped))
    precondition(binary.cards.count == 5 && binary.icon(1007) == image && binary.icon(1) == nil && stack.icon(1007) == nil)

    // Turn pages the way the card does.
    let reader = StackReader(defaults: preferences)
    reader.show(stack, sample: .pondNotes)
    precondition(reader.count == 5 && reader.index == 0 && reader.page?.size == CGSize(width: 512, height: 342))
    func press(_ name: String) {
        guard let spot = reader.page?.spots.first(where: { $0.name == name }) else { preconditionFailure("No \(name) button") }
        reader.press(spot)
    }
    press("Open")
    precondition(reader.index == 1 && reader.page?.spots.map(\.name) == ["Smooth newt", "Grey heron", "Pond skater"])
    press("Grey heron")
    precondition(reader.index == 3 && reader.scripts.contains("go to card \"Contents\""))
    reader.follow(.back)
    precondition(reader.index == 1)
    press("Pond skater")
    press("Splash")
    precondition(reader.index == 4 && reader.note == "This button’s script can’t run here.")
    press("Contents")
    precondition(reader.index == 1 && reader.note.isEmpty)
    reader.find("FLAT stone")
    precondition(reader.index == 2)
    reader.find("flat stone")
    precondition(reader.index == 2 && reader.note.hasPrefix("Only this card"))
    reader.find("otter")
    precondition(reader.index == 2 && reader.note.hasPrefix("No card"))
    reader.step(-3)
    precondition(reader.index == 4)
    reader.step(1)
    precondition(reader.index == 0)
    let copy = folder.appendingPathComponent("Copied stack")
    try data.write(to: copy)
    reader.show(try StackFile(contentsOf: copy), at: copy, card: 4004)
    precondition(reader.index == 3 && reader.recents == [copy.path] && StackReader(defaults: preferences).recents == [copy.path])
    precondition(reader.sample == nil && reader.title == "Copied stack")
    try checkStackSamples(reader, preferences)
}

/// Every page of every sample draws, fits its text and can be reached by clicking alone.
@MainActor private func checkStackSamples(_ reader: StackReader, _ preferences: UserDefaults) throws {
    precondition(StackSample.all.map(\.title) == ["Pond Notes", "Block by Block", "Low Tide", "Winter Sky"])
    for (sample, count) in zip(StackSample.all, [5, 7, 11, 6]) {
        guard let url = sample.url else { preconditionFailure("\(sample.title) is missing.") }
        let stack = try StackFile(contentsOf: url)
        reader.show(stack, sample: sample)
        precondition(reader.count == count && reader.index == 0 && reader.title == sample.title && reader.sample == sample)
        precondition(preferences.string(forKey: "StackReaderSample") == sample.id && preferences.string(forKey: "StackReaderPath") == "")
        var found: Set<Int> = [0]
        var waiting = [0]
        while let index = waiting.popLast() {
            reader.go(to: index)
            precondition(stack.picture(stack.cards[index].picture) != nil || stack.cards[index].picture == 0)
            for spot in reader.page?.spots ?? [] {
                reader.go(to: index)
                guard case .button = spot.kind else { preconditionFailure("\(spot.name) in \(sample.title) doesn’t fit.") }
                reader.press(spot)
                // Splash asks for an add-on on purpose.
                precondition(reader.note.isEmpty || spot.name == "Splash", "\(spot.name) in \(sample.title) leads nowhere.")
                if found.insert(reader.index).inserted { waiting.append(reader.index) }
            }
        }
        precondition(found.count == count, "\(sample.title) has pages that no button reaches.")
    }
}

/// One card in the space of four on the Island: every page fits, keeps the saved order and leaves no overlaps.
private func checkDoubleSizeCards(_ cards: [IslandDashboardModule]) {
    typealias Place = CardLayout.Place
    let choices: [Set<IslandDashboardModule>] = [[cards[0]], [cards[1]], [cards[2]], [cards[4], cards[5], cards[11]], Set(cards)]
    for rows in 1...3 {
        for doubled in choices {
            for wide in [Set<IslandDashboardModule>(), [cards[3], cards[4]]] {
                let pages = CardLayout.pages(cards, rows: rows, wide: wide, doubled: doubled)
                precondition(pages.flatMap { $0 } == cards)
                for page in pages {
                    guard let places = CardLayout.places(page, rows: rows, wide: wide, doubled: doubled) else {
                        preconditionFailure("A page of cards doesn't fit")
                    }
                    let height = CardLayout.rows(page, rows: rows, doubled: doubled)
                    precondition(height == (page.contains(where: doubled.contains) ? max(2, rows) : rows))
                    var occupied = Set<Int>()
                    for (card, place) in zip(page, places) {
                        precondition((place.columns == 2 && place.rows == 2) == doubled.contains(card))
                        precondition(place.column + place.columns <= 3 && place.row + place.rows <= height)
                        for row in place.row..<(place.row + place.rows) {
                            for column in place.column..<(place.column + place.columns) {
                                precondition(occupied.insert(row * 3 + column).inserted)
                            }
                        }
                    }
                }
            }
        }
    }
    let page: [IslandDashboardModule] = [.weather, .battery, .life]
    let left = CardLayout.places(page, rows: 1, wide: [], doubled: [.weather])
    precondition(left == [Place(column: 0, row: 0, columns: 2, rows: 2), Place(column: 2, row: 0), Place(column: 2, row: 1)])
    let right = CardLayout.places(page, rows: 1, wide: [], doubled: [.life])
    precondition(right == [Place(column: 0, row: 0), Place(column: 0, row: 1), Place(column: 1, row: 0, columns: 2, rows: 2)])
    func destination(_ index: Int, _ width: CGFloat, _ height: CGFloat) -> Int {
        CardLayout.destination(page, from: index, delta: CGSize(width: width, height: height), rows: 1, wide: [], doubled: [.weather])
    }
    precondition(destination(0, 0, 0) == 0 && destination(0, 30, 0) == 0 && destination(0, 234, 0) == 1)
    precondition(destination(1, 0, 150) == 2 && destination(2, 0, -150) == 1 && destination(1, -468, 0) == 0)
}

/// Moving a card to another page of the Island keeps every card, and the others keep their order.
private func checkCardPages(_ cards: [IslandDashboardModule]) {
    func moving(_ card: IslandDashboardModule, _ page: Int, near position: Int = 0, in order: [IslandDashboardModule],
                rows: Int = 1, doubled: Set<IslandDashboardModule> = []) -> [IslandDashboardModule]? {
        CardLayout.moving(card, toPage: page, near: position, in: order, rows: rows, wide: [], doubled: doubled)
    }
    let six = Array(cards.prefix(6))
    precondition(moving(six[0], 1, in: six) == [six[1], six[2], six[3], six[0], six[4], six[5]])
    precondition(moving(six[0], 1, near: 2, in: six) == [six[1], six[2], six[3], six[4], six[5], six[0]])
    precondition(moving(six[5], 0, in: six) == [six[5], six[0], six[1], six[2], six[3], six[4]])
    precondition(moving(six[0], 2, in: six) == nil && moving(six[0], -1, in: six) == nil && moving(cards[6], 0, in: six) == nil)
    let ten = Array(cards.prefix(10))
    for rows in 1...3 {
        for doubled in [Set<IslandDashboardModule>(), [ten[1]], [ten[4], ten[7]]] {
            let count = CardLayout.pages(ten, rows: rows, wide: [], doubled: doubled).count
            for card in ten {
                for page in 0..<count {
                    guard let order = moving(card, page, near: 1, in: ten, rows: rows, doubled: doubled) else {
                        preconditionFailure("A card can't move to page \(page + 1)")
                    }
                    precondition(order.filter { $0 != card } == ten.filter { $0 != card })
                    precondition(CardLayout.pages(order, rows: rows, wide: [], doubled: doubled)[page].contains(card))
                }
            }
        }
    }

    // Four dots, 14 points apart, with the second one selected and 9 points wider.
    let dots = [-32, -31, -19, -18, 4, 5, 18, 19, 32, 33].map { IslandPagination.page(at: CGFloat($0), count: 4, selected: 1) }
    precondition(dots == [0, 0, 0, 1, 1, 2, 2, 3, 3, nil])

    let grid = IslandWidth.medium.grid
    let frame = CGRect(x: 100, y: 500, width: grid + 22, height: 204)
    func target(_ x: CGFloat, _ y: CGFloat = 100, page: Int = 1) -> IslandCardCarry.Target? {
        IslandCardCarry.target(at: CGPoint(x: frame.minX + x, y: frame.minY + y), in: frame, grid: grid, page: page, count: 4)
    }
    typealias Target = IslandCardCarry.Target
    precondition(target(8) == Target(page: 0, isDot: false) && target(frame.width - 8) == Target(page: 2, isDot: false))
    precondition(target(-10) == Target(page: 0, isDot: false) && target(-40) == nil && target(8, 300) == nil)
    precondition(target(8, page: 0) == nil && target(frame.width - 8, page: 3) == nil)
    // Lifting a card by its grip in the first column must not turn the page.
    precondition(target(11 + IslandDashboardModule.gripInset) == nil && target(frame.width / 2) == nil)
    precondition(target(frame.width / 2 + 25, 20) == Target(page: 3, isDot: true) && target(frame.width / 2, 20) == nil)
}

@MainActor
private func testFirstRun(folder: URL, storage: ModuleStorage) throws {
    let area = CGRect(x: 0, y: 0, width: 1024, height: 743)
    var choice = FirstRunChoice(folder: folder)
    let usual = choice.modules(in: area)
    precondition(usual.count == 2 && usual[1].kind == .dynamicIsland)
    precondition(usual[0].linkedFolder?.url.resolvingSymlinksInPath().path == folder.path && usual[0].linkOnFirstDrop == nil && usual[0].files.isEmpty)
    precondition(usual[0].name == "Work" && usual[0].background?.theme == .deepOcean)
    choice.desktop = .files
    precondition(choice.modules(in: area).map(\.kind) == [nil])
    choice.desktop = .everything
    choice.theme = .walnut
    let all = choice.modules(in: area)
    precondition(all.count == 3 && all[1].isCardOnly && all[1].cardSidebar?.cards == FirstRunChoice.cards)
    precondition(all[1].background?.theme == .walnut && !all[0].frame.intersects(all[1].frame))
    precondition(all.prefix(2).allSatisfy { area.contains($0.frame) })
    // Setup counts as done once anything is saved, even an empty layout.
    try storage.save(all)
    precondition(try! storage.load()?.map(\.id) == all.map(\.id))
    try storage.save([])
    precondition(try! storage.load()?.isEmpty == true)
    let suite = "FirstRun-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    choice.saveTheme(in: defaults)
    precondition(defaults.string(forKey: "NewTheme") == "Walnut" && defaults.string(forKey: IslandTheme.key) == "Walnut")
    // The Island must know every theme on offer.
    precondition(FirstRunChoice.themes.allSatisfy { IslandTheme(rawValue: $0.rawValue) != nil })
}
