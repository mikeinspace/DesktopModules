# Desktop Modules

Keep project files, shortcuts and a scratchpad together in a desktop panel. Stack projects as tabs, browse linked folders and drop files into place. Open the Island at the top of your screen for quick tools and a temporary file tray.

[Get started](#get-started) · [Desktop panels](#desktop-panels) · [Mac dashboard](#mac-dashboard) · [Windows preview](#windows-preview) · [Build](#build) · [Release notes](docs/CHANGELOG.md)

![Studio module with five project tabs, file sizes and modification dates beside a design checklist](docs/screenshots/macos-studio-list.png)

## Get started

| Platform | Build | First steps |
| --- | --- | --- |
| macOS 14 or later | **0.19.2** · Apple silicon and Intel | Open the Desktop Modules menu in the menu bar. Choose **New Module…** for a panel or **Add Dynamic Island** for the dashboard. |
| Windows 11 preview | **0.10.0** · x64 and ARM64 | Extract the archive, run `DesktopModules.exe` and open the notification-area menu. Choose **Create Desktop Shortcut** for a launcher. |

To try a development build, open a successful [GitHub Actions run](https://github.com/mikeinspace/DesktopModules/actions/workflows/build.yml) and download the artifact for your platform. GitHub requires sign-in for artifact downloads. Local Mac builds use ad hoc signing by default. You can also [build from source](#build).

## Desktop panels

**Start with a folder or a collection of shortcuts.** Drop a folder onto an empty panel to link it. Dropping a file first links its enclosing folder. The first drop leaves the originals in place. Choose **Use Shortcuts** instead to collect items from different locations.

![Vaporwave module with folders, image thumbnails and a matching scratchpad](docs/screenshots/macos-studio-tiles.png)

| Task | How to do it |
| --- | --- |
| Create a folder or text file | Right-click the file area or open **•••**. Choose **New Folder…** or **New Text File…**. In shortcut mode, choose a save location. |
| Browse and move files | Double-click a linked subfolder. Use the breadcrumbs to go back. Drop on the centre of a folder when **Move into** appears. Drop near the edges to reorder. |
| Check file details | Switch to list view for a separate **Size** column. Wider panels also show modification dates. Folders show a dash for size. |
| Group projects | Choose **Stack With Module**, then drag tabs sideways to reorder. **Control+Tab** switches tabs. Each tab keeps its files, theme and notes. |
| Change the palette | Choose **••• → Appearance… → Theme**. Pine and Merlot use dark backgrounds. Wisteria and Honey use light backgrounds. The Scratchpad follows the theme unless you choose a custom paper colour. |
| Follow the Mac’s appearance | Open **••• → Appearance… → Theme** and select **macOS** for frosted panels with slate accents in light mode and lavender in dark mode. Choose **Settings → Modules → Theme** to set the default for new panels. |
| Keep notes handy | Open the scratchpad in the header. Add checklist items, drop in file links or use the colour wheel to change the paper. |
| Find a file | Open **Find a File** from the menu bar or system tray. Choose **Show in Module** to reveal a search result. |

**Moving originals.** Once a folder is linked, dropping files into it moves the originals. Check the drop message before releasing. Shortcut panels ask before moving originals into folders. Use Undo after a move. Layout exports preserve references and notes, so back up the linked files separately.

On Mac, double-click a panel header to collapse it. Use smart rules to filter by name, kind, Finder tag or date. Save panel positions, tab groups and collapsed states under **Workspaces**.

## Mac dashboard

![Floating Island with Notepad, World Clock, four batteries, Quick Capture, Calculator and Pixel Garden](docs/screenshots/macos-island.png)

Choose **Add Dynamic Island** from the menu bar. Hover to open it, click to pin it and press **Esc** to close it. Home starts with Playback, Battery and Weather. The screenshots show custom layouts with sample data.

- **Arrange cards.** Drag a card by its grip. Use the chevron to swap it or choose **Hide this card**. Open **Settings → Cards** to restore cards, give a card two columns or change its theme. At least one card stays visible.
- **Choose the size.** Under **Settings → Island**, set **Collapsed width** and **Expanded width** independently to Small, Medium or Large. Choose one to three rows. Swipe across Home or click the page dots to see more cards.
- **Choose a display mode.** In **Dynamic Island Settings → Display Mode**, Automatic attaches to a fixed notch, floats below the menu bar on 2026 PROLED MacBook Pro displays, and floats near the top on ordinary displays. Island and Notch override Automatic. Existing display choices are preserved.
- **Choose an Island theme.** Under **Settings → Appearance → Island theme**, choose Default, Vaporwave, Deep Ocean, Pine, Wisteria, Merlot, Honey, macOS, macOS Dark or Custom. The **macOS** theme follows the system appearance in both the collapsed and expanded Island. Choose **macOS Dark** to keep a dark appearance independently of the system. Desktop panels keep their own theme selections. The **Default** button beside the corner radius restores its original value.

![Vaporwave Notch attached to the top edge with Quick Capture, Calculator and World Clock](docs/screenshots/macos-notch.png)

### What goes on Home?

Choose from 25 cards. The footer also opens Tray, Clipboard, Selfie Camera and Focus.

| Group | Available cards |
| --- | --- |
| Your day | Calendar, Reminders, Notepad, World Clock, Weather, News |
| Files and media | Quick Launch, Downloads, Quick Capture, Photo Frame, Playback, Selfie Camera |
| Mac and network | Battery, System Monitor, Internet Monitor |
| Numbers | Calculator, Unit Converter, BTC Price, mempool.space, Stock Watchlist |
| Games and simulations | Pixel Garden, Blockfall, Game of Life, Tung Tung Tung Sahur, Rare Pepe of the Day |

**Battery** shows up to four devices when macOS reports their charge. **Internet Monitor** charts traffic across Wi-Fi and Ethernet, including local transfers. Hover over a graph to compare upload and download rates. The optional Wi-Fi name may require Location Services. Click **Latency** to time an HTTPS request to Apple.

**Tray** holds references to files you drop on the Island. Select items and drag them out to copy them. Press Space for Quick Look. **Clipboard** is opt-in each session. Pause it before copying sensitive information. **Focus** offers a 25-minute Pomodoro with a five-minute break.

<details>
<summary>More Mac controls and privacy settings</summary>

- **Navigation** — With the Island focused, use the arrow keys for pages and ⌘1 through ⌘4 for Home, Tray, Clipboard and Selfie Camera. Enable the optional ⌥⌘I shortcut in Settings.
- **At Rest** — Choose a clock, calendar, local weather, BTC ticker or battery display. Playback, Focus and file drops can temporarily take its place.
- **mempool.space** — The card shows projected block medians, the latest mined block and recommended Bitcoin fees in sat/vB. Click a block to open it. The At Rest display shows the next projected median and briefly shows the height when it detects a new block. Both views share a one-minute refresh while visible.
- **Visualizations** — Choose Daylight, Network Traffic, Pixel Garden, Moon Phase, Audio Spectrum, Oscilloscope, Game of Life or Retro LED Ticker under **At Rest**. With rotation enabled, check the displays to include. Daylight estimates sunrise and sunset for your Weather city. Moon Phase shows approximate illumination. Network Traffic shows downloads in mint and uploads in violet. The ticker scrolls the time, available temperature and BTC price in CAD.
- **Audio displays** — Spectrum and Oscilloscope also appear alongside playing tracks. They use the system audio recording permission and process sound locally. Enable motion for live animation.
- **Playback** — Allow Automation access to control Music, Spotify or VLC. Drag the progress knob to seek. Swipe on the compact Island to skip tracks.
- **Photo Frame** — Right-click to add photos, pause or resume the slideshow, center a photo or remove it. Hover for navigation and drag a photo to adjust its crop.
- **Weather and News** — Choose a city for the Open-Meteo forecast. Switch news feeds or enter a custom HTTPS RSS feed. Click a headline to open the story.
- **Camera and capture** — Selfie Camera starts off and saves photos to Downloads. Quick Capture saves screenshots under `Pictures/Desktop Modules` and adds them to Tray.
- **Clipboard** — Choose a history limit from 10 to 200 clips. Image capture is optional. App exclusions rely on the active app and can miss background copies. Clearing history also clears pinned clips.

</details>

### Games and simulations

![Pixel Garden in bloom, a running Blockfall game and the Game of Life grid](docs/screenshots/macos-games.png)

- **Pixel Garden** — Water once a day and harvest after three watering days. Missed days keep your progress. Click the landscape to choose seeds and decorations.
- **Blockfall** — Drag to aim or use the arrow keys. Press Space to drop and P to pause. Fill a ten-cell strip to clear it.
- **Game of Life** — Draw or erase cells, then press Play or advance a single generation. Reset returns to the starting pattern.
- **Rare Pepe of the Day** — A new card appears at local midnight. All 31 bundled [Series 1 collectibles](https://pepe.wtf/sets/Series-1) appear once per shuffle. Use **View card** to open the collection entry. Click the heart to save a favourite and right-click it to browse saved cards.
- **Reminders** — Right-click the expanded Reminders card to choose “New Reminder…”.
- **Tung Tung Tung Sahur** — Tap the village scene to count taps and hear a wooden knock. The top-left play button opens a floating player with a random clip from a saved selection by [@creativestorydiy](https://www.tiktok.com/@creativestorydiy). Skip, shuffle, pause, mute or unpin the player. If a clip fails to load, retry or open it in your browser. Right-click Play for browser playback or the full TikTok profile. Click the music note to toggle the built-in night loop. Right-click the note to choose a local audio file. The loop stops when you leave the card. The speaker mutes card audio.

## Windows preview

Choose **Show Island** from the notification-area menu to add a compact clock. Click to expand it, then press Escape to collapse it. Use **Island At Rest** to choose Clock, Calendar or Battery. A desktop without a battery shows its power status. An active Focus session or a file drop temporarily replaces the compact display.

- Press **Ctrl+1** for Home and **Ctrl+2** for Tray while the expanded Island has focus. Home includes World Clock, Notepad, Focus, memory usage, uptime and power status.
- Drag an item from Tray to Explorer to copy it. The original stays in place.
- Choose **Island Theme** for the dashboard or **Appearance… → Theme** on a panel. Both include Pine, Wisteria, Merlot and Honey. Graphite remains available on Windows.
- Use the list and grid buttons in the header to switch views. The selected button, active tab and file outlines use the theme accent.

- Select a file and press Space for a preview. Support depends on the file type and installed Windows providers.
- **Undo Last File Move** restores the latest successful batch in this session. It skips occupied paths. Folder moves stay on the same volume.
- Use **Bring Modules Into View** to recover panels. Test virtual desktops, mixed display scaling and external drives on your PC.

The Windows archives include the .NET runtime. All screenshots on this page show macOS.

## Build

### Windows

Use the .NET 10 SDK. The GitHub Actions workflow builds and packages x64 and ARM64.

```powershell
dotnet run --project windows/DesktopModules.Tests/DesktopModules.Tests.csproj -c Release
dotnet publish windows/DesktopModules/DesktopModules.csproj -c Release -r win-x64 --self-contained true -o dist/win-x64
```

### macOS

Desktop Modules appears in the Dock by default. Use **Show in Dock** in the menu bar menu to change this. Clicking its Dock icon brings back modules that you’ve hidden.

On a Mac with Apple command-line development tools and Python 3, run `./macOS/build.sh`. The app archive appears under `dist`.

Set `DESKTOP_MODULES_SIGNING_IDENTITY` to a code-signing identity in your Keychain to sign successive builds with the same identity. Local builds use ad hoc signing by default.

Each platform stores its own local layout and notes.

### Release builds

Local builds require no updater credentials. A release build with Sparkle requires an existing Developer ID Application identity in the Keychain, an HTTPS appcast and the public EdDSA key matching the release signing key. Set `DESKTOP_MODULES_SIGNING_IDENTITY`, `DESKTOP_MODULES_FEED_URL` and `DESKTOP_MODULES_UPDATE_PUBLIC_KEY` before running `macOS/build.sh`. Keep private keys outside the repository. The build verifies the pinned Sparkle archive and produces a separate bundle under `macOS/build/release`.

Before distribution, notarize the app, staple the ticket and repackage it. Use the [Sparkle appcast tools](https://sparkle-project.org/documentation/) to sign that ZIP and generate the feed. Test upgrading from an earlier signed build before publishing. This build script does not publish releases.
