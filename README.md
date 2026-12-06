# Desktop Modules

Movable, resizable desktop panels for files, folders, and notes.

## Arrange your modules

- In **Appearance**, choose Vaporwave, Deep Ocean, Matcha, Terracotta, or Graphite from **Theme**. Each module remembers its choice, and the scratchpad follows the theme by default. Vaporwave uses neon-green text.
- Open **Appearance** from a module’s menu to choose a background. Adjust **Gradient strength** for either gradient, or use **Choose Image** to set a photo. The app saves a copy of the image with the layout.
- Use the rainbow pinwheel in the scratchpad header to pick one of ten pastel colors. Choose **Match theme** to clear a custom color.
- In thumbnail view, choose **Freely Place Thumbnails** to drag files and folders to any position in the module. The module remembers those positions.
- Drop a folder onto a new module to link it. Drop a file to link its enclosing folder. The first drop leaves the files in place and previews the link before you release. Choose **Use Shortcuts** in an empty module to collect shortcuts and leave the files in place. Choose **Use a Linked Folder** to switch back.
- Double-click a subfolder to browse it inside a linked module. The back arrow and breadcrumbs appear inside subfolders, and dropped items move into the folder you’re viewing. The footer opens the linked folder in Finder or File Explorer.
- Use **Lock Module Position** to prevent accidental moves and resizes. File drops and scratchpad editing remain available.
- Choose **Stack With Module** from a module’s menu to put modules in one desktop spot. Each fixed-width divider tab uses its module’s colour and shows up to ten characters of its name. Hover over a tab to see the full name. Use **+** to add a module, **Detach Tab** to separate it, or **Control+Tab** to go to the next tab. Each tab retains its files, theme, and scratchpad, and layout backups retain the stack.
- Select multiple files and open the context menu to move them together, send them to the Trash or Recycle Bin, or add shortcuts to another module. Linked modules also offer **Move to Desktop**.
- Use **Save as Theme** to capture the background and scratchpad appearance. Apply a preset from **Saved Themes** in any module’s menu.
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

Extract the x64 or ARM64 archive and run `DesktopModules.exe` from the extracted folder. The archive includes the .NET runtime. Open the notification-area icon to create or hide modules, bring them into view, undo the latest move, or quit.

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

Each platform stores its own local layout and notes.
