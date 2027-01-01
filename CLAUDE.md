# Desktop Modules — maintainer handover

This is the working guide for Claude and other coding agents maintaining Desktop Modules. Read it before changing code. The repository is [mikeinspace/DesktopModules](https://github.com/mikeinspace/DesktopModules), default branch `main`. The owner builds the product iteratively and cares about faithful visual implementation, preserving existing layouts, and distributing working downloads rather than just pushing source.

**Baseline reviewed: 2026-12-27.** Published preview: macOS **0.20.60** / Windows **0.12.5**. Release tag: `preview-0.20.60-win-0.12.5`; release commit `e69570ac78dd8b93e139b5fdd6f872e5b3ac9d3b`. [Successful release workflow](https://github.com/mikeinspace/DesktopModules/actions/runs/52157794788). Check current source, versions, and releases before relying on these numbers.

- `README.md` is the user guide and public download landing page; `docs/CHANGELOG.md` records behavior by version. Source and tests are authoritative if older documentation disagrees.
- Keep changes focused. Do not change user layouts, install an app, push, or publish a release unless the owner requests that action. Use generated sample fixtures for UI captures, not the owner's real files, clipboard, account data, or desktop. Do not publish private mockups without permission.
- No dependencies, telemetry, credentials, or new network access simply to improve visuals. Never commit keys, tokens, personal configuration, recovery layouts, installer binaries, or generated QA artifacts.

## 1. Architecture overview

Desktop Modules is a native, local-first desktop organizer with two independent implementations. It is not a web/Electron app and does not need a server for layouts. Desktop panels hold shortcuts or browse linked folders, notes, and cards. The Island is a separate compact/expanded utility dashboard with a file tray; it is not an ordinary file panel. Each OS has its own layout/notes/preferences; importing a layout is not cloud sync and does not copy original files.

| Area | macOS | Windows |
| --- | --- | --- |
| Stack | Swift, AppKit windows/hosting, SwiftUI dashboard/cards | C#, .NET 10, WPF, native Win32/Windows Forms interop |
| Supported build | macOS 14+; universal x86_64 + arm64 | Windows 11 preview; self-contained x64 + arm64 |
| Entry / ownership | `macOS/Sources/main.swift`: `DesktopModulesApp` | `windows/DesktopModules/App.cs`: `App` |
| Layout model | `Model.swift`: `DesktopModule`, `FileLink`, `LayoutBackup`, `ModuleStorage` | `DesktopModules.Core/Layout.cs`: `Module`, `LayoutBackup`, `LayoutStore` |
| Desktop panel | `ModulePanel.swift`: `ModulePanelController`, native borderless panel | `ModuleWindow.cs`, `ModuleScroll.xaml`, `FreeTilePanel.cs`, `WindowsShell.cs` |
| Dashboard | `IslandModule.swift`, `IslandSettings.swift`, `IslandRest.swift` | `IslandWindow.xaml` + `.xaml.cs`, `IslandTools.cs` |
| Cards in desktop panels | `ModuleCards.swift`, `ModuleCardSidebar`, `ModuleCardsView` | `CardShelf.cs`, `CardDrag.cs`, core `ModuleCards.cs` |
| Tests | `macOS/Sources/SelfTest.swift` | `windows/DesktopModules.Tests/Program.cs`; UI self-test in app |

### macOS source map

Paths below are relative to `macOS/Sources/`.

- **Lifecycle:** `main.swift` owns layout load/save, menu-bar actions, the Dock choice, module controllers, the Island controller, workspace/stack coordination, update checks and quit cleanup. Do not create a second app-wide controller for existing state.
- **Windows and file panels:** `ModulePanel.swift` combines native panel/window events, list/grid/free-placement rendering, header controls, resize/drag/drop, sidebar, and lifecycle. `PanelAlignment.swift`, `FreeIconLayout.swift`, `ModuleStacks.swift`, `DividerTabs.swift`, `ModuleRules.swift` handle layout, snap guides, tabs and workspace rules. `ModuleThumbnail.swift` / `ModuleQuickLook.swift` handle file visuals/preview. `FullScreenClock.swift` is the clock a full-screen module shows while the menu bar is hidden.
- **Reading folders:** `FolderReader.swift` lists linked folders, applies rules and sorting, and reads file details off the main thread. The two-second timer only compares the folder's date; a full read follows a change, or about every ten seconds for changes a date misses. `folderTrail` changes only when its reading arrives, so use the `then` callback to select or focus items.
- **File operations:** `LinkedFolder.swift`, `FileItemOperations.swift`, `FileMoveHistory.swift`, `ModuleSearch.swift` implement real file operations, ordering, searches and safe undo. `FileLink` stores a stable UUID, standardized path and optional bookmark. Avoid duplicating file-operation code inside a card.
- **Notes:** `Scratchpad.swift`, `NoteFormatting.swift`, `MarkdownSync.swift` manage rich notes, checklists, file references, note windows and opt-in plain-text Markdown sync. Keep inline images and linked files local; do not pretend a notes sync transfers them.
- **Island:** `IslandModuleController` manages native panel placement, state, hover/pin/focus, screen transitions and refreshing. `IslandModuleState` publishes transient UI state; `IslandModuleView` renders it. `IslandDisplay`, `IslandPlacement` and `IslandOutline` are the geometry sources of truth. `IslandSettings.swift` owns preferences and visible-card ordering; `StudioSettings.swift` owns `CardLayout` (slots, spans, pages, reorder), theme rotation/overrides and related settings.
- **Card content:** `IslandUtilityCards.swift`, `StudioCards.swift`, `IslandVisuals.swift`, `IslandAudioVisuals.swift`, `IslandPlayback.swift`, `PlaybackSources.swift`, `PlaybackCassette.swift`, `IslandWeather.swift`, `IslandBitcoin.swift`, `IslandNews.swift`, `Agenda.swift`, `InternetCard.swift`, `MempoolCard.swift`, `MempoolStrip.swift`, `LifeCard.swift`, `Blockfall.swift`, `RarePepeCard.swift` and other focused files. Prefer extending existing providers/views.
- **Card reuse:** `ModuleCard` aliases `IslandDashboardModule`; `ModuleCardSidebar` persists ordered distinct card IDs and sidebar choice. `DesktopCardReadings.shared` provides shared battery, playback, weather, Bitcoin and news readings. Separate local card interaction state from shared provider state. `IslandCardDragGrip` / `IslandCardDragView` own native card drag initiation and validate app-internal drag payloads.
- **Visual system:** `ModuleAppearance.swift` (`ModuleTheme`, `ModuleBackground`); `ThemeTexture.swift` (`PremiumTextureGrid`), `MacTheme.swift`, `ThemeGallery.swift`, `CardArtwork.swift`, `StudioSettings.swift`. Keep theme data/rendering centralized. Resources live in `macOS/Resources/`; packaging must include them, notably `Art/`, `Fonts/`, `RarePepe/`, `Stems/`, `Backgrounds/`, `CardPictures/`, `Scenes/`, premium textures, IslandWeatherCloud, cassette, Kitchen Timer and Sahur assets.
- **Updates:** `PreviewUpdates.swift` parses public GitHub preview tags and eligible assets and handles safe manual-download offers. `main.swift` conditionally uses Sparkle for signed builds.
- **Other source files:**
  - `Model.swift`: file links, desktop modules, layout backups and `ModuleStorage`, which loads and saves layouts.
  - `BackupSettings.swift`: the preferences that go in exports and daily backups. It takes every saved key except those `belongs` rules out, so exclude any new cache there. An import that holds settings reopens the app, because shared card objects read theirs once.
  - `RecentlyRemoved.swift`: the last 10 removed modules and deleted notes, kept for 30 days in `recently-removed.json` and left out of backups, plus `UndoNotice`, shown where a module was or under a new card set. Route any new way of deleting a module or note through it.
  - `BackgroundSamples.swift`: the bundled background images, their matching colors and the picker grid. Layouts store a sample's name, so don't rename one.
  - `CardSurface.swift`: how a theme or a card's own surface reaches a card, shared by the Island and desktop modules, plus the colored battery readings. A double-size card keeps the usual header, so its contents have `cardExtraHeight` more points of their own to fill. Check a new card at double size too.
  - `ModuleCards.swift`: the desktop card sidebar model, shared readings, card views and native card dragging. Behind a note, cards stay built so the switch back is quick. Only those in `restsInPlace` keep their contents there, so read its rule before adding one.
  - `IslandModule.swift`: the Island's theme and card enums, state, geometry, SwiftUI view, panel and controller.
  - `IslandRest.swift`: the At Rest display styles, their compact content and the settings picker.
  - `IslandPagination.swift`: the clickable page dots for Home card pages, and where a dragged card turns the page.
  - `IslandLive.swift`: transient live notices (such as volume, downloads and sports scores), transfer progress and the system-audio meter.
  - `IslandTray.swift`: the Tray page, dragging files out as copies, and safe file export with optional image conversion.
  - `IslandClipboard.swift`: opt-in, in-memory clipboard history, app exclusions and the Clipboard page.
  - `IslandSelfieCamera.swift`: camera capture, preview, countdown and saving photos to Downloads.
  - `IslandWordClues.swift`: daily puzzles, saved progress and the view for the paused Word Clues card.
  - `DeliveryUpdates.swift`: the EasyPost client for the paused Package Tracker card; its API key stays in memory.
  - `StudioData.swift`: the Stock Watchlist, Unit Converter and System Monitor cards, plus the shared `StudioFeed` HTTP reader.
  - `PhotoCrop.swift`: resolution-independent crop positioning for Photo Frame.
  - `PhotoHoverArea.swift`: hover tracking for photo and Playback controls while the Island is not the key window. In an enlarged card, macOS sends a view's own pointer events only over the card's original size, so any view with its own tracking area also needs `WindowPointerTracking`.
  - `ThemeCrafts.swift`: the `ThemeCraft` themes (Departures and Aqua) and `themeCraft` environment value, their fixed-scale materials, and the Departures split flaps.
  - `ThemeTexture.swift`: `ModuleTheme.materials` lists the themes drawn from a bundled 2172×724 picture. `hasBusyMaterial` gives Island pages without cards a sheet, and `cardShade` sets how far cards quiet the material. `macOS/PremiumMaterials.py` draws Gold Leaf, Crushed Velvet and Damascus Steel (it needs NumPy and Pillow).
  - `AquaTheme.swift`: Aqua's title bars, card edges, buttons, progress and calendar page.
  - `SahurCard.swift`: the Tung Tung Tung Sahur card, its tap counter, sounds and video list.
  - `BoiledSweets.swift`: the match-three board, round session and card. Its sweets, their shadows and the marble are pictures in `Resources/Scenes/`.
  - `SoundMixer.swift`: the mixer's tunes, one shared `AVAudioEngine` and the card. `macOS/MixStems.py` writes `Resources/Stems` and `KitchenTimer.wav`; a tune's stems must keep one exact length.
  - `PocketRadio.swift`: five starter stations plus owner-added HTTPS ones, one shared player and the card. Starting it stops the mixer and beat box, and the reverse.
  - `PaintChips.swift`, `RubberStamps.swift`, `KitchenTimer.swift`: the eyedropper, saved text and wind-up timer cards. The timer is shared and rings without a visible card.
  - `PocketGolf.swift`: nine holes, the fixed-step ball physics, the round and the card. The self-test plays a known solution to every hole, so update it if a hole or the physics changes.
  - `Minefield.swift`, `DiceTray.swift`: the mine board, dice, their sessions and cards.
  - `BeatBox.swift`: the synthesized drums, the step clock that runs on the audio thread, one shared player and the card. The mixer, radio and beat box stop one another.
  - `MoonDial.swift`: the moon card. `MoonReading` in `IslandVisuals.swift` does the math for it and the At Rest display.
  - `HoneyRoad.swift`, `GlimmerBay.swift`: two original games, their rules, sessions and cards. Keep their names, art, text and sounds original. The self-test plays both, so check its assumptions when you change the rules.
  - `GameKit.swift`: synthesized notes, the shared game sound switch and `Path(drawing:)` for fixed artwork.
  - `StackFile.swift`: the read-only HyperCard 2 stack parser, picture unpacking and `StackAction`, which follows only scripts that move between cards. Every offset comes from an untrusted file, so keep every read checked.
  - `StackReader.swift`: draws pages, one shared open stack, the card and its window. `StackSample.all` lists the original samples in `Resources/`: `macOS/PondStack.py` writes `PondNotes.stack` and `macOS/MoreStacks.py` the other three. Settings keep a sample's file name, so don't rename one. The self-test presses every button in them. Don't bundle anyone else's stacks or HyperCard's icons.
  - `QRMaker.swift`: the codes, one shared maker and the card. Wi-Fi details stay in memory; never save the password. The self-test reads finished pictures back.
  - `CalmPictures.swift`: what the picture and drawing cards share: `CalmTimeline`, which redraws 30 times a second and rests while its window is covered (use it for anything that moves, because `TimelineView(.animation)` takes a whole processor core at any rate), `pressing` for drags, `Bitmap` drawing helpers, and saving, copying or framing a picture. Photo Frame gets a copy in `Pictures/` beside the layout.
  - `LavaLamp.swift`, `ZenGarden.swift`, `RainWindow.swift`, `FishTank.swift`: the calm cards, each with testable motion and one shared session. The garden's sand is a height map lit point by point (`SandBed`). `Resources/Scenes/` holds the original 3D pictures of its stones, the tank and the fortune cookie, loaded by `ScenePicture`. A fish's sheet has eight tail strokes across and seven turning angles down. The rain's sound, mixer, radio and beat box stop one another.
  - `FidgetKit.swift`: what the eight fidget cards share: `FidgetToy`, the one toy each card keeps for the whole app, plus their pictures, presses, header and made-up sounds, which follow the small games' sound switch. A toy moves only until it settles.
  - `BubbleWrap.swift`, `NewtonsCradle.swift`, `FidgetSpinner.swift`, `SwitchPanel.swift`, `PinArt.swift`, `WorryBeads.swift`, `MagneticSand.swift`, `Slime.swift`: the fidget cards, each with testable motion. They work in half points, 448 × 280 to a card, as the web app's do. The web app has the same rules and sounds, so change both together. Their original 3D pictures are in `Resources/Scenes/`; the pins, filings and slime are drawn live.
  - `PaintCard.swift`, `PixelPad.swift`, `SpinArt.swift`: the drawing cards. Each keeps one picture for the whole app.
  - `PocketSynth.swift`: notes made on the audio thread, one shared synth and the card. It plays along with the other sounds and lets go of the output when silent.
  - `TipSplitter.swift`, `LuckyBall.swift`, `FortuneCookie.swift`: small cards. The web app has the same answers, fortunes and daily rule, so change both together. Don't call the ball "Magic 8 Ball", which is a trademark. The web app's ball is drawn from the `Eight` pictures in `Resources/Scenes/`, original 3D renders: `EightTurn` has 12 steps of the ball turning over. The Mac card doesn't use them yet.
  - `PuzzleKit.swift`: what the five puzzle cards share: the stored puzzles and drawings in `Resources/Puzzles.json`, saved progress, ordinary-size layouts for double-size cards (`PuzzleScale`) and `PuzzleKeyCatcher`, which takes typing once a square is clicked. It is an unseen text view, because the Island and modules leave every key to one that has the focus.
  - `MiniCrossword.swift`, `Cryptogram.swift`, `MiniSudoku.swift`, `MemoryMatch.swift`, `SlidingTiles.swift`: the puzzle cards, their rules and one shared, saved game each. The web app has the same rules, and the same crossword each day. Sliding Tiles also uses the photos in Photo Frame.
  - `Sky.swift`, `SunClock.swift`, `StarMap.swift`: the sun and stars, worked out on the Mac. `Resources/Sky.json` has the bright stars, star patterns and a place for each time zone; `macOS/SkyData.py` writes it and the web app's `js/skydata.js`. `SkyCity` picks the city from the time zone, or from Weather when its clocks agree, and sends nothing. The web app's `js/sky.js` has the same rules, and both test the same answers, so change both together.
  - `ArtGallery.swift`: the Art Gallery card and one shared tour of the paintings in `Resources/Art`. `macOS/ArtPictures.py` downloads them and writes `art.json` with each one's source (it needs Pillow). Run `macOS/WebExtras.py` after it for the web app's copies. The owner wants only artists in the public domain. For Mondrian and Klee, that means only works published before 1931.
  - `StepSound.swift`: `CardSound`, which lets one card sound play at a time, so add any new looping sound there, and the step clock that `Metronome.swift` and `MusicBox.swift` share. It counts on the audio thread and fades out when stopped. The metronome's case is a picture, and `MetronomeWorks` draws the arm and lamps over it at positions measured from the 3D model. The web app has the same numbers, so change the picture and both together.
  - `ThreePeaks.swift`, `Kaleidoscope.swift`: a solitaire game and mirrored glass, one of each for the whole app. The web app makes the same pattern from the same seed.
  - `Typewriter.swift`: the typewriter's page and its rules, its clacks, one shared machine and the card. Nothing typed is erased: Delete steps back and the next letter prints over the last. The web app has the same rules, and both test the same lines, so change both together. The lettering is Special Elite, in `Resources/Fonts/` and `web/fonts/` with its Apache license, which must stay beside it. `PuzzleKeyCatcher` passes it whole key events through `typed`.
  - `FileFinder.swift`: the Find a File bar, its keyboard handling and results list. `ModuleSearch.swift` does the searching and ranking.
  - `CardPicker.swift`: the New Card Module window, its categories (`CardCategory`), the ready-made `CardSet`s and `ModulePlacement`, which finds free space. A new card needs one category and a 448×280 picture named after its raw value in `Resources/CardPictures`, taken from the real card with sample readings. The self-test fails without either. A set only ever adds modules.
  - `BrowserSession.swift`, `BrowserCard.swift`: the Web Browser card. One shared session owns up to five tabs, and one card at a time holds the live web view. A live page is the only card laid out at its real size instead of being magnified (`livePage` in `ModuleCards.swift`, `cardScale` in `IslandModule.swift`), because a magnified web view is blurry and misses the pointer. Its header and tabs match the usual-size cards beside it, and its favorites are enlarged like any other card's contents. In full screen, `BrowserTopBar` shrinks them to a strip as the page scrolls down. Pages may load only the schemes in `BrowserAddress.allows`. Open tabs (`BrowserTab…` keys) stay out of backups. `Info.plist` allows plain HTTP in web views only.
  - `WhitePaper.swift`: the Bitcoin Whitepaper card. Small cards show the paper's prose, and cards at double size or about as large show the PDF's own pages, cropped to the text. `macOS/WhitePaperText.py` writes `Resources/WhitePaper/paper.json` from the PDF there (it needs Poppler). Keep the PDF and its words unchanged; the self-test compares them.
  - `BhagavadGita.swift`: the Bhagavad Gita card, an original retelling in `Resources/Gita/gita.json`. `Resources/Gita/SOURCES.md` names each painting; use only public-domain ones. Its chapter buttons (`GitaTurns`) are in the header at the usual size, so both headers add them, and the open chapter is shared. The self-test limits how long each line may be.
  - `CardPrompt.swift`: the small form for text that doesn't fit in a card.
  - `SahurPlayer.swift`: the floating TikTok player panel and its web embed.
  - `FirstRunSetup.swift`: the one-page setup for new users, the modules it creates and the menu bar tip after it. It runs only when `ModuleStorage.load()` finds no layout.
  - `Readability.swift`: the Larger text setting, Increase Contrast, and the sizes both change. Use at least 11-point text, `quietText()` instead of `.secondary` and `fadedText()` for lighter ink in cards. `ColumnRow` lays out a row of short labels evenly; use it inside `ViewThatFits`.
  - `KeyboardNavigation.swift`: Tab stops, focus outlines and arrow keys. Card buttons use `.buttonStyle(.card)`, and controls that only drag need `keyAdjustable`. None of it applies on the Island.
  - `SelfTest.swift`: the `--self-test` suite, which uses temporary files and isolated preferences.

### Windows source map

- `windows/DesktopModules/` is the WPF application: `App.cs` owns notification-area menu, lifecycle, layout save, undo, stack/window coordination and preferences. `ModuleWindow.cs` and `FreeTilePanel.cs` own desktop panels/list/grid/free layout. `WindowsShell.cs` contains shell/desktop interop; preserve desktop behavior rather than switching panels to ordinary always-on-top windows.
- `IslandWindow.xaml` and `IslandWindow.xaml.cs` own the three-page dashboard (Home, Tray, Tools), visual states and events. `IslandTools.cs` provides utilities. `Visuals.cs`, `Scratchpad.cs`, `PreviewWindow.cs` provide themes, notes and file preview.
- `CardShelf.cs` and `CardDrag.cs` implement reusable panel cards and native drag/drop. `DesktopModules.Core/ModuleCards.cs` defines the six supported card IDs and normalization/add/reorder rules. `FolderReader.cs` reads linked folders in the background: `ReadFiles` in `ModuleWindow.cs` reads the disk, and `RefreshFiles` only redraws what is already known. The core library also holds `FileMoves.cs`, `FolderSearch.cs`, `ModuleItems.cs`, `ModuleStacks.cs`, `Layout.cs`, `Life.cs`, `PreviewUpdates.cs` (testable, UI-independent logic).
- `PreviewUpdateChecker.cs` coordinates periodic/manual checks and the browser release offer. The core parser validates the architecture-specific installer.
- Version in `windows/DesktopModules/DesktopModules.csproj`. Installer definition: `windows/Installer.iss` (Inno Setup, per-user installation in LocalAppData, no admin elevation required).
- `windows/DesktopModules/Prompt.cs` provides the file search, text entry, damaged-layout recovery, module appearance and color picker dialogs.
- `windows/DesktopModules/SignInStartup.cs` turns **Open at Sign-In** on or off through the current user's Run key. `Installer.iss` removes that value on uninstall.
- `windows/DesktopModules.Core/LayoutRecovery.cs` lists the readable daily backups when `LayoutStore.Load` finds a damaged layout. A copy of the damaged file is always kept.
- `windows/DesktopModules/FirstRunWindow.cs` is the one-page setup for new users. `DesktopModules.Core/FirstRun.cs` decides when it is needed (no saved settings files) and builds its modules.
- `windows/DesktopModules/ModuleScroll.xaml` defines the shared scroll bar styles and the view-switch button template.
- `windows/DesktopModules.Tests/Program.cs` runs the core library checks against a temporary folder.

### Web app source map

`web/` is an installable web app (PWA) of the cards for iPhone. It is plain HTML, CSS and JavaScript modules with no dependencies or build step.

- `js/app.js` owns pages, themes, sheets and card lifecycle; `js/order.js` holds the rules for named pages, which keep up to three cards each in `modules.pages`. A card can be on several pages: the page in view has the card itself, and the others show a still picture of it. `js/workspaces.js` lists the picker's categories and the ready-made workspaces, and a test checks that every card has one category. It also reads the single `modules.cards` list that versions before named pages saved. `js/arrange.js` drags a card by its grip. `js/overview.js` shows every page at once and opens a page's name. Each file in `js/cards/` is one card, with its testable rules exported beside its view. Card sizes in `app.css` are in rem: one rem is ten points of the Mac's 224 × 140 card.
- A phone on its side is `solo` in `app.js`: one card fills the height and the page scrolls up and down between them. A card that can carry on out of view has a `running` hook, which gives its `text` and `stop` for the bar, and `counts` for a countdown. `search` in `js/workspaces.js` ranks what the plus sheet finds; add other words for a new card to `also` there.
- `js/net.js` loads JSON, `js/qr.js` makes QR codes, `js/sound.js` rings the timer and keeps the radio, mixer and beat box to one at a time, and `js/gamekit.js` plays the small games' notes. A new data service must also be listed in the Content-Security-Policy in `index.html` and allow requests from web pages.
- `js/calm.js` runs the moving cards only while they are in view and holds them still with Reduce Motion. `js/keep.js` saves drawings and shares finished pictures. A card that saves a new key needs its shape in `js/backup.js`. A first run shows only `starters` in `app.js`; other cards wait in the picker.
- `js/fidget.js` has the fidget and retro cards' sounds and the loop that draws a toy only while it moves.
- `img/cards/` holds the card picker's pictures. `node web/pictures.mjs` draws them from the cards with sample readings, and needs Playwright. Run it with a card's ID after adding that card or changing how it looks; a test checks that every card has one.
- `extras/` (with `scenes/`, a copy of `Resources/Scenes/`), `js/paperdata.js`, `js/pepedata.js`, `js/gitadata.js`, `sound/knock.wav` and `img/sahur.webp` are made from the Mac app's resources by `macOS/WebExtras.py` (it needs Pillow and Poppler), and a test checks most of them. Files in `extras/` download when a card first needs them. `js/stackfile.js` is the Mac's stack parser and page turning, so change both together, and `js/stackpaint.js` draws the pages. A request with `fresh` in its address skips the kept copies, which Internet Monitor relies on.
- `js/offline.js` is Use offline, in the Themes sheet. It downloads everything in `extras/`, `stems/` and `materials/` that isn't kept yet. `web/release.mjs` lists those files in `js/offlinefiles.js`.
- `stems/` copies `macOS/Resources/Stems`, and a test checks that they match. Each tune downloads when it first plays, not with the app.
- `js/puzzledata.js` is a copy of `macOS/Resources/Puzzles.json`, and a test checks that they match. Its drawings may use only the path commands the Mac reads: M, L, H, V, C, Q, T and Z. `js/puzzles.js` draws them and has `typing`, which opens the phone's keyboard for a grid of squares.
- `js/sky.js`, `js/skydata.js` and `js/place.js` are the sun, the stars and the city that Sun Clock and Star Map share. `js/steps.js` plays notes in step for the metronome and music box.
- `js/ferrydata.js` is a copy of `macOS/Resources/NightFerry.json`, Night Ferry's whole story, and a test checks that they match. Block Escape's boards are `escapes` in `Puzzles.json`, each with its fewest moves, which a test works out again. The Mac versions of the retro cards aren't released yet.
- `js/gistdata.js`, `js/learndata.js` and `js/globedata.js` are copies of `Gist.json`, `Learning.json` and `Globe.json` in `macOS/Resources/`, and a test checks that they match. After editing one, run `python3 macOS/LearningCopies.py`. The Gist's notes are original wording, checked for facts. Keep them so, keep each paragraph to 162 characters so it fits four lines, and don't use the names of published study guides. Every Mate in One puzzle must have exactly one mating move.
- `js/people.js` is what Historical Figures, US Presidents and Canadian PMs share. Their words are in `macOS/Resources/People.json` and 90s Trivia's questions in `Trivia.json`; run `python3 macOS/LearningCopies.py` after editing either. Trivia's daily five go by a question's place in the list, so add new ones at the end, in fives. `macOS/PeoplePictures.json` lists each portrait's Wikimedia Commons file, license, crop and credit, and `macOS/PeoplePictures.py` makes `extras/people/` from downloaded originals (it needs Pillow). Prefer public-domain portraits. Any other needs its credit in both files, and a test checks that. `ModuleBrush.woff2` is a renamed part of Knewave, whose license reserves that name.
- `js/cards/compass.js` turns a card by the phone's heading. An iPhone gives `webkitCompassHeading`, only after a tap each time the app opens, and others an absolute `alpha`. Its pictures in `extras/compass/` are original 3D renders laid over each other, so keep their sizes in `app.css` with them.
- `js/cards/level.js` works out the tilt from `beta` and `gamma`, allowing for how the screen is turned. `extras/level/` holds original 3D renders: the plate without its bubbles, and each bubble as a clear layer over it. `app.css` places the bubbles in the middle of their tubes.
- `js/cards/wayback.js` points to one saved place, kept in `wayback.spot`. It is left out of backups, and only this phone sees it. `js/north.js` works out how far a compass's north is from true north with the World Magnetic Model for 2025, which is meant for use through 2029, so replace its numbers then. `js/cards/tuner.js` finds a note's pitch from the microphone with the YIN method, and never records. `js/cards/magnifier.js` is the Loupe card. Its ID isn't `loupe`, because Paint Chips already styles that class. Each turns its sensor off when its page is left. `extras/wayback/`, `extras/tuner/` and `extras/magnifier/` hold original 3D renders, and `app.css` places the needles and the glass over them.
- `js/pidata.js` is the first 100,000 decimal places of pi, enough to hold every four-digit number. `macOS/PiDigits.py` works them out and writes it. Schrödinger’s Cat follows the real thought experiment: alive and dead until the box is opened, then one or the other. Keep the dead cat free of gore. Its pictures in `extras/cat/` are original 3D renders, and the cat is a CC0 photo, `File:Bailey.jpg` on Wikimedia Commons.
- `js/textures.js` makes ASMR's sounds from noise and small ringing taps, and places them around the listener's head. `extras/asmr/` holds two original 3D pictures of its tray, before and after stroking, from `macOS/TrayPictures.py` (it needs `pip install bpy scipy pillow`). A stroke copies patches of one over the other, so change both together.
- `js/slides.js` makes a card of short talks from one subject's file in `js/slides/`, which holds its `talks` (six or seven slides each) and a moving picture for each slide. `js/slides/tools.js` has what the pictures are drawn with. A picture depends only on the time, so Reduce Motion can hold it still, and must fit both a slide and, as an emblem, the space above a talk's name on a small tile, where `X` is under 120. Names there stay on one line, so keep them as short as “Quantum Mechanics”. Keep a slide's words to 112 characters, so they fit three lines, and check their facts. A new subject needs its own small file in `js/cards/`, a place in the slide cards test and a shape in `js/backup.js`.
- `js/speech.js` reads words aloud for Good Word and Phrase Book, and says so when the phone has no voice for a language.
- `fonts/` holds the typewriter's and the retro cards' lettering. `web/release.mjs` lists it with the app's files, so it works offline.
- `js/backup.js` saves and restores one file with every saved key except the downloaded readings in `passing`. Add any new cache there, and give a new key a check in `shapes` if a bad value would stop its card.
- `js/photos.js` keeps Photo Frame's pictures as JPEGs of up to 1600 pixels in the browser's database (`modules`, `photos`), because `localStorage` is too small. Their order and crops are in `modules.photos`. Removed pictures are deleted the next time the app opens, so Undo still has them. Backups hold them as text in a `photos` list.
- Everything else the owner enters stays in `localStorage` under `modules.` keys. Keep those keys and card IDs stable. Never save a Wi-Fi password.
- `materials/` holds the pictures behind Gold Leaf, Crushed Velvet and Damascus Steel, drawn by `macOS/WebMaterials.py` (it needs NumPy and Pillow) at 2880 pixels square for 3 pixels to a point. Keep that scale, so they stay sharp on the largest iPhones. Each downloads when its theme is picked.
- `sw.js` keeps the app working offline. Run `node web/release.mjs` after any change, or phones keep the old version, then `node --test web/tests/*.mjs`.
- `.github/workflows/pages.yml` publishes `web/` to https://mikeinspace.github.io/DesktopModules/ when a push to `main` changes it. That is separate from a Mac or Windows release, so never use `[preview]` for a web-only change. `[skip ci]` also skips this workflow; run it by hand then.

### Persistence and safety invariants

- Mac: `~/Library/Application Support/Desktop Modules/layout.json`, `Recovery/` (seven daily rotating snapshots), app-domain UserDefaults (`local.desktopmodules.app`) for preferences. Windows: `%LOCALAPPDATA%\Desktop Modules\layout.json`, `island.json`, `themes.json`, `updates.json`, `Recovery\`. Do not edit or delete a live user's stores to test.
- Preserve stable IDs, existing Codable/JSON keys, migration behavior, theme aliases (`ModuleTheme.retired` maps every removed theme to a remaining one; add to it when removing another), hidden/paused card order, notes, saved positions and stack membership. Add optional/defaultable fields for backward compatibility; do not convert saved standalone card panels into a breaking new enum case. Validate imported layouts and retain recovery snapshots. Writes should be atomic when supported.
- **Links are not moves.** First drop into a link-on-first-drop panel links the existing folder (a file links its parent folder); shortcut mode collects references. Dropping into an already linked folder may move real originals. Distinguish center-of-folder move from edge reorder; confirm destructive/move intent, handle conflicts without overwrite, preserve receipts and undo. Tray drops/exports preserve originals; card-only modules must not accept file content or appear in file searches. Card drags copy the card to the destination, not remove it from the Island. Test with temp fixtures only.
- No data exfiltration: clipboard opt-in, camera off until explicitly enabled, local-first notes, network only for intentional live data/update features. Keep permission-denied and offline states usable. Do not log credentials or sensitive content. Layout exports contain references/notes, not backups of linked files.

## 2. Design and interaction rules

**Goal:** compact, polished native utility panels, not a generic dashboard. Respect the owner's reference mockup and the existing interaction model; use actual app renders with sample data to assess proportions. See the public screenshots in `docs/screenshots/` (especially `macos-notch.png`, `macos-island.png`, `macos-card-module.png`, `macos-card-sidebar.png`) and recent changelog. Do not add decorative labels, padding, bevels, or chrome without a reason.

### Island / Notch

- Modes are intentionally distinct: **Automatic** attaches to a fixed physical camera notch and floats on other displays (including the known native-system-Island models); **Notch** attaches to the top edge even without a physical notch; **Island** is detached. Respect actual screen safe area, display scale, menu-bar/fullscreen settings and multi-display placement. The physical camera housing is hardware and cannot be recolored.
- **0.20.32 reference appearance:** on a fixed-notch MacBook, Notch mode shows the theme around both sides of the black camera housing in both states; its collapsed surface continues below the camera with curved shoulders. Island mode is a black, compact, rounded pill beneath the camera when collapsed and expands into the selected theme; Vaporwave floating expanded surface is subdued with a dark overlay. Non-fixed-notch displays keep their existing themed behavior. Calendar/clock accents are white around a physical housing. Do not replace this with a theme-wide black default.
- Measure housing from the gap between `NSScreen.auxiliaryTopLeftArea` and `auxiliaryTopRightArea`; `IslandDisplay` falls back to safe-top × 5.2 when measurement is unavailable. `IslandPlacement.compactWidth` includes themed shoulders plus the user's compact width preference and extra space for live content. Keep logically centered, pixel-aligned placement and camera clearance. Do not hardcode measurements from a screenshot or model ID without hardware evidence.
- Detached shape is a continuous rounded pill, attached shape uses tangent curves into the screen top. Geometry is shared between clipping, rendering and events; preserve shape in transition and both states. No extra bevel/outline on the black pill or attached notch. Some existing panel-style themes intentionally use a subtle border elsewhere. At rest keep content centered; no permanent drag grip or chooser arrow on the collapsed Island. Expand/collapse without jumping on desktop reveal or tab changes; preserve hover, pin, Esc, animation/reduced-motion, drag and accessibility behavior.
- Source geometry baseline: standard collapsed size 210×40 points (Small 178, Large 270); physical camera modifies width. Three equal columns, Medium cards 224×140 points, spacing 10, inset 10, grip size/inset 10, footer 42; the expanded corner radius is the theme's card radius plus the inset (usually 16 + 10 = 26), with no setting for it, while the collapsed Island keeps 17 (Notch) or 20 (Island); default one row, with 1–3 row preference, pagination. Expanded width currently fixed to Medium. Existing saved two-column spans still work; width/span controls are deliberately not exposed. Preserve stable card sizes and footer/content layout rather than resizing the entire Island to fit text or changing page dimensions arbitrarily. Camera, Tray/Clipboard and other special pages have explicit minimum/appropriate heights in the controller.
- Card header: grip top-left, proportional title immediately right, chooser/menu chevron at right. Drag to reorder within grid or copy to desktop shelf; maintain honest drop targets and distinct drag semantics. Don't introduce the old separate Modules dropdown. Keep the weather artwork appropriate to reported conditions, battery green (red for low unplugged), sticky-note notepad, readable analog/digital world clocks, and usable playback controls. Respect built-in card artwork/individual surface overrides.

### Desktop modules and themes

- Panels remain desktop-native, resize cleanly from corners, support snap guides, locking, tab stacks, list/grid/manual icon positioning, and restoration across displays/workspaces. Keep independent per-module notes/cards/themes; a stacked tab selection should not discard another tab's data. Maintain sidebar modes and responsive narrow/wide layout without clipping.
- Standalone card modules omit file browser and Scratchpad, use whole panel and scroll to extra cards. Module header has add/menu actions; cards are responsive and independently reorderable/removable. A card module can exist without a visible Island. Avoid duplicating polling/audio work per card or leaving observers/timers running when hidden/disposed.
- Keep consistent accents, legible contrast, rounded corners and typography across module/Island/card. Native macOS light/dark themes follow their selected appearance rules. Windows retains Graphite; Mac migrates older Graphite to macOS Dark. Do not rename serialized theme/card strings casually.
- **Premium textures are fixed scale.** Walnut, Verde Alpi, Leather, Gold Leaf, Crushed Velvet and Damascus Steel expose more or less of the same grain when resized. `PremiumTextureGrid` uses two pixels per logical point, top-left anchoring, mirrored adjacent tiles. Preserve scale, seam continuity, and anchoring in both AppKit modules and SwiftUI Island. Do not stretch to fill a bounding box.
- Public screenshots should be truthful, crisp and eye-catching: actual rendered UI, sample files/data, consistent theme and state. Clearly label composited or simulated hardware previews; never pass a simulation off as physical-device verification. Private concept images are not automatically public README assets.

## 3. Testing and verification

Work in the existing project's source. Prefer isolated test output under ignored `macOS/build/` / `dist/` or a temporary fixture. Never overwrite the installed copy or production layout just to run QA.

### Mac

Prerequisites: Apple command-line development tools (Swift, macOS 14+ SDK support) and Python 3. The GitHub runner is `macos-15-intel`, because the Apple silicon ones ran out on 2026-12-22; a newer local compiler may accept code that CI rejects.

```sh
# Fast local type-check, from repo root; no output binary or user layout.
xcrun swiftc -typecheck -module-cache-path "$PWD/macOS/module-cache" \
  -target "$(uname -m)-apple-macosx14.0" macOS/Sources/*.swift

# Canonical universal, optimized build; packages resources, runs self-tests,
# creates icon, signs ad hoc by default, and creates dist ZIP.
./macOS/build.sh

# Run tests again against the assembled preview bundle.
"macOS/build/Desktop Modules.app/Contents/MacOS/DesktopModules" --self-test
# Optional isolated native UI test (requires a graphical macOS session).
"macOS/build/Desktop Modules.app/Contents/MacOS/DesktopModules" --card-panel-ui-test

# Create and verify preview DMG.
zsh macOS/package-dmg.sh
```

- `SelfTest.swift` covers layout migration/storage/recovery, move/undo, notes, theme/texture, card layout/drag and Island geometry, provider logic and release parsing. Run it from an assembled app bundle so `Bundle.main` can find the packaged resources. A missing RarePepe catalog can fail the collection checks even when source logic is correct.
- When editing SwiftUI, keep complex modifier chains broken into separate typed computed views (notably `islandContents`, `islandBackground`, `islandWithSurface`, `islandWithIndicators`). Avoid adding type-erasure or extra identity boundaries just to suppress compiler errors. The first 0.20.32 CI attempt failed to type-check a monolithic `body` despite compiling locally; splitting it fixed the build. 0.20.33 hit the same limit in the card grid, along with an untyped `??` chain: give such values explicit types. CI is the final authority across SDKs.
- For appearance work, render an isolated QA app using the real view, test collapsed+expanded and both Notch/Island modes, check all cards at 1–3 rows, verify clipping, hover/pin, keyboard/drag, gradient/texture during resize, default/alternate themes and small/narrow screens. Test physical fixed-notch MacBook at multiple scaled resolutions, external monitor/non-notch, menu bar hide/show, native system Island where available, fullscreen, display changes and desktop reveal. A simulated 190×37-point camera housing is a fixture, not a verified hardware measurement.

### Windows

On a Windows development machine (or GitHub CI) with .NET 10 SDK; use WPF UI only on a graphical Windows session.

```powershell
dotnet run --project windows/DesktopModules.Tests/DesktopModules.Tests.csproj -c Release
dotnet publish windows/DesktopModules/DesktopModules.csproj -c Release -r win-x64 --self-contained true -o dist/win-x64
dotnet dist/win-x64/DesktopModules.dll --ui-self-test
dotnet publish windows/DesktopModules/DesktopModules.csproj -c Release -r win-arm64 --self-contained true -o dist/win-arm64
```

CI exercises UI on x64 and packages both runtimes with Inno Setup 6.4.3. Do not claim a Windows UI test ran when only inspecting source or building on a Mac. Verify fresh install/upgrade, tray menu, clipboard opt-in, panels behind apps, DPI/scaling/multi-display, file move undo, themes, notes/cards, narrow/wide resize and app restart/restore.

## 4. Known bugs, limitations and regression watch

The GitHub issue list was empty for open issues when reviewed. Do not interpret that as zero bugs. Separate reproducible defects, documentation drift, designed limitations, and untested configurations.

| Status | Item / next action |
| --- | --- |
| **Needs hardware verification** | 0.20.32 notch sizing/black detached pill passes geometry and CI checks and real-view simulated previews; no physical notched MacBook validation was recorded. Verify safe-area measurement, colors around the housing, alternate scaling, native system Island models and all display transitions before declaring hardware support flawless. |
| **Feature gap, not a crash** | Windows preview is not full macOS parity. Windows has six panel cards (World Clock, Calculator, Notepad, Battery, System Monitor, Game of Life), supported drag sources, and Home/Tray/Tools; Mac has 74 available dashboard cards, richer notes/themes, additional pages and Mac-specific services. Windows does not implement fixed hardware notch behavior. Prioritize shared core behavior and native Windows equivalents over copying Mac-specific APIs. |
| **Intentional pause** | Word Clues, Package Tracker and Habit Tracker exist in Mac code but are excluded from `IslandDashboardModule.available`. Preserve hidden/paused preferences and saved ordering; don't silently re-enable or advertise them. |
| **External/system limits** | Mac accessory charge availability depends on IOKit/device reporting; playback control needs Automation permission, optional browser detection sees the front tab rather than necessarily the playing tab. Weather/news/BTC/mempool may be unavailable or stale offline. Calendar/reminders, camera, location/audio/screen recording and Bluetooth are permission-dependent. Windows weather is on request, local reminder while Island is open, battery falls back to power status on a desktop. |
| **Privacy / sync / filesystem limits** | Clipboard history can capture sensitive data; opt-in and pause are essential. Mac application exclusions can miss background copies; Windows clipboard is in-memory text (20 entries) and clears on stop/close. Markdown sync transfers plain text while a note is selected, pauses on conflicting edits; attachments are local. Access-date sorting can change after previews. Windows folder moves stay on the same volume; undo skips occupied paths. Do not claim universal sync or file backup. |
| **Release/signing limitation** | Public Mac previews are ad hoc signed, not notarized; Windows previews are not publisher-signed. Daily automatic checks prompt/open the official release; they never auto-install unsigned binaries. Developer ID/Windows signing credentials have not been supplied. Sparkle notarized release support exists but is not the public preview path. |
| **Fixed; watch regressions** | SwiftUI “unable to type-check this expression in reasonable time” on the first 0.20.32 CI attempt (split view chain; successful run above). Old README installer links lagged published releases (always check and update after publication). Premium material stretching on resize fixed in 0.20.30. Standalone card layouts/sidebars previously needed clipping and visibility fixes; keep self-tests and visual checks. |

When debugging, reproduce with a disposable layout and exact OS/architecture, snapshot before modifying behavior, add a test for the underlying rule and record the remaining limitation. Do not “fix” permission failures by granting broad access or weakening release checks. Avoid hardcoding a user's device, title, weather, folder path or UI state.

## 5. Release and GitHub workflow (required)

The workflow is `.github/workflows/build.yml` (**Build desktop apps**). It builds on push/PR/manual dispatch, and publishes a **prerelease only for a push to `main` whose HEAD commit message begins with `[preview] `**. A regular commit is not a new published build. A prerelease needs a unique combined version tag.

1. Confirm repo/branch, upstream HEAD and pending local changes. Do not overwrite unrelated changes or force-push. Some workspace copies lack writable `.git` metadata; if so, compare local baseline blob hashes against the current GitHub files, create the intended commit atomically through the authenticated GitHub connector and update the branch with an expected-head check. Never push a whole scratch checkout or expose auth material.
2. Make the requested changes only, update affected tests, and run appropriate checks from section 3. Verify generated files are excluded (`.gitignore`: builds, module caches, dist, bin/obj); review exact changed source/docs/assets.
3. For a requested preview, bump **only changed platform(s)**: Mac `macOS/Info.plist` `CFBundleShortVersionString` and increment `CFBundleVersion`; Windows `windows/DesktopModules/DesktopModules.csproj` `<Version>`. The combined tag uses both current versions. Add dated/versioned release notes in `docs/CHANGELOG.md` with actual features and limitations. Leave working README download URLs unchanged until the new assets exist.
4. **For Mac changes, compile on GitHub before the release commit.** Once a push is authorized, push the work to a branch first, without `[skip ci]` in its latest commit message. The same workflow runs there with the release compiler and cannot publish, because publishing is limited to `main`. Wait for that commit's `macos` job to pass, then continue. A local build does not replace this step.
5. Commit e.g. `[preview] Improve <feature> (macOS X.Y.Z; Windows A.B.C)` and push to `main` when authorized. For documentation-only changes use a normal commit, optionally `[skip ci]` to avoid rebuilding; do not bump versions or publish a redundant preview.
6. Inspect GitHub Actions for **that commit**. Windows x64/arm64 run core tests and publish self-contained, x64 runs UI self-test, Inno Setup produces installers. Mac runs optimized universal build, self-test, signs ad hoc and creates verified DMG. The `Publish preview archives` job depends on all platforms passing, checks ZIP integrity and generates SHA-256 sums before creating the prerelease. If build fails, inspect failed job logs, fix and retest. If tag was never successfully published, reuse the intended version with a corrected `[preview]` commit; never overwrite a published tag/release casually.
7. Verify workflow conclusion is **success** AND the actual release at `releases/tag/preview-<mac>-win-<win>` exists, is non-draft and points to the tested commit, and all expected release assets have upload state and nonzero size:

   - `Desktop-Modules-macOS.dmg` (universal)
   - `Desktop-Modules-macOS-<mac>.zip`
   - `Desktop-Modules-win-x64-Setup.exe`, `Desktop-Modules-win-arm64-Setup.exe`
   - `Desktop-Modules-Windows-x64-<win>.zip`, `Desktop-Modules-Windows-arm64-<win>.zip`
   - `SHA256SUMS.txt`

8. **Update README homepage installer links** to the newly verified tag (Mac DMG and both Windows Setup EXEs). Prereleases do not reliably resolve through GitHub's stable latest-release shortcut, so keep direct versioned links and the releases page link. Use a separate README-only commit, optionally `[skip ci]`; confirm the remote main page references the correct tag. This is a required step, not optional polish.
9. Report source commit, workflow outcome, release page, appropriate download(s) (portable ZIP when requested), and untested hardware/OS behavior. Never label a queued or failed workflow as released. Do not install on the user's machine unless asked; verify the installed app's executable version after any requested installation.

Latest verified downloads at this baseline (check for newer releases first):
- [Release page](https://github.com/mikeinspace/DesktopModules/releases/tag/preview-0.20.60-win-0.12.5)
- [Mac DMG](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.60-win-0.12.5/Desktop-Modules-macOS.dmg)
- [Windows x64 ZIP](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.60-win-0.12.5/Desktop-Modules-Windows-x64-0.12.5.zip)
- [Windows ARM64 ZIP](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.60-win-0.12.5/Desktop-Modules-Windows-arm64-0.12.5.zip)

### Safe automatic updates and future signed distribution

Public previews query the official GitHub release list with the strictly validated `preview-<mac>-win-<win>` tag and expected uploaded installer; compare platform version, avoid downgrades, and construct an official repository release URL rather than trusting remote body/asset URLs. At most one automatic check per day; manual **Check for Updates…** and opt-out available. Do not replace this with executable download/launch or auto-install while unsigned.

Signed Mac path (not configured for public previews): `macOS/build.sh` accepts `DESKTOP_MODULES_SIGNING_IDENTITY`, `DESKTOP_MODULES_FEED_URL` (HTTPS), and `DESKTOP_MODULES_UPDATE_PUBLIC_KEY` (Sparkle EdDSA public key). It verifies pinned Sparkle 2.10.1 archive, signs the framework/bundle and uses a separate `macOS/build/release` bundle. With a Keychain notarytool profile (`DESKTOP_MODULES_NOTARY_PROFILE`), run `zsh macOS/notarize.sh` to build, submit, staple, validate and repackage the ZIP. Sign the ZIP/generate appcast with Sparkle tools, test signed upgrades before publishing. Keep private keys and identities in approved credential storage; the scripts do not publish the feed. Preview DMG packaging targets the ordinary preview bundle, not the signed release bundle.

Windows signing/automatic installation remains future work requiring a trusted Windows publisher certificate and a verified update mechanism. Obtain the owner's permission and design safe rollback/verification rather than downloading and launching an unsigned installer.

## 6. Suggested next work

1. Verify the revised notch on physical MacBook hardware and capture actual, privacy-safe screenshots; refine only if measured behavior differs from the reference.
2. Expand Windows card/module feature parity gradually using the existing core model and native APIs; preserve file safety and tested layout migrations.
3. When signing certificates are available, add the signed distribution/update pipeline and upgrade/rollback tests. Until then, keep safe download prompts and current manual installation.
