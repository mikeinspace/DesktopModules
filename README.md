# Desktop Modules

**Make your desktop yours.** Desktop Modules puts your folders, notes and live cards in panels on the desktop. Group projects in tabs, fill the screen with one, or open the Island for quick tools and a file tray. It runs natively on macOS and Windows, and your layout stays on your computer. Many of the cards also come as a [web app for iPhone](#web-app-for-iphone).

![The Island above a file module with cards in its sidebar, next to a module made only of cards](docs/screenshots/macos-cards-showcase.jpg)

*Composed from macOS screenshots with sample data. [Larger version](docs/media/desktop-modules-cards-X.jpg).*

## Download

| Download | How to install |
| --- | --- |
| [Mac · Apple silicon and Intel](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.60-win-0.12.5/Desktop-Modules-macOS.dmg) | Open the disk image and drag Desktop Modules to Applications. Requires macOS 14 or later. |
| [Windows 11 · most PCs](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.60-win-0.12.5/Desktop-Modules-win-x64-Setup.exe) | Run the installer, then open Desktop Modules from Start. |
| [Windows 11 · Arm PCs](https://github.com/mikeinspace/DesktopModules/releases/download/preview-0.20.60-win-0.12.5/Desktop-Modules-win-arm64-Setup.exe) | Choose this installer if **Settings → System → About** lists an Arm-based processor. |
| [iPhone · web app](https://mikeinspace.github.io/DesktopModules/) | Open the link in Safari, tap Share and choose **Add to Home Screen**. |

The Mac and Windows downloads are preview builds. The Mac app is ad hoc signed and not notarized, and the Windows app has no publisher signature, so your system may show a warning. Portable ZIPs and checksums are on the [releases page](https://github.com/mikeinspace/DesktopModules/releases).

The first time you open the app, one page sets up your desktop: choose a folder to show, whether to add the Island and cards, and a theme. Linking the folder moves no files. **Skip Setup** starts with two empty modules instead. To add more, choose **New Module…** from the Mac menu bar or the Windows notification area.

The app checks for updates once a day and links to the release page. You install each update yourself. Turn this off with **Automatically Check for Updates** in the same menu.

[File modules](#file-modules) · [Card modules](#card-modules-on-mac) · [The Island](#the-island-on-mac) · [Cards](#cards) · [Windows](#windows-preview) · [iPhone](#web-app-for-iphone) · [Build](#build) · [Release notes](docs/CHANGELOG.md)

### New in recent releases

- **Switching a module between Scratchpad and Cards** is quicker.
- **Metronome and Boiled Sweets** look more realistic, with a polished wooden metronome and glossy sweets that shatter when matched.
- **Moving cards**, such as Fish Tank and Lava Lamp, use about a third of the processor time they did.
- **Eight fidget cards** have no goal: Bubble Wrap, Newton's Cradle, Fidget Spinner, Switch Panel, Pin Art, Worry Beads, Magnetic Sand and Slime.
- **Pocket Radio** has ivory keys that light up and stay in place.
- **Art Gallery** fills a card with paintings by nine artists, from Leonardo da Vinci to Paul Klee.
- **Typewriter** is a card you type on, with a bell and a black or red ribbon.
- **Zen Garden, Fish Tank and Fortune Cookie** look more realistic.
- **Bhagavad Gita** retells its 18 chapters in plain words, with old Indian paintings.
- **Six more cards** work offline: Sun Clock, Star Map, Metronome, Music Box, Three Peaks and Kaleidoscope.
- **Five puzzle cards** work offline: Mini Crossword, Cryptogram, Mini Sudoku, Memory Match and Sliding Tiles.
- **Bitcoin Whitepaper** is a card for reading Satoshi Nakamoto's paper.
- **Web Browser** is a card with live pages and up to five tabs.
- **Double-size cards** take the space of four, and their headers now line up with the cards beside them.
- **Card Sets** and a picture of every card make it quicker to start a card module.
- **Three premium themes**, Gold Leaf, Crushed Velvet and Damascus Steel, work for modules and the Island.
- **Full screen** works for any module.
- **Find a File** is a search bar you can open from any app.
- **Undo** brings back a removed module or a deleted note.

Those cards, the puzzles and Bitcoin Whitepaper are in the iPhone web app too. The rest are only on the Mac. The [release notes](docs/CHANGELOG.md) list every change.

## File modules

![A Leather module with textured tabs, sortable file details and a parchment Scratchpad](docs/screenshots/macos-leather-list.png)

**Link a folder** to browse it on your desktop. Drop a folder onto an empty module, or drop a file to link the folder it is in. This first drop leaves the originals where they are.

**Collect shortcuts** instead if your files live in several places. Choose **Use Shortcuts** in the module's **•••** menu, then add a brief, some artwork and a shared folder to the same module.

> **Moving originals.** Once a folder is linked, dropping files into its module moves the originals there. Check the drop message before you let go. Shortcut modules ask before moving originals into folders. **Undo Last File Move** reverses a move.

![The same project in Honey, with a poster selected in thumbnail view and a checklist beside it](docs/screenshots/macos-studio-tiles.png)

| Task | How to do it |
| --- | --- |
| Create a folder or text file | Right-click the file area or open **•••**, then choose **New Folder…** or **New Text File…**. A shortcut module asks where to save it. |
| Browse and move files | Double-click a subfolder to open it and use the breadcrumbs to go back. Drop on the center of a folder when **Move into** appears, or near its edge to reorder. |
| Check file details | Use the list and grid buttons in the header. List view adds a **Size** column, and wider modules also show dates. |
| Group projects | Choose **Stack With Module**, then drag tabs sideways to reorder them. **Control-Tab** switches tabs. Each tab keeps its own files, theme and notes. |
| Keep notes handy | Open the **Scratchpad** from the header. Add checklist items, drop in file links or use the color wheel to change the paper. |
| Change the theme | Choose **••• → Appearance… → Theme**. |
| Find a file | Choose **Find a File…** from the menu bar or notification area. |

### Cards beside your files

On the Mac, a file module's sidebar switches between **Scratchpad** and **Cards**. Drag a card by its grip from the expanded Island to copy it there, or choose **••• → Add Sidebar Cards…**. Drag the grip to reorder cards or to copy one to another module. Each module saves its own cards, and narrow modules place them below the files.

![A Wisteria module with Playback and Calculator cards in its sidebar](docs/screenshots/macos-card-sidebar.png)

### Find a file

Type part of a name to search your modules. On the Mac, press **Return** to show the file in its module or **⌘Return** to open it. To use the bar from any app, turn on **Settings → General → Find a file from any app with ⌃⌥F**.

![The Find a File bar listing five matches with the module each one is in](docs/screenshots/macos-find-a-file.png)

### Full screen on Mac

Click the arrows at the end of a module's header, or choose **Enter Full Screen** in its menu. Narrow modules show only the menu item. Icons and cards grow to use the space, and the date and time appear at the top right. Click the Scratchpad's banner to collapse the note, and press **Esc** to return the module to its place.

![A file module filling the screen with the Ridgeline background, a note and two cards](docs/screenshots/macos-full-screen.jpg)

### Themes and backgrounds on Mac

![The same module in the Gold Leaf, Crushed Velvet, Damascus Steel and Leather themes](docs/screenshots/macos-premium-themes.jpg)

![The same module in the Aqua, Departures, Wisteria and Vaporwave themes](docs/screenshots/macos-themes.jpg)

- **Choose a theme.** There are 18, from textured Walnut, Leather, Gold Leaf and Damascus Steel to Aqua and the split-flap Departures. Choose **Theme → Browse Gallery…** and hover over a swatch to preview it. The Scratchpad follows the theme unless you pick your own paper color.
- **Follow the Mac's appearance.** The **macOS** theme switches between light and dark. **Settings → Modules → Theme gallery** sets the theme for new modules.
- **Use a background image.** Choose **Appearance… → Background style → Image** and click one of the eight images, or **Choose Image…** for your own.
- **Match everything.** In **Settings → Modules**, turn on **Sync all panels to the Island theme**. It replaces individual module themes whenever the Island theme changes.

### Organize your Mac desktop

- **Align modules.** Move a module by its header or resize it from any corner. Hold **Option** to ignore the guides. **Settings → Modules** sets the corner radius and can remember positions for each display setup.
- **Place icons freely.** Choose **Freely Place Icons** in the module menu to put thumbnails where you like.
- **Label tabs.** Choose **Tab Symbol…** or **Choose Tab Image…**. **Collapse All Tabs** keeps a group compact as you switch.
- **Switch workspaces.** Save a layout in **Workspaces**, then choose **Assign Workspace to App…** to recall it whenever you switch to that app.
- **Find recent files.** Choose **Quick Filter → Opened This Week** or **Sort By → Last Opened**. File previews and other apps can change these dates.
- **Bring something back.** Removing a module or deleting a note shows **Undo** for 12 seconds. After that, **Recently Removed** in the menu bar keeps the last 10 for 30 days on this Mac. **Clear List** forgets them at once.
- **Recover a layout.** The app keeps up to seven daily backups. **Restore Daily Backup…** and files from **Export Layout…** bring back modules, workspaces, Island and card settings, radio stations, rubber stamps, notes and saved themes. Restoring one replaces all of that and reopens the app, after saving a recovery copy. Backups hold links to your files, not the files themselves, so back those up separately.

### Scratchpad on Mac

Open **••• → Notes** to create or switch notes, float the current note above other apps, insert an image or preview Markdown. **Settings → Modules** can move checked tasks to the end of the note.

To sync a note through iCloud Drive, choose **Notes → Sync Markdown File…**. Save a copy in iCloud Drive, then choose **Open and Sync…** to open it as a new note. Plain text syncs every four seconds while that note is selected and the app is running, so wait for edits to sync before switching notes. If both copies change, syncing stops so you can compare them. Images and file links stay local. **Stop Markdown Sync** disconnects the file.

### Reading and keyboard on Mac

Turn on **Settings → Appearance → Larger text in modules** to enlarge text by about a fifth and cards by about a seventh. The Island keeps its size. With **Increase Contrast** on in System Settings, panels and cards get stronger outlines and text.

Press **⌥⌘M** in any app to move the keyboard to a module, and again for the next one. **Tab** moves through its buttons, files and cards, **Return** opens or presses, **Control-Return** opens a menu, and **Esc** goes back. While this is on, ⌥⌘M no longer minimizes every window in other apps. You can turn it off in **Settings → General**.

## Card modules on Mac

Choose **New Card Module…** from the menu bar, click the cards you want and choose **Create Module**. The tabs group the cards by category, and the search looks through all of them. **Start Empty…** makes a blank one. Card modules have no files or Scratchpad, and they work without the Island.

To start from a ready-made group, switch to **Card Sets** and choose Focus, Unwind, Markets, Play, Travel or Studio. A set arrives as a new module in free space and nothing you have arranged moves. **Undo** shows for a few seconds. Play comes as two tabs.

![A Deep Ocean card module with Weather at double size and World Clock, Playback, Calculator, Kitchen Timer and Battery around it](docs/screenshots/macos-card-module.png)

- **Add cards.** Click **+** and pick one or more, or drag a card from the Island or another module.
- **Resize them together.** Cards keep their proportions and grow or shrink with the module. When there are too many to fit, they scroll.
- **Make one bigger.** Choose **Double Size** in a card's menu to give it the space of four. The module needs room for two columns.
- **Arrange them.** Drag a card's grip to reorder it. Use its menu to remove it.

![A light card module with a live web page at double size, and Notepad, Weather and other cards around it](docs/screenshots/macos-web-browser.png)

Card modules can be themed, locked, stacked in tabs and shown in full screen like any other module.

## The Island on Mac

Choose **Add Dynamic Island** from the menu bar. Hover to expand it, click to pin it and press **Esc** to close it. It opens with playback, battery and weather cards.

![A Pine Island showing a song, a seven-day Toronto forecast and charge levels for a MacBook, keyboard and mouse](docs/screenshots/macos-island.png)

- **Arrange cards.** Drag a card by its grip. To move it to another page, hold it at the Island's left or right edge or over a page dot until the page turns, or choose **Move to page** from its chevron. The other cards shift along to make room. The chevron also lets you swap it, choose **Hide this card** or choose **Double size**. The Island grows to two rows while a page with a double-size card is open, and each page holds one. Use **Settings → Cards** to restore cards or change a card's theme.
- **Choose the size.** **Settings → Island** sets the collapsed width and one to three rows of cards. Swipe across Home or click the page dots to see more.
- **Position it.** Under **Dynamic Island Settings → Display Mode**, **Island** floats and **Notch** attaches to the top edge. **Automatic** chooses for your display. On a MacBook with a camera notch, Notch mode wraps the theme around the camera. Island mode rests as a black pill below it and expands into your theme.
- **Set the theme.** Open **Settings → Appearance → Island theme**. The Island and each module can have different themes.

![A Vaporwave Island in Notch mode with Quick Capture, Calculator and World Clock](docs/screenshots/macos-notch.png)

The footer opens four more pages:

- **Tray** holds references to files you drop on the Island. Select items and drag them out to copy them, or press **Space** for Quick Look.
- **Clipboard** keeps a history only after you turn it on, each session. Pause it before copying sensitive information.
- **Selfie Camera** starts off and saves photos to Downloads.
- **Focus** offers a 25-minute Pomodoro with a five-minute break.

<details>
<summary>More Island controls and privacy settings</summary>

- **Keyboard** — With the Island focused, use the arrow keys for pages and ⌘1 through ⌘4 for Home, Tray, Clipboard and Selfie Camera. You can turn on ⌥⌘I in **Settings → General** to toggle the Island.
- **At Rest** — Choose what the collapsed Island shows: a clock, calendar, local weather, BTC ticker, mempool.space, battery, Daylight, Network Traffic, Moon Phase, Audio Spectrum, Oscilloscope, Game of Life or Retro LED Ticker. With rotation on, check the displays to include. Playback, Focus and file drops can temporarily take its place.
- **Display details** — Daylight estimates sunrise and sunset for your Weather city. Network Traffic shows downloads in mint and uploads in violet. The ticker scrolls the time, temperature and BTC price in CAD.
- **Audio displays** — Spectrum and Oscilloscope also appear alongside playing tracks. They need the system audio recording permission and process sound on your Mac.
- **Live activity** — Under **Settings → Island → Live activity**, turn on notices for downloads, volume, charging, AirPods, upcoming events and live scores. An upcoming supported meeting can show a **Join** button. Drag the volume bar to adjust compatible outputs.
- **Clipboard** — Choose a history limit from 10 to 200 clips. Images are optional. App exclusions rely on the active app and can miss background copies. Clearing history also clears pinned clips.
- **Quick Capture** — Screenshots are saved under `Pictures/Desktop Modules` and added to Tray.

</details>

## Cards

There are 74 cards on the Mac. Each one works on the Island, in a file module's sidebar or in a card module.

| Group | Available cards |
| --- | --- |
| Everyday | Weather, World Clock, Calendar, Reminders, Notepad, Kitchen Timer, Calculator, Unit Converter, Tip Splitter, News, Web Browser |
| Mac | Battery, System Monitor, Internet Monitor, Quick Launch, Downloads, Quick Capture, Selfie Camera, Stack Reader |
| Money | BTC Price, mempool.space, Stock Watchlist, Bitcoin Whitepaper |
| Music | Playback, Sound Mixer, Pocket Radio, Beat Box, Pocket Synth, Metronome, Music Box |
| Games | Boiled Sweets, Blockfall, Pocket Golf, Minefield, Dice Tray, The Honey Road, Glimmer Bay, Mini Crossword, Cryptogram, Mini Sudoku, Memory Match, Sliding Tiles, Three Peaks, Lucky 8 Ball, Fortune Cookie, Tung Tung Tung Sahur, Rare Pepe of the Day |
| Create | Photo Frame, Paint Chips, Paint, Pixel Pad, Spin Art, Typewriter, QR Maker, Rubber Stamps |
| Calm | Moon Dial, Sun Clock, Star Map, Kaleidoscope, Art Gallery, Game of Life, Lava Lamp, Zen Garden, Rain Window, Fish Tank, Bhagavad Gita |
| Fidget | Bubble Wrap, Newton's Cradle, Fidget Spinner, Switch Panel, Pin Art, Worry Beads, Magnetic Sand, Slime |

![Sound Mixer, Pocket Radio, Kitchen Timer, QR Maker, Paint Chips and Moon Dial on a two-row Island](docs/screenshots/macos-tools.png)

![Bitcoin Whitepaper at double size, showing a page of the paper beside BTC Price and mempool.space](docs/screenshots/macos-whitepaper.png)

<details>
<summary>How each card works</summary>

- **Battery** — Shows up to four devices when macOS reports their charge.
- **Internet Monitor** — Charts traffic across Wi-Fi and Ethernet, including local transfers. Hover over a graph to compare rates. The optional Wi-Fi name may need Location Services. Click **Latency** to time a request to Apple.
- **Reminders** — Right-click the card and choose **New Reminder…**.
- **mempool.space** — The card shows projected block medians, the latest mined block and recommended Bitcoin fees in sat/vB. Click a block to open it. The At Rest display shows the next projected median and briefly shows the height when it detects a new block. Both views share a one-minute refresh while visible.
- **Playback** — Allow Automation access to control Music, Spotify or VLC. Click the cassette icon in the card header to switch between artwork and a tape label with moving reels. In cassette mode, hover to reveal the controls. Drag the progress knob to seek. Swipe on the compact Island to skip tracks.
- **Sound Mixer** — Choose Dusk, Strut or Drift, press Play and mix its four stems with the faders. It keeps playing when the Island closes. Stop it from the card or the menu bar.
- **Pocket Radio** — Starts with KEXP, WFMU, Radio Swiss Jazz, Classic and Pop. Keys 1 to 3 tune the first three stations. Slide the needle or use the **•••** menu for the rest. The same menu removes stations or adds your own HTTPS stream address, up to eight in all. Nothing connects until you tune in. The station's host can see your IP address while you listen.
- **Paint Chips** — Click **Pick**, then click a color on the screen. Click a chip to copy it. The format button switches between HEX, RGB and HSL. Right-click a chip to remove it.
- **Rubber Stamps** — Click a blank stamp to add text, then press the stamp to copy it. Right-click to edit or clear it. Stamps are saved as plain text, so don't keep passwords there.
- **Kitchen Timer** — Turn the dial clockwise and let go, or use the buttons. It rings even when the Island is closed, but not after the app quits.
- **Beat Box** — Click pads to place kick, snare, hat and clap hits on an eight-step bar, then press Play. The slider sets the tempo and the trash button clears every pad. It keeps playing when the Island closes. Stop it from the card or the menu bar.
- **Moon Dial** — Shows the moon's phase and the approximate date of the next full moon, worked out on your Mac. Slide to look up to 15 days ahead or back. The picture is drawn as seen from the northern hemisphere.
- **QR Maker** — Choose **Link**, **Wi-Fi** or **Note**, then click the text box to fill it in. Scan the code from the screen, or click **Copy picture** to paste it elsewhere. Codes are made on your Mac. The link and note are saved as plain text. The Wi-Fi name and password are forgotten when the app quits, but anyone who scans that code can read them.
- **Tip Splitter** — Type the bill, then choose a tip and how many people share it. Shares round up to the cent, or to a whole amount with **Round up shares**, and the extra goes to the tip.
- **Paint** — Drag to draw. The left side has the tools, Undo and Clear.
- **Pixel Pad** — Drag to color squares. The four small pictures are the frames of a loop.
- **Spin Art** — Hold the pointer over the paper to drip paint. The slider sets how fast it spins.
- **Keeping a picture** — The arrow button on Paint, Pixel Pad and Spin Art saves the picture, copies it or sends it to Photo Frame. Photo Frame gets its own copy, kept in `~/Library/Application Support/Desktop Modules/Pictures`. Removing it from the frame leaves that file in place.
- **Pocket Synth** — Press a key or drag across them. It plays along with the mixer, radio and beat box.
- **Lava Lamp** — Drag the wax, and choose its color at the bottom.
- **Zen Garden** — Drag to rake or to move a stone. Drag a stone off the edge to take it out.
- **Rain Window** — Drag to wipe the glass, which fogs up again. The rain's sound keeps playing when the Island closes. Stop it from the card or the menu bar.
- **Fish Tank** — Click the water to feed the fish. Right-click to add a fish or take one out.
- **Sun Clock** and **Star Map** — Slide through the day or the night. Both follow your Mac's time zone, or the city in Weather when it is in the same time. Click the city's name to choose another. On Star Map, **Next** finds each star pattern that is up. They don't use the internet.
- **Metronome** — Set 40 to 208 beats a minute, or press **Tap** in time to find a speed.
- **Music Box** — Click the paper strip to punch holes, then play them as a tune.
- **Three Peaks** — Clear cards one higher or one lower than the last. Click the deck to turn a new card. **Undo** also brings back the game that **New** replaced.
- **Kaleidoscope** — Drag to turn the glass, and save any pattern as a picture.
- **Art Gallery** — Click the artist's name to choose another. A new painting appears every seven seconds, or use the arrows, and you can pause it. All 42 works are in the public domain. They come with the Mac app.
- **Fidget cards** — Click or drag anything on them. In Magnetic Sand, click the magnet to turn it. The speaker in a card's header turns the sounds off for all of them and the small games.
- **Typewriter** — Click it and type, or press its keys. **Delete** steps back so you can type over a mistake, because nothing is erased. **Page** takes the page out, to copy its text, save it as a picture, send it to Photo Frame or start another.
- **Bhagavad Gita** — The 18 chapters in plain words, each as a question from Arjuna and an answer from Krishna over an old Indian painting. The arrow goes to the next chapter, and the number opens a list of all 18. Double size shows the painting beside a longer answer. On the iPhone, tap the answer for the longer one. The card reopens at the chapter you left. This is a short retelling, not a translation, and some paintings show other stories about Krishna.
- **Stack Reader** — Click **Open** to choose a HyperCard 2 stack, then turn its pages, follow buttons that lead to other cards and read its scripts. **Enlarge** opens a window with search. The same menu lists four samples: a pond notebook, Bitcoin in six cards, a lighthouse to explore and a winter star chart. It never changes your files. Other scripts and add-ons don't run, and password-protected stacks, HyperCard 1 stacks, disk images and archives can't be opened. Icons appear only if the file kept them when it was copied.
- **Bitcoin Whitepaper** — Scroll, use the arrows or choose a section from the menu between them. The usual size shows the paper’s text. Double size, or a large card in a module, shows its real pages with every diagram and sum. The paper comes with the app, so it works offline, and the card reopens at the section you were reading.
- **Photo Frame** — Right-click to add photos, pause or resume the slideshow, center a photo or remove it. Hover for navigation and drag a photo to adjust its crop.
- **Web Browser** — Click the address box or a favorite. The card grows to double size, where the page is live and its controls are in the header. In a large full-screen module it also shows your tabs, up to five, and scrolling down shrinks the controls to a strip with the site’s name. Scroll up or click the strip to bring them back. In a sidebar, or on its own in a small module, there is no room for a page, so favorites open in your usual browser. Favorites, text size and **Clear Browsing Data…** are in the card's arrow menu. Words you type are searched with DuckDuckGo. The card keeps its own logins, apart from Safari's. It has no downloads, extensions or saved passwords, and Google doesn't allow **Sign in with Google** in cards like this. Pages pause when the card is out of view, and unload after ten minutes. Open tabs are left out of backups.
- **Weather and News** — Choose a city for the Open-Meteo forecast. Switch news feeds or enter a custom HTTPS RSS feed. Click a headline to open the story.

</details>

### Games

![Boiled Sweets, Pocket Golf, Blockfall, Glimmer Bay, Minefield and The Honey Road on a two-row Island](docs/screenshots/macos-games.png)

![Mini Crossword at double size with Mini Sudoku, Cryptogram, Memory Match, Sliding Tiles and Fortune Cookie](docs/screenshots/macos-puzzles.png)

<details>
<summary>How to play</summary>

- **Boiled Sweets** — Drag a sweet, or click it and then a neighbor, to line up three or more. Each round has 20 moves, and chain reactions score more.
- **Blockfall** — Drag to aim or use the arrow keys. Press Space to drop and P to pause. Fill a ten-cell strip to clear it.
- **Pocket Golf** — Drag back from the ball and let go to putt. A longer pull hits harder, and sand slows the ball. A round has nine holes, and your best total is saved.
- **Minefield** — Click a square to dig. Numbers count the mines next to it. Right-click to flag a mine, or turn on **Flag** and click. The first dig is always safe.
- **Dice Tray** — Roll one to five dice. Click a die to hold it for the next roll.
- **The Honey Road** — Take five beehives 100 miles over the mountains before the first frost. Each day, walk, hurry or let the bees feed, and spend oats, honey and blankets on what you meet. The most hives brought to the valley is saved.
- **Glimmer Bay** — Glims swoop down to steal the harbor's lamps. Move the pointer to steer and click or hold to fire, or use the arrow keys and Space. Clearing a wave wins back a lost lamp. The game pauses when the pointer leaves.
- **Mini Crossword** — Click a square and type. Click it again to switch between Across and Down. **Check** crosses out wrong letters. A new puzzle arrives each day at local midnight, and the iPhone web app has the same one.
- **Cryptogram** — Every letter stands for another one. Click a letter in the saying and type your guess, which fills in everywhere that letter appears. **Hint** fills in the selected one.
- **Mini Sudoku** — Fill the 6 × 6 grid so that each row, column and box has 1 to 6. Click a square, then a number or its key. Numbers that clash turn red. After **New**, **Undo** brings back the puzzle you left until you place a number.
- **Memory Match** — Turn over two tiles at a time to find nine pairs.
- **Sliding Tiles** — Click a tile in line with the gap to slide it, or use the arrow keys. **Picture** steps through three drawings and then your photos from Photo Frame. **4 × 4** makes it harder.
- **Lucky 8 Ball** — Think of a yes or no question, then click the ball or drag it about.
- **Fortune Cookie** — Click to crack it. A new one arrives at local midnight.
- **Game of Life** — Draw or erase cells, then press Play or advance a single generation. Reset returns to the starting pattern.
- **Rare Pepe of the Day** — A new card appears at local midnight. All 1,774 cards in [Series 1–36](https://rarepepes.com/search/) appear once per shuffle. The catalog and 31 artworks are bundled. Other cards load their original artwork when online. Use **View card** to open the collection entry. Click the heart to save a favorite and right-click it to browse saved cards.
- **Tung Tung Tung Sahur** — Tap the village scene to count taps and hear a wooden knock. The top-left play button opens a floating player with a random clip from a saved selection by [@creativestorydiy](https://www.tiktok.com/@creativestorydiy). Skip, shuffle, pause, mute or unpin the player. If the embed fails, the same pop-up opens the clip on TikTok. Use the page’s own playback controls there. The app retains TikTok cookies and site data between sessions. The arrow opens the clip in your browser. Right-click Play for browser playback or the full TikTok profile. Click the music note to toggle the built-in night loop. Right-click the note to choose a local audio file. The loop stops when you leave the card. The speaker mutes card audio.

</details>

## Windows preview

The Windows app has file modules, tabs, notes, themes and card modules, with fewer cards and settings than the Mac. The pictures on this page show the Mac app, apart from the iPhone one.

- **Cards.** Choose **New Card Module** from the notification area, or **Module options → Add Sidebar Card** in a file module. There are six: World Clock, Calculator, Notepad, Battery, System Monitor and Game of Life. Each card's menu reorders or removes it. Drag a card to another module to copy it there, or drag World Clock, Notepad, System or Game of Life from the Island by its grip.
- **Themes.** Choose **Appearance… → Theme** for a module or **Island Theme** for the Island. Both include Pine, Wisteria, Merlot, Honey and Graphite.
- **Search.** Turn on **Global Search Shortcut** in the notification-area menu to search your modules from any app with **Ctrl+Alt+F**.
- **Preview.** Select a file and press **Space**. Support depends on the file type and what is installed.
- **Undo.** **Undo Last File Move** restores the latest successful batch from this session. It skips occupied paths, and folder moves stay on the same volume.
- **Startup.** Turn on **Open at Sign-In** in the notification-area menu to open the app when you sign in.
- **Backups.** **Restore Daily Backup…** brings back modules, Island settings, its note and tray, and saved themes. If your saved layout is damaged, the app lists your backups when it opens.
- **Lost a module?** **Bring Modules Into View** recovers modules after you change monitors.

### The Island on Windows

Choose **Show Island** from the notification-area menu, then click it to expand it. Press **Esc** to collapse it.

| Page | Shortcut while expanded | What you can do |
| --- | --- | --- |
| Home | **Ctrl+1** | Check world clocks, write a note, start a focus timer or check memory usage, uptime and power status. |
| Tray | **Ctrl+2** | Drop files and folders here, then drag them into Explorer to copy them. The originals stay in place. |
| Tools | **Ctrl+3** | Control media, check the weather, set a reminder, manage clipboard history or play Game of Life. |

- Weather sends a city to Open-Meteo only when you click **Check weather**.
- You can set one reminder at a time. It runs while the Island is open and doesn't connect to an online calendar.
- Clipboard history starts off. **Start history** keeps up to 20 text entries in memory and can capture sensitive information. Choose **Stop and clear** or close the Island to erase the list.
- **Island At Rest** shows the clock, calendar or battery level. A running timer or a file drop temporarily takes its place.

## Web app for iPhone

[Open the web app](https://mikeinspace.github.io/DesktopModules/) in Safari, tap Share and choose **Add to Home Screen**. It has 100 cards made for a phone, and there is no account. Thirty-eight of them, the retro, learning, history, number and science cards, Compass, Level, Way Back, Loupe, Tuner, Schrödinger’s Cat and ASMR, aren’t on the Mac yet.

![Three pages of the iPhone web app: puzzles, everyday cards and calm cards](docs/screenshots/iphone-web-app.jpg)

*Drawn by the web app at iPhone size with sample data.*

- **Pages.** Each page holds up to three cards and can have a name. Swipe between pages, or pinch in to see them all.
- **Cards.** Add them one at a time from the picker, or start from a ready-made workspace such as Focus, Science or Travel. Drag a card by its grip to move it.
- **Offline.** It opens without a connection. Weather, prices and radio need one, and so do the TikTok videos and most of the Rare Pepe pictures. Sound Mixer tunes, the whitepaper’s pages, the paintings in Bhagavad Gita and Art Gallery, the pictures in Zen Garden, Fish Tank, Fortune Cookie, Compass, Level, Way Back, Loupe, Tuner and the fidget cards, and the sample stacks download the first time you open them. To get them all at once, tap the theme button and choose **Use offline…**.
- **Different from the Mac.** Internet Monitor shows how fast the app’s site answers and tests your download speed, because a web page can’t see the phone’s other traffic. Quick Launch opens websites and app links. Rare Pepe of the Day shuffles in its own order.
- **Your data.** Notes, drawings and photos stay in the browser on your phone. A HyperCard stack you open stays there too, but isn’t in backups. To save them all to a file, open **Themes** and choose **Backup and restore…**. The web app and the Mac app don't sync.

## Build

### Windows

Use the .NET 10 SDK. The GitHub Actions workflow builds and packages x64 and ARM64.

```powershell
dotnet run --project windows/DesktopModules.Tests/DesktopModules.Tests.csproj -c Release
dotnet publish windows/DesktopModules/DesktopModules.csproj -c Release -r win-x64 --self-contained true -o dist/win-x64
```

### macOS

Desktop Modules appears in the Dock by default. Use **Show in Dock** in the menu bar menu to change this. Clicking its Dock icon brings back modules you’ve hidden.

On a Mac with Apple command-line development tools and Python 3, run `./macOS/build.sh`. The app archive appears under `dist`.

Set `DESKTOP_MODULES_SIGNING_IDENTITY` to a code-signing identity in your Keychain to sign successive builds with the same identity. Local builds use ad hoc signing by default.

Each platform stores its own local layout and notes.

### Release builds

Local builds require no updater credentials. A release build with Sparkle requires an existing Developer ID Application identity in the Keychain, an HTTPS appcast and the public EdDSA key matching the release signing key. Set `DESKTOP_MODULES_SIGNING_IDENTITY`, `DESKTOP_MODULES_FEED_URL` and `DESKTOP_MODULES_UPDATE_PUBLIC_KEY` before running `macOS/build.sh`. Keep private keys outside the repository. The build verifies the pinned Sparkle archive and produces a separate bundle under `macOS/build/release`.

With a notarytool profile stored in Keychain, set `DESKTOP_MODULES_NOTARY_PROFILE` and run `zsh macOS/notarize.sh` to build, submit, staple, assess and repackage the app. Use the [Sparkle appcast tools](https://sparkle-project.org/documentation/) to sign that ZIP and generate the feed. Test upgrading from an earlier signed build before publishing. This build script does not publish releases.

A push to main with a commit message starting with `[preview] ` requests a GitHub prerelease after the build jobs pass. It includes the ad hoc Mac build, both Windows builds and SHA-256 checksums. Preview archives are separate from the signed Sparkle feed.
