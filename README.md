# Desktop Modules

**Make your desktop yours.** Keep project files, checklists and live cards in modular panels. Switch between lists and thumbnails, group projects in tabs, and open the Island for quick tools and a file tray.

![Desktop Modules on macOS: drag cards from the Island into a file panel or arrange them in a standalone card module](docs/screenshots/macos-cards-showcase.jpg)

*Product showcase composed from macOS screenshots with sample data. [High-resolution social image](docs/media/desktop-modules-cards-X.jpg).*

## Download Desktop Modules

| Download | How to install |
| --- | --- |
| [Download for Mac · Apple silicon and Intel](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.42-win-0.12.2/Desktop-Modules-macOS.dmg) | Open the disk image and drag Desktop Modules to Applications. Requires macOS 14 or later. |
| [Download for Windows 11 · most PCs](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.42-win-0.12.2/Desktop-Modules-win-x64-Setup.exe) | Run the installer, then open Desktop Modules from Start. |
| [Download for Windows 11 · Arm PCs](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.42-win-0.12.2/Desktop-Modules-win-arm64-Setup.exe) | Choose this installer if Settings → System → About lists an Arm-based processor. |

The first time you open the app, one page sets up your desktop: choose a folder to show, whether to add the Island and cards, and a theme. **Skip Setup** starts with two empty modules instead. Choose **New Module…** from the Mac menu bar or Windows notification area to add more. In macOS 0.20.31 and Windows 0.12.0 or later, previews check for updates daily and offer a link to the official release when a newer compatible build is available. Use **Check for Updates…** or turn off **Automatically Check for Updates** in the menu bar or notification area. Preview installation remains manual; signed Mac builds use Sparkle. These preview builds may show a publisher warning. The Mac build is ad hoc signed. Portable ZIPs are also available on the [releases page](https://github.com/mikeinspace/DesktopModules/releases).

[Desktop panels](#desktop-panels) · [Mac dashboard](#mac-dashboard) · [Windows preview](#windows-preview) · [Build from source](#build) · [Release notes](docs/CHANGELOG.md)

![Leather panel with textured tabs, a selected folder, sortable file details and a parchment Scratchpad](docs/screenshots/macos-leather-list.png)

## Desktop panels

**Link a folder** to browse its contents in a panel. Drop a folder onto an empty panel, or drop a file to link its enclosing folder. The first drop leaves the originals in place.

Choose **Use Shortcuts** to collect files from several locations. For example, keep a design brief, exported artwork and a shared folder in one tab. Open **Scratchpad** in the header to add a launch checklist.

On Mac, the sidebar switches between **Scratchpad** and **Cards**. Drag a card by its grip from the expanded Island to the module's sidebar to copy it without removing it from the Island. You can also use **••• → Add Sidebar Card**. Drag a card by its grip to reorder it, or drop it on another module to copy it there. Its chevron can also reorder or remove it. Each module saves its own selection, and narrow panels place cards below the files. Some cards share live data and settings with the Island.

![Design Studio file panel with Calculator and World Clock cards in the sidebar](docs/screenshots/macos-card-sidebar.jpg)

![The same project in Honey with the app icon selected in thumbnail view and the checklist beside it](docs/screenshots/macos-studio-tiles.png)

*In Honey, the thumbnail outline, view switch, active tab and completed tasks use the same amber accent. All screenshots show macOS with sample data.*

### Standalone card modules on Mac

Choose **New Card Module** from the menu bar and select a card, or choose **Empty Card Module…** to start with a named blank panel. These modules have no file browser or Scratchpad. Click **+** or drag a card from the Island to add more cards; drag a card by its grip to reorder it or copy it to another module, and use its menu to remove it. Resize the panel to arrange cards side by side or in a single column, and scroll to reach additional cards. Choose **Double Size** in a card's menu to enlarge it to the space of four; the other cards fill in around it. It needs a panel wide enough for two columns. Cards keep their proportions and grow or shrink together with the panel, leaving any spare room empty. Use the module menu to change its theme, rename, lock or stack it with another module. Standalone cards work even without an Island on the desktop and are saved with your layout.

![Standalone Daily Tools panel with World Clock, Calculator, Game of Life and Blockfall cards](docs/screenshots/macos-card-module.jpg)

| Task | How to do it |
| --- | --- |
| Create a folder or text file | Right-click the file area or open **•••**. Choose **New Folder…** or **New Text File…**. In shortcut mode, choose a save location. |
| Browse and move files | Double-click a linked subfolder. Use the breadcrumbs to go back. Drop on the centre of a folder when **Move into** appears. Drop near the edges to reorder. |
| Check file details | Use the list and grid buttons in the header. List view adds a **Size** column. Wider panels also show modification dates. Folders show a dash for size. |
| Group projects | Choose **Stack With Module**, then drag tabs sideways to reorder. **Control+Tab** switches tabs. Each tab keeps its files, theme and notes. |
| Change the palette | Choose **••• → Appearance… → Theme**. Choose Walnut, Verde Alpi or Leather for a textured header with fixed-scale grain (macOS 0.20.30 or later), or try Abalone and Petri Dish. macOS 0.20.33 adds Riso, Departures, Aqua, Classic, Workbench and Pocket. The Scratchpad follows the theme unless you choose a custom paper colour. |
| Follow the Mac’s appearance | Open **••• → Appearance… → Theme** and select **macOS** for frosted panels with slate accents in light mode and silver in dark mode. Choose **Settings → Modules → Theme gallery** to set the default for new panels. |
| Keep notes handy | Open the scratchpad in the header. Add checklist items, drop in file links or use the colour wheel to change the paper. |
| Find a file | Open **Find a File** from the menu bar or system tray. Choose **Show in Module** to reveal a search result. In macOS 0.20.39 or later, turn on **Find a file from any app with ⌃⌥F** in **Settings → General** to open it anywhere. Type a name, move with **↑** and **↓**, then press **Return** to show the file in its module or **⌘Return** to open it. |

**Moving originals.** Once a folder is linked, dropping files into it moves the originals. Check the drop message before releasing. Shortcut panels ask before moving originals into folders. Use Undo to reverse a move. Layout exports preserve references and notes, so back up the linked files separately.

### Organize your Mac desktop

- **Align panels.** Move a panel by its header or resize it from any corner. Hold Option to ignore alignment guides. Open **Settings → Modules** to change the corner radius or remember each display setup.
- **Fill the screen.** Click the arrows at the end of a module's header, or choose **Enter Full Screen** in its menu. Press **Esc** to return it to its place. Click the Scratchpad's banner to collapse the note. Narrow modules show only the menu item.
- **Group projects.** Choose **Tab Symbol…** or **Choose Tab Image…** to identify a tab. Use **Collapse All Tabs** to keep the group compact as you switch tabs.
- **Switch workspaces.** Save a layout in **Workspaces**, then choose **Assign Workspace to App…**. Activating that app recalls the saved layout. The same menu lets you unlink it.
- **Find recent files.** Choose **Quick Filter → Opened This Week** or **Sort By → Last Opened**. These use filesystem access dates in the current folder or collection. File previews and other apps can change those dates.
- **Use a background image.** Choose **Appearance… → Background style → Image** and click one of the eight images, or **Choose Image…** for your own.
- **Preview a palette.** Choose **Appearance… → Theme → Browse Gallery…** and hover over a swatch. Click to apply it. In **Settings → Modules**, turn on sync to apply shared Island palettes to all panels. This replaces individual panel themes whenever the Island theme changes.
- **Bring something back.** In macOS 0.20.39 or later, removing a module or deleting a note shows **Undo** for 12 seconds. After that, choose **Recently Removed** in the menu bar. It keeps the last 10 for 30 days on this Mac, and **Clear List** forgets them at once.
- **Recover a layout.** Choose **Restore Daily Backup…** to select a local snapshot. The app keeps up to seven rotating snapshots. From macOS 0.20.39, snapshots and **Export Layout…** also hold workspaces, Island and card settings, radio stations, rubber stamps, Island notes and saved themes. Restoring one of these replaces all of that and reopens the app, after saving a recovery copy. Older files still import. Back up the original files separately.

### Scratchpad on Mac

Open **••• → Notes** to create or switch notes, float the current note above other apps, insert a scaled image or preview Markdown headings, emphasis and links. In **Settings → Modules**, you can move checked tasks to the end of the note automatically.

For optional iCloud Drive sync, choose **Notes → Sync Markdown File…**. Save a copy in iCloud Drive, then choose **Open and Sync…** to open it as a new note. A linked Markdown file exchanges plain text every four seconds while that note stays selected and the app is running. Wait for edits to sync before switching notes. If both copies change, the connection stops so you can compare them. Inline images and file links stay local. Use **Stop Markdown Sync** to disconnect.

## Mac dashboard

Choose **Add Dynamic Island** from the menu bar. Hover to expand it, click to pin it and press **Esc** to close it. The first three cards let you control playback, check device batteries and see the forecast.

![Pine Island showing a song in progress, a seven-day Toronto forecast and charge levels for a MacBook, keyboard and mouse](docs/screenshots/macos-island.png)

- **Arrange cards.** Drag a card by its grip. Use the chevron to swap it, choose **Hide this card**, or choose **Double size** to enlarge it to the space of four. Open **Settings → Cards** to restore cards or change a card's theme. The Island grows to two rows while that card's page is open, and each page holds one double-size card. At least one card stays visible.
- **Choose the size.** Under **Settings → Island**, set **Collapsed width** to Small, Medium or Large. The expanded Island always uses Medium width. Choose one to three rows. Swipe across Home or click the page dots to see more cards.
- **Position the Island.** Under **Dynamic Island Settings → Display Mode**, choose **Automatic** to adapt to your display. Choose **Island** to float the dashboard or **Notch** to attach it to the top edge. On a MacBook with a fixed camera housing (macOS 0.20.32 or later), Notch mode wraps the chosen theme around the camera, while Island mode rests as a separate black pill beneath it and expands into your chosen theme.
- **Set the theme.** Open **Settings → Appearance → Island theme**. Choose **macOS** to follow light and dark mode, **macOS Dark** to stay dark, or a palette such as Pine, shown above. You can give the Island and each desktop panel different themes.

![Vaporwave Notch attached to the top edge with Quick Capture, Calculator and World Clock](docs/screenshots/macos-notch.png)

Under **Settings → Island → Live activity**, enable download notices to watch for new files and partial downloads in the Downloads folder. An upcoming supported meeting can show a **Join** button. Hover to expand the Island and use the Playback card to control supported players. If volume notices are enabled, drag the volume bar to adjust compatible output devices.

### What goes on Home?

Choose from 39 cards. The footer also opens Tray, Clipboard, Selfie Camera and Focus.

| Group | Available cards |
| --- | --- |
| Your day | Calendar, Reminders, Notepad, World Clock, Weather, News |
| Files and media | Quick Launch, Downloads, Quick Capture, Photo Frame, Playback, Sound Mixer, Pocket Radio, Beat Box, Stack Reader, Selfie Camera |
| Mac and network | Battery, System Monitor, Internet Monitor |
| Desk tools | Kitchen Timer, Rubber Stamps, Paint Chips, QR Maker, Moon Dial |
| Numbers | Calculator, Unit Converter, BTC Price, mempool.space, Stock Watchlist |
| Games and simulations | Boiled Sweets, Blockfall, Pocket Golf, Minefield, Dice Tray, The Honey Road, Glimmer Bay, Game of Life, Tung Tung Tung Sahur, Rare Pepe of the Day |

**Battery** shows up to four devices when macOS reports their charge. **Internet Monitor** charts traffic across Wi-Fi and Ethernet, including local transfers. Hover over a graph to compare upload and download rates. The optional Wi-Fi name may require Location Services. Click **Latency** to time an HTTPS request to Apple.

**Tray** holds references to files you drop on the Island. Select items and drag them out to copy them. Press Space for Quick Look. **Clipboard** is opt-in each session. Pause it before copying sensitive information. **Focus** offers a 25-minute Pomodoro with a five-minute break.

<details>
<summary>More Mac controls and privacy settings</summary>

- **Reminders** — Right-click the expanded card and choose **New Reminder…**.
- **Navigation** — With the Island focused, use the arrow keys for pages and ⌘1 through ⌘4 for Home, Tray, Clipboard and Selfie Camera. Enable the optional ⌥⌘I shortcut in Settings.
- **Reading and keyboard** — Turn on larger text for modules in **Settings → Appearance**. Panels and cards follow the Mac’s Increase Contrast setting. Press ⌥⌘M to reach a module from any app, Tab to move through it and Esc to go back.
- **At Rest** — Choose a clock, calendar, local weather, BTC ticker or battery display. Playback, Focus and file drops can temporarily take its place.
- **mempool.space** — The card shows projected block medians, the latest mined block and recommended Bitcoin fees in sat/vB. Click a block to open it. The At Rest display shows the next projected median and briefly shows the height when it detects a new block. Both views share a one-minute refresh while visible.
- **Visualizations** — Choose Daylight, Network Traffic, Moon Phase, Audio Spectrum, Oscilloscope, Game of Life or Retro LED Ticker under **At Rest**. With rotation enabled, check the displays to include. Daylight estimates sunrise and sunset for your Weather city. Moon Phase shows approximate illumination. Network Traffic shows downloads in mint and uploads in violet. The ticker scrolls the time, available temperature and BTC price in CAD.
- **Audio displays** — Spectrum and Oscilloscope also appear alongside playing tracks. They use the system audio recording permission and process sound locally. Enable motion for live animation.
- **Playback** — Allow Automation access to control Music, Spotify or VLC. Click the cassette icon in the card header to switch between artwork and a tape label with moving reels. In cassette mode, hover to reveal the controls. Drag the progress knob to seek. Swipe on the compact Island to skip tracks.
- **Sound Mixer** — Choose Dusk, Strut or Drift, press Play and mix its four stems with the faders. It keeps playing when the Island closes. Stop it from the card or the menu bar.
- **Pocket Radio** — Starts with KEXP, WFMU, Radio Swiss Jazz, Classic and Pop. Keys 1 to 3 tune the first three stations. Slide the needle or use the **•••** menu for the rest. The same menu removes stations or adds your own HTTPS stream address, up to eight in all. Nothing connects until you tune in. The station's host can see your IP address while you listen.
- **Paint Chips** — Click **Pick**, then click a color on the screen. Click a chip to copy it. The format button switches between HEX, RGB and HSL. Right-click a chip to remove it.
- **Rubber Stamps** — Click a blank stamp to add text, then press the stamp to copy it. Right-click to edit or clear it. Stamps are saved as plain text, so don't keep passwords there.
- **Kitchen Timer** — Turn the dial clockwise and let go, or use the buttons. It rings even when the Island is closed, but not after the app quits.
- **Beat Box** — Click pads to place kick, snare, hat and clap hits on an eight-step bar, then press Play. The slider sets the tempo and the trash button clears every pad. It keeps playing when the Island closes. Stop it from the card or the menu bar.
- **Pocket Golf** — Drag back from the ball and let go to putt. A longer pull hits harder, and sand slows the ball. A round has nine holes, and your best total is saved.
- **Minefield** — Click a square to dig. Numbers count the mines next to it. Right-click to flag a mine, or turn on **Flag** and click. The first dig is always safe.
- **Dice Tray** — Roll one to five dice. Click a die to hold it for the next roll.
- **Moon Dial** — Shows the moon's phase and the approximate date of the next full moon, worked out on your Mac. Slide to look up to 15 days ahead or back. The picture is drawn as seen from the northern hemisphere.
- **The Honey Road** — Take five beehives 100 miles over the mountains before the first frost. Each day, walk, hurry or let the bees feed, and spend oats, honey and blankets on what you meet. The most hives brought to the valley is saved.
- **Glimmer Bay** — Glims swoop down to steal the harbor's lamps. Move the pointer to steer and click or hold to fire, or use the arrow keys and Space. Clearing a wave wins back a lost lamp. The game pauses when the pointer leaves.
- **QR Maker** — Choose **Link**, **Wi-Fi** or **Note**, then click the text box to fill it in. Scan the code from the screen, or click **Copy picture** to paste it elsewhere. Codes are made on your Mac. The link and note are saved as plain text. The Wi-Fi name and password are forgotten when the app quits, but anyone who scans that code can read them.
- **Stack Reader** — Click **Open** to choose a HyperCard 2 stack, then turn its pages, follow buttons that lead to other cards and read its scripts. **Enlarge** opens a window with search. It opens a sample at first and never changes your files. Other scripts and add-ons don't run, and password-protected stacks, HyperCard 1 stacks, disk images and archives can't be opened. Icons appear only if the file kept them when it was copied.
- **Photo Frame** — Right-click to add photos, pause or resume the slideshow, center a photo or remove it. Hover for navigation and drag a photo to adjust its crop.
- **Weather and News** — Choose a city for the Open-Meteo forecast. Switch news feeds or enter a custom HTTPS RSS feed. Click a headline to open the story.
- **Camera and capture** — Selfie Camera starts off and saves photos to Downloads. Quick Capture saves screenshots under `Pictures/Desktop Modules` and adds them to Tray.
- **Clipboard** — Choose a history limit from 10 to 200 clips. Image capture is optional. App exclusions rely on the active app and can miss background copies. Clearing history also clears pinned clips.

</details>

### Games and simulations

![A round of Boiled Sweets, a running Blockfall game and the Game of Life grid](docs/screenshots/macos-games.png)

- **Boiled Sweets** — Drag a sweet, or click it and then a neighbor, to line up three or more. Each round has 20 moves, and chain reactions score more.
- **Blockfall** — Drag to aim or use the arrow keys. Press Space to drop and P to pause. Fill a ten-cell strip to clear it.
- **Game of Life** — Draw or erase cells, then press Play or advance a single generation. Reset returns to the starting pattern.
- **Rare Pepe of the Day** — A new card appears at local midnight. All 1,774 cards in [Series 1–36](https://rarepepes.com/search/) appear once per shuffle. The catalog and 31 artworks are bundled. Other cards load their original artwork when online. Use **View card** to open the collection entry. Click the heart to save a favourite and right-click it to browse saved cards.
- **Tung Tung Tung Sahur** — Tap the village scene to count taps and hear a wooden knock. The top-left play button opens a floating player with a random clip from a saved selection by [@creativestorydiy](https://www.tiktok.com/@creativestorydiy). Skip, shuffle, pause, mute or unpin the player. If the embed fails, the same pop-up opens the clip on TikTok. Use the page’s own playback controls there. The app retains TikTok cookies and site data between sessions. The arrow opens the clip in your browser. Right-click Play for browser playback or the full TikTok profile. Click the music note to toggle the built-in night loop. Right-click the note to choose a local audio file. The loop stops when you leave the card. The speaker mutes card audio.

## Windows preview

In Windows 0.12.0 or later, choose **New Card Module** from the notification area to create a standalone panel, or use **Module options → Add Sidebar Card** in a file module. Switch the sidebar between Scratchpad and Cards. The first six cards are World Clock, Calculator, Notepad, Battery, System Monitor and Game of Life. Resize a standalone panel to place cards side by side, and reorder or remove them via each card’s menu. Drag a gripped World Clock, Notepad, System or Game of Life heading from the Island, or a card from another module, to copy it into a module. Cards save their selection and card notes independently; their interactive state is not shared with the Island.


The Windows Island has three pages. Choose **Show Island** from the notification-area menu, then click the compact display to expand it. Press **Esc** to collapse it.

| Page | Shortcut while expanded | What you can do |
| --- | --- | --- |
| Home | **Ctrl+1** | Check world clocks, write a note, start a focus timer or check memory usage, uptime and power status. |
| Tray | **Ctrl+2** | Drop files and folders here, then drag them into Explorer to copy them. The originals stay in place. |
| Tools | **Ctrl+3** | Control media, check the weather, set a reminder, manage clipboard history or play Game of Life. |

Tools sends a city to Open-Meteo only when you click **Check weather**. Reminders run while the Island is open. The calendar sets the date for one local reminder. It does not connect to an online calendar.

Clipboard history starts off. **Start history** retains up to 20 text entries in memory and can capture sensitive information. Choose **Stop and clear** or close the Island to erase the list.

Resize a panel from any corner. Turn on **Global Search Shortcut** in the notification-area menu to search your modules from any app with **Ctrl+Alt+F**. **Restore Daily Backup…** opens the saved layout snapshots. From Windows 0.12.2, they also hold Island settings, its note and tray, and saved themes.

In Windows 0.12.2 or later, choose **Open at Sign-In** from the notification-area menu to open Desktop Modules when you sign in. If your saved layout is ever damaged, the app lists your daily backups when it opens so you can restore one or start a new layout.

Use **Island At Rest** to show the clock, calendar or battery level. On a desktop without a battery, the battery display shows power status. A running timer or a file drop temporarily takes over the compact display.

Choose **Island Theme** for the dashboard or **Appearance… → Theme** for a panel. Both include Pine, Wisteria, Merlot and Honey. Graphite remains available on Windows.

- Select a file and press **Space** for a preview. Support depends on the file type and installed Windows providers.
- **Undo Last File Move** restores the latest successful batch in this session. It skips occupied paths. Folder moves stay on the same volume.
- Use **Bring Modules Into View** to recover panels after changing monitors.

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

With a notarytool profile stored in Keychain, set `DESKTOP_MODULES_NOTARY_PROFILE` and run `zsh macOS/notarize.sh` to build, submit, staple, assess and repackage the app. Use the [Sparkle appcast tools](https://sparkle-project.org/documentation/) to sign that ZIP and generate the feed. Test upgrading from an earlier signed build before publishing. This build script does not publish releases.


A push to main with a commit message starting with `[preview] ` requests a GitHub prerelease after the build jobs pass. It includes the ad hoc Mac build, both Windows builds and SHA-256 checksums. Preview archives are separate from the signed Sparkle feed.
