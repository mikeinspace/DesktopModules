using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Runtime.InteropServices;
using System.Windows.Interop;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Threading;
using DesktopModules.Core;
using Forms = System.Windows.Forms;

namespace DesktopModules.Windows;

internal sealed class App : Application
{
    private static readonly string Settings = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Desktop Modules");
    private static string Home => Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
    private static string Desktop => Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
    private static string IslandFile => Path.Combine(Settings, "island.json");
    private static string ThemeFile => Path.Combine(Settings, "themes.json");
    private readonly PreviewUpdateChecker _updates = new(Path.Combine(Settings, "updates.json"));
    private readonly LayoutStore _store = new(Path.Combine(Settings, "layout.json"));
    private readonly SignInStartup _signIn = new();
    private readonly FileMoves _moves = new(WindowsShell.Identity);
    private readonly Dictionary<Guid, ModuleWindow> _windows = [];
    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromSeconds(1) };
    private readonly DispatcherTimer _save = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private List<Module> _modules = [];
    private List<SavedModuleTheme> _themes = [];
    private Forms.NotifyIcon? _tray;
    private bool _visible = true;
    private bool _busy;
    private bool _activatedDesktop;
    private bool _canSave;
    private bool _reportedSaveError;
    private PreviewWindow? _preview;
    private IslandWindow? _island;
    private IslandSettings _islandSettings = new();

    private bool _testing;

    internal bool Exiting { get; private set; }
    internal bool IsMoving => _busy;

    [STAThread]
    private static void Main(string[] args)
    {
        if (args is ["--ui-self-test"])
        {
            try
            {
                var testApp = new App { ShutdownMode = ShutdownMode.OnExplicitShutdown, _testing = true };
                IslandWindow.TestTools();
                SignInStartup.Test();
                Prompt.TestRecovery();
                var model = new Module { Name = "Preview", NotesOpen = true, Width = 660, Height = 340 };
                foreach (string name in new[] { "Honey", "Pine" })
                {
                    ModuleTheme.Find(name)!.ApplyTo(model);
                    var panel = new ModuleWindow(testApp,model);
                    panel.Measure(new Size(660,340));
                    panel.Arrange(new Rect(0,0,660,340));
                    panel.AllowClose = true;
                    panel.Close();
                    model.ListView = !model.ListView;
                }
                var setup = new FirstRunWindow();
                setup.Measure(new Size(900, 700));
                setup.Close();
                foreach (bool standalone in new[] { true, false })
                {
                    var cardModule = new Module { Name = "Cards", CardOnly = standalone, ShowsCards = true,
                        NotesOpen = true, Width = 550, Height = 490, Cards = [.. ModuleCards.Available] };
                    ModuleTheme.Find("Pine")!.ApplyTo(cardModule);
                    var panel = new ModuleWindow(testApp, cardModule);
                    foreach (double width in new[] { 270.0, 550.0 })
                    {
                        panel.Width = width;
                        panel.Measure(new Size(width, 490));
                        panel.Arrange(new Rect(0, 0, width, 490));
                        panel.CheckCardLayout();
                    }
                    panel.AllowClose = true;
                    panel.Close();
                }
                ModuleWindow.CheckLinkedFolder(testApp);
                testApp.Shutdown();
            }
            catch (Exception error)
            {
                Console.Error.WriteLine(error);
                Environment.ExitCode = 1;
            }
            return;
        }
        using var instance = new Mutex(true, "Local\\DesktopModules", out bool first);
        if (!first)
        {
            MessageBox.Show("Desktop Modules is running. Look for its icon in the notification area.", "Desktop Modules");
            return;
        }
        new App { ShutdownMode = ShutdownMode.OnExplicitShutdown }.Run();
    }

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        // Startup also runs when a check lets the interface thread work. It must not open or save anyone's real layout.
        if (_testing) return;
        LayoutRecovery? recovery = null;
        bool firstRun;
        FirstRunChoice? setup;
        try
        {
            firstRun = FirstRunChoice.IsNeeded(Settings);
            setup = firstRun ? FirstRunWindow.Ask() : null;
            try { _modules = _store.Load() ?? setup?.Modules() ?? StarterLayout(); }
            catch (InvalidDataException)
            {
                var backups = LayoutRecovery.Find(Path.Combine(Settings, "Recovery"), Home, Desktop);
                recovery = Prompt.RecoverLayout(backups, StarterLayout());
                if (recovery is null)
                {
                    Shutdown();
                    return;
                }
                _store.ReplaceDamaged(recovery.Modules);
                _modules = recovery.Modules;
            }
            _canSave = true;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            MessageBox.Show($"Desktop Modules couldn’t open its saved layout.\n\n{error.Message}", "Desktop Modules");
            Shutdown(1);
            return;
        }
        if (recovery is not null)
            TryAction(() => recovery.FillIn(ThemeFile, IslandFile), "Couldn’t restore the Island and saved themes");
        // The backup includes the themes and the Island, so read them first.
        TryAction(() =>
        {
            if (File.Exists(ThemeFile))
                _themes = JsonSerializer.Deserialize<List<SavedModuleTheme>>(File.ReadAllText(ThemeFile)) ?? [];
        }, "Couldn’t load saved themes");
        TryAction(() =>
        {
            if (File.Exists(IslandFile))
                _islandSettings = (JsonSerializer.Deserialize<IslandSettings>(File.ReadAllText(IslandFile)) ?? new()).Normalize();
        }, "Couldn’t restore the Island");
        // Skip the launch that recovers, so the replacement doesn't take the place of a backup that might still be needed.
        if (recovery is null && File.Exists(Path.Combine(Settings,"layout.json")))
            TryAction(() =>
            {
                string slot = Path.Combine(Settings,"Recovery",$"Layout-{DateTime.Today.DayOfWeek}.json");
                if (!File.Exists(slot) || File.GetLastWriteTime(slot).Date != DateTime.Today) LayoutStore.Write(slot,Snapshot());
            },"Couldn’t create the daily backup");
        _save.Tick += (_, _) => SaveNow();
        _refresh.Tick += (_, _) => RefreshDesktop(checkOnly: true);
        CreateTray();
        ModuleStacks.Normalize(_modules);
        foreach (Module module in _modules)
        {
            module.Cards = ModuleCards.Normalize(module.Cards);
            module.CardNote ??= "";
            AddWindow(module);
        }
        SyncStackWindows();
        TryAction(() =>
        {
            if (setup is not null)
            {
                _islandSettings.Theme = setup.Theme;
                _islandSettings.Enabled = setup.Island;
            }
            if (_islandSettings.SearchShortcut) SetSearchShortcut(true);
            if (_islandSettings.Enabled) ShowIsland();
        }, "Couldn’t restore the Island");
        if (firstRun)
        {
            // Saving either answer keeps setup from appearing again.
            SaveIsland();
            SaveNow();
            _tray?.ShowBalloonTip(8000, "Desktop Modules", "Right-click this icon to add modules, cards and the Island.", Forms.ToolTipIcon.None);
        }
        _refresh.Start();
        _updates.Start();
    }

    private static List<Module> StarterLayout() =>
        [new Module { Name = "Projects", LinkOnFirstDrop = true }, new Module { Name = "Reference", Top = 310, Color = "#F4D1BB", LinkOnFirstDrop = true }];

    private void ToggleSignIn()
    {
        bool enable = !_signIn.Enabled;
        _signIn.Set(enable);
        if (enable && _signIn.Blocked && MessageBox.Show(
                "Windows is set to keep Desktop Modules from opening at sign-in. Open Startup settings to turn it on?",
                "Desktop Modules", MessageBoxButton.YesNo, MessageBoxImage.Information) == MessageBoxResult.Yes)
            WindowsShell.Open("ms-settings:startupapps");
    }

    private void CreateTray()
    {
        var menu = new Forms.ContextMenuStrip();
        menu.Items.Add("New Module…", null, (_, _) => CreateModule());
        var newCards = new Forms.ToolStripMenuItem("New Card Module");
        newCards.DropDownItems.Add("Empty Card Module…", null, (_, _) => CreateCardModule(null));
        newCards.DropDownItems.Add(new Forms.ToolStripSeparator());
        foreach (string card in ModuleCards.Available)
            newCards.DropDownItems.Add(card, null, (_, _) => CreateCardModule(card));
        menu.Items.Add(newCards);
        menu.Items.Add("Check for Updates…", null, async (_, _) => await _updates.Check(true));
        var autoUpdates = new Forms.ToolStripMenuItem("Automatically Check for Updates") { Checked = _updates.Automatic };
        autoUpdates.Click += async (_, _) =>
        {
            _updates.Automatic = !_updates.Automatic;
            autoUpdates.Checked = _updates.Automatic;
            if (_updates.Automatic) await _updates.Check(false);
        };
        menu.Items.Add(autoUpdates);
        menu.Items.Add("Find a File…", null, (_, _) => FindFile());
        var searchKey = new Forms.ToolStripMenuItem("Global Search Shortcut · Ctrl+Alt+F");
        searchKey.Click += (_,_) =>
        {
            SetSearchShortcut(_searchHost == null);
            _islandSettings.SearchShortcut = _searchHost != null;
            SaveIsland();
        };
        menu.Items.Add(searchKey);
        var visibility = menu.Items.Add("Hide Modules", null, (_, _) => ToggleVisibility());
        var restore = menu.Items.Add("Bring Modules Into View", null, (_, _) => RestoreModules());
        var island = menu.Items.Add("Show Island", null, (_, _) => ToggleIsland());
        var themes = new Forms.ToolStripMenuItem("Island Theme");
        foreach (string name in IslandSettings.Themes)
        {
            var option = new Forms.ToolStripMenuItem(name);
            option.Click += (_, _) =>
            {
                _islandSettings.Theme = name;
                _island?.ApplyTheme();
                SaveIsland();
            };
            themes.DropDownItems.Add(option);
        }
        themes.DropDownOpening += (_, _) =>
        {
            foreach (Forms.ToolStripMenuItem option in themes.DropDownItems)
                option.Checked = option.Text == _islandSettings.Theme;
        };
        menu.Items.Add(themes);
        var rest = new Forms.ToolStripMenuItem("Island At Rest");
        foreach (string mode in new[] { "Clock", "Calendar", "Battery" })
        {
            var option = new Forms.ToolStripMenuItem(mode);
            option.Click += (_, _) =>
            {
                _islandSettings.AtRest = mode;
                _island?.UpdateClock();
                SaveIsland();
            };
            rest.DropDownItems.Add(option);
        }
        rest.DropDownOpening += (_, _) =>
        {
            foreach (Forms.ToolStripMenuItem option in rest.DropDownItems)
                option.Checked = option.Text == _islandSettings.AtRest;
        };
        menu.Items.Add(rest);
        menu.Items.Add(new Forms.ToolStripSeparator());
        var undo = menu.Items.Add("Undo Last File Move", null, async (_, _) => await UndoMoves());
        var signIn = new Forms.ToolStripMenuItem("Open at Sign-In");
        signIn.Click += (_, _) => TryAction(ToggleSignIn, "Couldn’t change the sign-in setting");
        menu.Items.Add(signIn);
        menu.Items.Add("Create Desktop Shortcut", null, (_, _) =>
            TryAction(CreateDesktopShortcut, "Couldn’t create desktop shortcut"));
        menu.Items.Add("Export Layout…", null, (_, _) => TryAction(ExportLayout, "Couldn’t export layout"));
        var import = menu.Items.Add("Import Layout…", null, (_, _) => TryAction(ImportLayout, "Couldn’t import layout"));
        menu.Items.Add("Restore Daily Backup…",null,(_,_) => TryAction(() => ImportLayout(true),"Couldn’t restore backup"));
        menu.Items.Add(new Forms.ToolStripSeparator());
        var quit = menu.Items.Add("Quit Desktop Modules", null, (_, _) => Quit());
        menu.Opening += (_, _) =>
        {
            searchKey.Checked = _searchHost != null;
            signIn.Checked = _signIn.Enabled;
            visibility.Text = _visible ? "Hide Modules" : "Show Modules";
            undo.Enabled = !_busy && _moves.CanUndo;
            restore.Enabled = _windows.Count > 0;
            island.Text = _island is null ? "Show Island" : "Hide Island";
            import.Enabled = !_busy;
            quit.Enabled = !_busy;
        };
        _tray = new Forms.NotifyIcon { Icon = System.Drawing.Icon.ExtractAssociatedIcon(Forms.Application.ExecutablePath) ?? System.Drawing.SystemIcons.Application, Text = "Desktop Modules",
            Visible = true, ContextMenuStrip = menu };
        _tray.DoubleClick += (_, _) => RestoreModules();
    }

    private static void CreateDesktopShortcut()
    {
        string path = Path.Combine(Desktop, "Desktop Modules.lnk");
        if (Path.Exists(path)) throw new IOException("A Desktop Modules shortcut already exists.");
        var type = Type.GetTypeFromProgID("WScript.Shell") ?? throw new IOException("Windows Script Host is unavailable.");
        try
        {
            dynamic shell = Activator.CreateInstance(type)!;
            dynamic shortcut = shell.CreateShortcut(path);
            shortcut.TargetPath = Forms.Application.ExecutablePath;
            shortcut.WorkingDirectory = AppContext.BaseDirectory;
            shortcut.IconLocation = Forms.Application.ExecutablePath + ",0";
            shortcut.Save();
        }
        catch (System.Runtime.InteropServices.COMException error) { throw new IOException(error.Message, error); }
    }

    private void ToggleIsland()
    {
        if (_island is null) ShowIsland();
        else _island.Close();
        _islandSettings.Enabled = _island is not null;
        SaveIsland();
    }

    private void ShowIsland()
    {
        var island = new IslandWindow(_islandSettings, SaveIsland);
        island.Closed += (_, _) => _island = null;
        island.Show();
        _island = island;
    }

    private void SaveIsland() =>
        TryAction(() => LayoutStore.Write(IslandFile, _islandSettings), "Couldn’t save the Island", _island);

    private void RefreshDesktop(bool checkOnly = false)
    {
        if (!_visible) return;
        bool desktop = WindowsShell.DesktopHasFocus();
        foreach (ModuleWindow window in _windows.Values.Where(window => window.IsVisible))
        {
            if (checkOnly) window.CheckFiles();
            else window.ReadFiles();
            if (desktop && !_activatedDesktop) WindowsShell.SendBehindApps(window, restore: true);
        }
        _activatedDesktop = desktop;
    }

    private void AddWindow(Module module)
    {
        var window = new ModuleWindow(this, module);
        _windows.Add(module.Id, window);
    }

    private void CreateModule()
    {
        string? name = Prompt.Text("New Module", "Module name", "");
        if (string.IsNullOrWhiteSpace(name)) return;
        int offset = 28 * (_modules.Count % 6);
        var module = new Module { Name = name.Trim(), Left = 38 + offset, Top = 50 + offset, LinkOnFirstDrop = true };
        _modules.Add(module);
        if (!_visible) RestoreModules();
        AddWindow(module);
        SyncStackWindows();
        QueueSave();
    }

    private void CreateCardModule(string? card)
    {
        string? name = card ?? Prompt.Text("New Card Module", "Module name", "");
        if (string.IsNullOrWhiteSpace(name)) return;
        int offset = 28 * (_modules.Count % 6);
        var module = new Module { Name = name.Trim(), Left = 38 + offset, Top = 50 + offset,
            CardOnly = true, ShowsCards = true, Width = 300, Height = 280 };
        ModuleTheme.Find("Pine")!.ApplyTo(module);
        if (card is not null) ModuleCards.Add(module, card);
        _modules.Add(module);
        if (!_visible) RestoreModules();
        AddWindow(module);
        SyncStackWindows();
        QueueSave();
    }

    internal void RemoveModule(Module module)
    {
        var window = _windows[module.Id];
        string label = module.Notes.Any(line => line.Runs.Count > 0)
            ? $"Remove “{module.Name}” and its scratchpad?" : $"Remove “{module.Name}”?";
        if (MessageBox.Show(window, label, "Desktop Modules", MessageBoxButton.YesNo, MessageBoxImage.Question)
            != MessageBoxResult.Yes) return;
        window.AllowClose = true;
        window.Close();
        _windows.Remove(module.Id);
        _modules.Remove(module);
        ModuleStacks.Normalize(_modules);
        SyncStackWindows();
        QueueSave();
    }

    private void ToggleVisibility()
    {
        if (!_visible) { RestoreModules(); return; }
        _visible = false;
        _preview?.Close();
        foreach (var window in _windows.Values) window.Hide();
    }

    private void RestoreModules()
    {
        _visible = true;
        SyncStackWindows();
        foreach (var window in _windows.Values.Where(window => window.IsVisible))
        {
            window.WindowState = WindowState.Normal;
            WindowsShell.SendBehindApps(window, restore: true);
        }
        _windows.Values.FirstOrDefault(window => window.IsVisible)?.Activate();
    }

    internal IEnumerable<Module> StackTargets(Module host) => _modules.Where(module => module != host && module.Stack is null);

    internal void SyncStackWindows()
    {
        foreach (Module module in _modules.Where(module => !_visible || module.Stack?.Selected == false))
            if (_windows.TryGetValue(module.Id, out ModuleWindow? window) && window.IsVisible) window.Hide();
        foreach (Module module in _modules)
        {
            if (!_windows.TryGetValue(module.Id, out ModuleWindow? window)) continue;
            Module[] tabs = module.Stack is { } stack ? ModuleStacks.Members(_modules, stack.Id) : [];
            window.ConfigureStack(tabs);
            if (_visible && module.Stack?.Selected != false && !window.IsVisible) window.Show();
        }
    }

    internal void AttachTab(Module host, Module guest)
    {
        if (ModuleStacks.Attach(_modules, host, guest)) ShowStackTab(guest);
    }

    internal void MoveTab(Module module, int destination)
    {
        if (!ModuleStacks.Move(_modules, module, destination)) return;
        SyncStackWindows();
        QueueSave();
    }

    internal void SelectTab(Module module)
    {
        if (ModuleStacks.Select(_modules, module)) ShowStackTab(module);
    }

    internal void DetachTab(Module module)
    {
        if (ModuleStacks.Detach(_modules, module)) ShowStackTab(module);
    }

    internal bool CycleTab(Module module, int offset)
    {
        if (ModuleStacks.Adjacent(_modules, module, offset) is not Module next) return false;
        SelectTab(next);
        return true;
    }

    private void ShowStackTab(Module module)
    {
        _preview?.Close();
        SyncStackWindows();
        if (_visible && _windows.TryGetValue(module.Id, out ModuleWindow? window)) window.Activate();
        QueueSave();
    }

    internal void UpdateStackPlacement(Module module)
    {
        if (module.Stack is not { Selected: true } placement) return;
        foreach (Module member in ModuleStacks.Members(_modules, placement.Id))
        {
            if (member == module) continue;
            var membership = member.Stack!;
            member.Stack = placement with { Order = membership.Order, Selected = membership.Selected };
        }
    }

    internal void Preview(string path)
    {
        if (_preview is { IsVisible: true }) { _preview.Close(); return; }
        _preview = new PreviewWindow(path);
        _preview.Closed += (_, _) => _preview = null;
        _preview.Show();
    }

    internal async Task Receive(Module module, string[] paths, string? currentFolder)
    {
        if (_busy || module.CardOnly) return;
        if (module.Folder is null)
        {
            if (module.LinkOnFirstDrop)
            {
                try
                {
                    string folderToLink = Module.FolderForDrop(paths);
                    // Verify the folder can be listed before changing the module.
                    _ = Directory.EnumerateFileSystemEntries(folderToLink).FirstOrDefault();
                    module.SetFolder(folderToLink);
                }
                catch (Exception error) when (error is IOException or UnauthorizedAccessException or ArgumentException)
                {
                    ReportFailures("Couldn’t link this drop", [error.Message]);
                    return;
                }
            }
            else module.AddShortcuts(paths.Where(Path.Exists));
            QueueSave();
            return;
        }
        if (currentFolder is null) return;
        await MoveIntoFolder(module, currentFolder, paths);
    }

    internal async Task DropIntoFolder(Module module, string folder, string[] paths)
    {
        if (_busy || module.CardOnly || !Directory.Exists(folder)) return;
        await MoveIntoFolder(module, folder, paths, module.Folder is null ? module : null);
    }

    private async Task MoveIntoFolder(Module? target, string folder, string[] paths, Module? source = null)
    {
        var previousBatch = _moves.UndoBatch;
        _busy = true;
        RefreshMoveNotices();
        try
        {
            var result = await Task.Run(() =>
            {
                var errors = _moves.MoveInto(paths, folder, out List<string> moved);
                return (errors, moved);
            });
            if (source is not null)
            {
                RemoveTransferredShortcuts(source, result.moved);
                QueueSave();
            }
            if (target is not null && _windows.TryGetValue(target.Id, out ModuleWindow? window))
                window.ShowMoveNotice(result.moved.Count, folder, _moves.UndoBatch != previousBatch ? _moves.UndoBatch : null);
            ReportFailures("Some items couldn’t be moved", result.errors);
        }
        finally
        {
            _busy = false;
            RefreshDesktop();
            RefreshMoveNotices();
        }
    }

    internal Guid? CurrentUndoBatch => _busy ? null : _moves.UndoBatch;

    private void RefreshMoveNotices()
    {
        foreach (ModuleWindow module in _windows.Values) module.UpdateMoveNotice();
    }

    internal IEnumerable<Module> TransferTargets(Module source) => _modules.Where(target => target.Id != source.Id &&
        (source.Folder is null || !string.Equals(source.Folder, target.Folder, StringComparison.OrdinalIgnoreCase)));

    internal async Task Transfer(Module source, Module? target, string[] paths)
    {
        if (_busy || !_windows.ContainsKey(source.Id) || (target is not null && !_windows.ContainsKey(target.Id))) return;
        if (target is { Folder: null })
        {
            target.AddShortcuts(paths);
            RemoveTransferredShortcuts(source, paths);
            _windows[target.Id].RefreshFiles(true);
            _windows[source.Id].RefreshFiles(true);
            QueueSave();
            return;
        }
        await MoveIntoFolder(target, target?.Folder ?? Desktop, paths, source);
    }

    private static void RemoveTransferredShortcuts(Module source, IEnumerable<string> paths)
    {
        if (source.Folder is not null) return;
        var moved = paths.ToHashSet(StringComparer.OrdinalIgnoreCase);
        source.Shortcuts.RemoveAll(moved.Contains);
        foreach (string path in moved) source.IconPositions.Remove(path);
    }

    internal IEnumerable<SavedModuleTheme> SavedThemes => _themes.OrderBy(theme => theme.Name, StringComparer.CurrentCultureIgnoreCase);

    internal void SaveTheme(Module module, Window owner)
    {
        string? name = Prompt.Text("Save as Theme", "Theme name", "", owner)?.Trim();
        if (string.IsNullOrWhiteSpace(name)) return;
        if (_themes.Any(theme => string.Equals(theme.Name, name, StringComparison.CurrentCultureIgnoreCase)))
            throw new ArgumentException("That theme name is already in use. Choose another name.");
        var updated = new List<SavedModuleTheme>(_themes) { SavedModuleTheme.Capture(name, module) };
        LayoutStore.Write(ThemeFile, updated);
        _themes = updated;
    }

    [DllImport("user32.dll")] private static extern bool RegisterHotKey(IntPtr window,int id,uint modifiers,uint key);
    [DllImport("user32.dll")] private static extern bool UnregisterHotKey(IntPtr window,int id);
    private HwndSource? _searchHost;
    private bool _finding;

    private void SetSearchShortcut(bool enabled)
    {
        if (_searchHost != null)
        {
            UnregisterHotKey(_searchHost.Handle,1);
            _searchHost.Dispose();
            _searchHost = null;
        }
        if (!enabled) return;
        var host = new HwndSource(new HwndSourceParameters("Desktop Modules search") { ParentWindow = new IntPtr(-3), WindowStyle = 0 });
        if (!RegisterHotKey(host.Handle,1,0x4003,0x46))
        {
            host.Dispose();
            MessageBox.Show("Ctrl+Alt+F is already in use.","Desktop Modules");
            return;
        }
        host.AddHook(SearchMessage);
        _searchHost = host;
    }

    private IntPtr SearchMessage(IntPtr hwnd,int msg,IntPtr key,IntPtr data,ref bool handled)
    {
        if (msg == 0x0312 && key == (IntPtr)1)
        {
            handled = true;
            if (!_finding && !_busy) Dispatcher.InvokeAsync(FindFile);
        }
        return IntPtr.Zero;
    }

    private void FindFile()
    {
        if (_finding || _busy) return;
        _finding = true;
        try { SearchModules(); }
        finally { _finding = false; }
    }

    private void SearchModules()
    {
        var sources = _modules.Where(module => !module.CardOnly).Select(module => (module.Id, module.Name, module.Folder, Shortcuts: module.Shortcuts.ToArray())).ToArray();
        IEnumerable<Prompt.FileResult> Search(string query, CancellationToken cancellation)
        {
            foreach (var source in sources)
            {
                cancellation.ThrowIfCancellationRequested();
                if (source.Folder is string root)
                {
                    foreach (var match in FolderSearch.Find(root, query, cancellation).Take(150))
                        yield return new Prompt.FileResult(source.Id, source.Name, match.Path, match.Trail);
                }
                else
                {
                    foreach (string path in source.Shortcuts.Where(path => Path.GetFileName(path)
                                 .Contains(query, StringComparison.CurrentCultureIgnoreCase)).Take(150))
                        yield return new Prompt.FileResult(source.Id, source.Name, path, []);
                }
            }
        }
        if (Prompt.FindFile(Search) is not Prompt.FileResult result) return;
        if (!_visible) ToggleVisibility();
        if (_windows.TryGetValue(result.Module, out ModuleWindow? window))
        {
            if (_modules.FirstOrDefault(module => module.Id == result.Module) is Module module) SelectTab(module);
            window.ShowSearchResult(result);
        }
    }

    private LayoutBackup Snapshot() => new(1, "Windows", Home, Desktop, _modules, _islandSettings, _themes);

    private void ExportLayout()
    {
        var picker = new Microsoft.Win32.SaveFileDialog { Filter = "Desktop Modules layout (*.json)|*.json",
            FileName = "Desktop Modules Layout.json", AddExtension = true };
        if (picker.ShowDialog() == true) LayoutStore.Write(picker.FileName, Snapshot());
    }

    private void ImportLayout() => ImportLayout(false);

    private void ImportLayout(bool recovery)
    {
        if (_busy) return;
        var picker = new Microsoft.Win32.OpenFileDialog { Filter = "Desktop Modules layout (*.json)|*.json" };
        if (recovery) picker.InitialDirectory = Path.Combine(Settings,"Recovery");
        if (picker.ShowDialog() != true) return;
        LayoutBackup backup = LayoutBackup.Read(picker.FileName);
        List<Module> restored = backup.Restore(Home, Desktop);
        ModuleStacks.Normalize(restored);
        IslandSettings? island = backup.RestoreIsland(Home, Desktop);
        List<SavedModuleTheme>? themes = backup.RestoreThemes();
        string question = island is null && themes is null
            ? "Replace the current layout? Desktop Modules will save a recovery copy first."
            : "Replace the current layout? This also replaces your Island settings, note and tray, and your saved themes. Desktop Modules will save a recovery copy first.";
        if (MessageBox.Show(question, "Import Layout",
                MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes || _busy) return;
        LayoutStore.Write(Path.Combine(Settings, $"Layout before import {Guid.NewGuid()}.json"), Snapshot());
        _store.Save(restored);
        _save.Stop();
        foreach (ModuleWindow window in _windows.Values) { window.AllowClose = true; window.Close(); }
        _windows.Clear();
        _modules = restored;
        foreach (Module module in _modules) AddWindow(module);
        SyncStackWindows();
        if (themes is not null)
        {
            LayoutStore.Write(ThemeFile, themes);
            _themes = themes;
        }
        if (island is not null)
        {
            // Closing the Island saves its note, so it goes before the imported settings arrive.
            _island?.Close();
            _islandSettings = island;
            SaveIsland();
            SetSearchShortcut(island.SearchShortcut);
            if (island.Enabled) ShowIsland();
        }
    }

    internal async Task UndoMoves(Guid? batch = null)
    {
        if (_busy || !_moves.CanUndo || (batch is not null && batch != _moves.UndoBatch)) return;
        _busy = true;
        RefreshMoveNotices();
        try
        {
            var errors = await Task.Run(_moves.Undo);
            ReportFailures("Some items couldn’t be returned", errors);
        }
        finally
        {
            _busy = false;
            RefreshDesktop();
            RefreshMoveNotices();
        }
    }

    private static void ReportFailures(string heading, IReadOnlyList<string> errors)
    {
        if (errors.Count > 0) MessageBox.Show(string.Join("\n", errors), heading, MessageBoxButton.OK, MessageBoxImage.Warning);
    }

    internal void QueueSave()
    {
        if (!_canSave || Exiting) return;
        _save.Stop();
        _save.Start();
    }

    private void SaveNow()
    {
        _save.Stop();
        if (!_canSave) return;
        try { _store.Save(_modules); _reportedSaveError = false; }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            if (_reportedSaveError) return;
            _reportedSaveError = true;
            MessageBox.Show(error.Message, "Desktop Modules couldn’t save", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void Quit()
    {
        if (_busy) return;
        Exiting = true;
        SaveNow();
        Shutdown();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        SetSearchShortcut(false);
        _refresh.Stop();
        _updates.Stop();
        SaveNow();
        if (_tray is not null) { _tray.Visible = false; _tray.Dispose(); }
        base.OnExit(e);
    }

    internal static void TryAction(Action action, string title, Window? owner = null)
    {
        try { action(); }
        catch (OperationCanceledException) { }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or Win32Exception or ArgumentException or JsonException or InvalidDataException)
        {
            if (owner is { IsVisible: true }) MessageBox.Show(owner, error.Message, title);
            else MessageBox.Show(error.Message, title);
        }
    }
}
