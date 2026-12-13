# Desktop Modules

Movable, resizable desktop panels for files, folders, and notes.

## macOS 0.18.8

- Hidden cards keep their positions when you rearrange visible cards.
- System Monitor compares traffic per adapter and skips stale samples after a long pause.
- Blockfall rotations respect occupied cells and still fit against the right wall.

## macOS 0.18.7

- Open a Home card’s chevron to choose **Pixel Garden** or **Blockfall**. Use **Settings → Cards** to change their order, hide them or select double width.
- Water Pixel Garden once per local day. Three watering days unlock a harvest. Missed days never remove progress. Click the landscape or day counter to choose unlocked seeds and decorations or turn off the compact watering reminder. The sky follows your Mac’s clock. Rain, snow and the seasonal hemisphere use the existing Weather city when available.
- Press **Play** on Blockfall. Fill a horizontal strip of ten cells between dividers to clear that strip. Clearing several at once scores a bonus. A new game uses two sections at normal width and three at double width. The board stays the same size until the next game.
- Drag to aim or use the on-card controls. Left and Right move, Up rotates, Down lowers, Space drops, and P pauses. Pausing returns the arrow keys to dashboard navigation. Leaving the card pauses the game. Garden progress and the best Blockfall score are saved locally. The current Blockfall round lasts for the app session.

## macOS 0.18.5

- Under **Settings → Island**, choose Small, Medium or Large separately for **Collapsed width** and **Expanded width**. Both start at the previous shared width, or Medium for a new installation. These settings work in both Island and Notch modes.
- Battery now aligns two devices with the first row of the three- and four-device layouts. The full grid has 10 points of padding along the bottom and sides.

## macOS 0.18.4

- Choose **Settings → Island → Width** for Small, Medium or Large. Medium preserves the original dimensions. The setting applies to the compact and expanded Island and Notch. Card rows and double-width settings remain independent.
- Internet Monitor shows download and upload traffic across the Mac’s Wi-Fi and Ethernet adapters, including local traffic. Each chart scales to its own peak and shows up to 60 seconds of samples while the card is open. Hover over either graph to compare rates at the same point in time.
- Choose **Wi-Fi → Show Wi-Fi name** on the card to allow the network name to appear. macOS may ask for Location Services access. Desktop Modules reads the name locally and does not request coordinates or save the network name. Choose **Hide Wi-Fi name** before sharing your screen.
- Click **Latency** for a timed HTTPS request to Apple. Click the result to test again.

## macOS 0.18.3

- Open the chevron on any Home card and choose **Hide this card**. Choose **Manage cards…** or open **Settings → Cards** to bring cards back. At least one card stays visible.
- **Game of Life** starts paused. Click or drag to draw, or start on a live square to erase. Play runs Conway's rules with wrapping edges. Step advances one generation. Reset restores the last starting pattern, the trash button clears the grid, and the grid menu loads a new pattern. The simulation pauses when you leave the card. The board is kept for the current session. Switching from double width to single width crops the outer columns.
- Reminders now centers each checkbox and title together between red rules that scroll with their rows.
- Downloads shows the four most recently modified items with file type icons. Click a name to open it or the magnifying glass to reveal it in Finder. Right-click the list to open Downloads.
- Photo Frame shows the full image and cycles every 20 seconds. Use the arrows to browse, click the photo to open it, or right-click to remove it from the rotation.
- Quick Launch has separate buttons for local items and websites. Once you've added a shortcut, use the plus menu to add more. Right-click a shortcut to remove it.
- Package Tracker and Habit Tracker are temporarily disabled. Their saved entries and card settings remain on your Mac.

## macOS 0.18.0

- Double-click a module header to collapse or restore it. Choose a tab symbol, a quick filter or persistent smart rules in the module menu. Rules match the current folder by kind, filename, Finder tag and modification date. Click a list heading to reverse the sort order. Hover over a folder while dragging to open it.
- Use **Workspaces** in the menu bar to save window positions, tab groups and collapsed states. Switching workspaces leaves files and notes intact.
- Open **Settings → Cards** to change individual themes and give a card two columns. **Appearance** offers custom colors, corner radius, translucency and a scheduled nighttime theme. Existing theme choices carry over.
- The Home picker includes Calendar, Reminders, Quick Launch, Downloads, Quick Capture, Photo Frame, Habit Tracker, System Monitor, Internet Monitor, Stock Watchlist, Unit Converter and Package Tracker. Calendar and Reminders ask for access when connected. Quick Capture saves to Pictures/Desktop Modules and adds the result to the Tray.
- Package Tracker supports manual updates or existing EasyPost tracker IDs with a session-only key. Quotes use Yahoo Finance and may be rate-limited. Currency conversion uses Frankfurter reference rates. The Internet Monitor latency test makes a request to Apple.
- In **Settings → Island**, choose rotating content and optional live activities. Next Up uses Calendar. Live scores use ESPN and a team abbreviation. Charging, AirPods battery, brightness and volume depend on what the Mac reports. Transfer progress covers moves within Desktop Modules. Live audio levels require macOS capture permission. The app does not save the audio.
- Start a Pomodoro from Focus for a 25-minute session followed by a five-minute break. The Island outline shows progress.

## macOS 0.17.1

In **Settings → Island → At Rest**, choose Digital Clock, Calendar (default), Local Weather, BTC Ticker or Battery. The preview uses sample values. Both the floating Island and the Notch use this setting. Playback, Focus and drops temporarily replace it.

Local Weather uses the Weather card’s city. BTC Ticker shows a one-day BTC/CAD chart regardless of the Home range. A small clock marks last-known weather or prices. Battery shows percentages for one or two devices, rings for up to four, and a bolt for charging. Only the selected idle source refreshes while at rest.

## macOS 0.17.0

Open **Settings** with **⌘,** or the menu bar. General offers login launch and the optional **⌥⌘I** global Island shortcut. Under **Appearance → Island theme**, choose **Default**, **Vaporwave**, **Deep Ocean**, or **Graphite** for both the Notch and floating Island. Default retains the original look and your selected accent. Appearance also controls opacity and motion. Island includes opening and closing delays, full-screen visibility, rows and pointer-following while collapsed. Modules sets defaults for newly created desktop panels.

- **Home** remembers the card page across launches. Click the page dots, swipe or turn a mouse wheel to page through cards. With the Island focused, use the arrow keys for pages and ⌘1 through ⌘4 for Home, Tray, Clipboard and Selfie Camera. Click compact artwork for dedicated Playback. Active Focus timers and file drops still have priority.
- In **Settings → Cards**, hide or reorder cards, choose three clock time zones, turn on headline rotation or enable the three-second shutter. Last-shot previews disappear when the camera turns off. Word Clues remains hidden.
- Hover a BTC/CAD graph to inspect a point and use the day, week, month and year controls for history. Weather and BTC can show a cached result after relaunch, marked as stale until refreshed. The internal battery tooltip includes a time estimate when available.
- Type numbers, arithmetic operators and Return with Calculator visible and the Island focused. The history button lists the last 30 results. In Notepad, use + for a new note, the arrows or a horizontal drag on the note preview to switch, and **B** for whole-note bold. Use the trash can to delete a note. Nonempty notes require confirmation, and clearing the last note leaves a blank page. Notes save locally.
- **Tray** supports grid and list views. Click names or icons to select files, then drag a selected icon to copy the group. Press Space for Quick Look. Pin frequently used items, share a selection or choose AirDrop.
- **Clipboard** is opt-in each session. Pins move to the top and count toward the configured 10–200 limit. In Settings, optionally include copied images up to 16 MB each and 64 MB total. Comma-separated exclusions match the active application name or bundle ID at polling time. Background writers and rapid app switches may be misattributed. Pause capture before copying sensitive material. Clear removes pins too. **Paste Plain** copies text and can send ⌘V to the previous app with Accessibility permission.

## Arrange your modules

- On macOS, choose **Add Dynamic Island** in the Desktop Modules menu. The floating Island starts at the top centre of the primary display. The Island opens on hover by default and waits briefly before closing. Click the compact Island or use the footer pin to keep it open. Press Escape to close the pinned Island. Change this under **Dynamic Island Settings → Open on Hover**. Choose **Card Rows** in the same menu to display one, two, or three rows of cards. The default is one row, and the Island remembers the card order when you change the row count.
- Click the island to access Home, Tray, Clipboard, and Selfie Camera. Home starts with Playback, Battery, and Weather. Drag a card by the visible grip to the left of its title to reorder the cards, including across rows. Use the down chevron to replace a card or swap it with a visible card. Your arrangement is saved. Select **Change City** to show the current conditions, today’s high and low, and a seven-day forecast from Open-Meteo. The timer icon in the footer opens Focus. Click an active countdown in the compact Island to open its controls. The progress ring fills as the session runs, and the completion checkmark clears automatically. Swipe horizontally over the Home cards to cycle through all card groups. Swipe over the footer to loop through the four tabs. Playback automatically follows Music or Spotify once macOS Automation access is allowed. The island can show the active track, available artwork, and playback progress. Drag the amber progress knob to seek within a track, or use the playback controls to play, pause, or skip. The compact Island shows artwork and a waveform during playback, then returns to the clock shortly after pausing. Swipe horizontally on the compact Island to skip while a track is available. Animations follow the macOS Reduce Motion setting.
- Battery displays up to four devices with battery data available to macOS. Other card choices include Calculator, a yellow Notepad with local autosave, World Clock with analog and digital times for Toronto, London, and Tokyo, and BTC Price with a BTC/CAD price, percentage change, and intraday chart. Yahoo Finance prices may be delayed. The optional News card shows one headline at a time, with a thumbnail when the feed provides one. Use the feed picker and arrows below the headline to switch among CBC Toronto, CBC Canada, CBC World, AP News via Google News, BBC World, Guardian World, BBC Tech, Guardian Tech, Ars Technica, and a custom HTTPS RSS feed or to browse stories. Click the headline to open the story.
- Turn on **Dynamic Island Settings → Show as Notch** to attach the collapsed and expanded Island to the top edge of the primary display. This option works on displays with or without a camera cutout. Floating is the default.
- Select the camera icon in the footer for a larger **Selfie Camera** view, or use a card’s chevron to add Selfie Camera to Home. The camera starts off and requests access when you turn it on. The shutter saves a JPEG directly to Downloads as `selfie-YYYY-MM-DD-HH-mm-ss.jpg`. The preview stops when you leave or hide the card.
- Drop Finder files or folders on the Island to add them to **Tray**. A drop on the compact Island briefly shows how many items were added. Click the confirmation to open Tray. A drop on the expanded Island opens Tray directly. Drag a file’s icon out to copy it, use **Show in Finder** to locate its original, or remove its reference from the tray. The row’s export menu can save a copy or export the first image frame as PNG or JPEG. Tray references are saved with the layout.
- Open **Clipboard History** from the menu bar or the island and enable it to collect recent text and links. Search by content or source app and click **Copy** to restore a clip to your clipboard. By default, history stores up to 50 clips for the current session. You can pause capture or clear the list at any time.

- In **Appearance**, choose Vaporwave, Deep Ocean, Matcha, Terracotta, or Graphite from **Theme**. Each module remembers its choice, and the scratchpad follows the theme by default. Vaporwave uses neon-green text.
- Open **Appearance** from a module’s menu to choose a background. Adjust **Gradient strength** for either gradient, or use **Choose Image** to set a photo. The app saves a copy of the image with the layout.
- Use the rainbow pinwheel in the scratchpad header to pick one of ten pastel colors. Choose **Match theme** to clear a custom color.
- In thumbnail view, choose **Freely Place Thumbnails** to drag files and folders to any position in the module. The module remembers those positions.
- Drop a folder onto a new module to link it. Drop a file to link its enclosing folder. The first drop leaves the files in place and previews the link before you release. Choose **Use Shortcuts** in an empty module to collect shortcuts and leave the files in place. Choose **Use a Linked Folder** to switch back.
- Right-click in the file area or open the **•••** menu and choose **New Folder…** or **New Text File…**. Linked modules create items in the folder you’re viewing. In a shortcut module, choose where to save the item and the module adds a shortcut.
- List view gives file sizes their own **Size** column. Folders show a dash. Wider modules also show the modification date and time. Hover over a row for the full path and details.
- Double-click a subfolder to browse it inside a linked module. The back arrow and breadcrumbs appear inside subfolders, and dropped items move into the folder you’re viewing. The footer opens the linked folder in Finder or File Explorer.
- Use **Lock Module Position** to prevent accidental moves and resizes. File drops and scratchpad editing remain available.
- Choose **Stack With Module** from a module’s menu to put modules in one desktop spot. Each fixed-width divider tab uses its module’s colour and shows up to ten characters of its name. Hover over a tab to see the full name. Drag a tab sideways to reorder the stack without changing the selected tab. Use **+** to add a module, **Detach Tab** to separate it, or **Control+Tab** to go to the next tab. Each tab retains its files, theme, and scratchpad, and layout backups retain the stack.
- Select multiple files and open the context menu to move them together, send them to the Trash or Recycle Bin, or add shortcuts to another module. Linked modules also offer **Move to Desktop**.
- Use **Save as Theme** to capture the background and scratchpad appearance. Apply a preset from **Saved Themes** in any module’s menu.
- Drag files onto the center of a folder icon or row to move them inside it. Look for the folder highlight and **Move into** message. Use the edges to reorder items. Shortcut modules ask before moving originals.
- Drag items between modules. Hover over the destination to see whether it will move the files into the open folder or add shortcuts. After a move, use **Undo** in the destination module.
- Use **Find a File** in the menu bar or system tray to search linked folders and their subfolders by name. Each result shows its containing folder. Choose **Show in Module** to open that folder and select the item.
- Use **Export Layout** and **Import Layout** to back up or restore modules and scratchpads on the same operating system. Import remaps links under your original home and Desktop folders and saves a recovery copy of the current layout in app storage. Backups contain file references, so copy any linked files separately.

### macOS screenshots

The Studio module showing its linked folder.

![Studio at its linked folder, with the Assets folder and three files](docs/screenshots/macos-linked-folder.jpg)

Double-click **Assets** to browse it in the module. Use the back arrow or the **Studio** breadcrumb to return.

![Studio browsing Assets, with a back arrow and a Studio breadcrumb above the files](docs/screenshots/macos-folder-navigation.jpg)

Five modules share one desktop spot with coloured divider tabs.

![Desktop Modules with five coloured top dividers](docs/screenshots/macos-divider-stack.jpg)

Freely placed thumbnails in Vaporwave, with the scratchpad following the theme.

![A macOS module with freely placed thumbnails and a yellow scratchpad](docs/screenshots/macos-free-placement.jpg)

List view with pinstripes, an outlined selection, and a clickable folder path.

![A macOS module with a pinstripe background and a highlighted list row](docs/screenshots/macos-list-view.jpg)

## Windows 11 preview

Extract the x64 or ARM64 archive and run `DesktopModules.exe` from the extracted folder. The archive includes the .NET runtime. Open the notification-area icon to create or hide modules, bring them into view, undo the latest move, or quit. Choose **Create Desktop Shortcut** to add a launcher for the extracted app.

- Use **Island Theme** in the notification-area menu to switch between Default, Vaporwave, Deep Ocean and Graphite.
- Choose **Show Island** from the notification-area menu to add a compact clock at the top of the primary display. Click the clock to expand the Island and press Escape to collapse it. Home includes a world clock, a yellow Notepad with local autosave, and a Focus timer. Click the compact Focus countdown to open its controls. A drop on the compact Island briefly shows how many items were added. Click the confirmation to open Tray, where you can open items, show them in Explorer, or remove them from Tray. Use **Hide Island** to close it.
- Switch between thumbnails and list view in the header. Select an item and press Space for a preview. Available previews depend on the file type and Windows providers.
- Open the yellow scratchpad in the header. It saves notes per module, supports Ctrl+Z, and turns files dropped onto the scratchpad into clickable links. Use the checklist button to add a task.
- **Undo Last File Move** restores the most recent successful batch in the current session. It skips an item when the original path is occupied.
- Desktop placement uses normal Windows stacking. **Bring Modules Into View** is available in the notification area. Interactive Win+D, virtual desktop, mixed-DPI, and external-drive behavior should be checked on the target Windows PC. Folder moves use the same volume.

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
