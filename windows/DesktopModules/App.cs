using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Threading;
using DesktopModules.Core;
using Forms = System.Windows.Forms;

namespace DesktopModules.Windows;

internal sealed class App : Application
{
    private readonly LayoutStore _store = new(Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Desktop Modules", "layout.json"));
    private readonly FileMoves _moves = new(WindowsShell.Identity);
    private readonly Dictionary<Guid, ModuleWindow> _windows = [];
    private readonly DispatcherTimer _refresh = new() { Interval = TimeSpan.FromSeconds(1) };
    private readonly DispatcherTimer _save = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private List<Module> _modules = [];
    private Forms.NotifyIcon? _tray;
    private bool _visible = true;
    private bool _busy;
    private bool _activatedDesktop;
    private bool _canSave;
    private bool _reportedSaveError;
    private PreviewWindow? _preview;

    internal bool Exiting { get; private set; }
    internal bool IsMoving => _busy;

    [STAThread]
    private static void Main()
    {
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
        try
        {
            _modules = _store.Load() ??
                [new Module { Name = "Projects" }, new Module { Name = "Reference", Top = 310, Color = "#F4D1BB" }];
            _canSave = true;
        }
        catch (Exception error) when (error is JsonException or IOException or UnauthorizedAccessException)
        {
            MessageBox.Show($"Desktop Modules couldn’t read its saved layout.\n\n{error.Message}", "Desktop Modules");
            Shutdown(1);
            return;
        }
        _save.Tick += (_, _) => SaveNow();
        _refresh.Tick += (_, _) => RefreshDesktop();
        CreateTray();
        foreach (Module module in _modules) AddWindow(module);
        _refresh.Start();
    }

    private void CreateTray()
    {
        var menu = new Forms.ContextMenuStrip();
        menu.Items.Add("New Module…", null, (_, _) => CreateModule());
        var visibility = menu.Items.Add("Hide Modules", null, (_, _) => ToggleVisibility());
        var restore = menu.Items.Add("Bring Modules Into View", null, (_, _) => RestoreModules());
        menu.Items.Add(new Forms.ToolStripSeparator());
        var undo = menu.Items.Add("Undo Last File Move", null, async (_, _) => await UndoMoves());
        menu.Items.Add(new Forms.ToolStripSeparator());
        var quit = menu.Items.Add("Quit Desktop Modules", null, (_, _) => Quit());
        menu.Opening += (_, _) =>
        {
            visibility.Text = _visible ? "Hide Modules" : "Show Modules";
            undo.Enabled = !_busy && _moves.CanUndo;
            restore.Enabled = _windows.Count > 0;
            quit.Enabled = !_busy;
        };
        _tray = new Forms.NotifyIcon { Icon = System.Drawing.SystemIcons.Application, Text = "Desktop Modules",
            Visible = true, ContextMenuStrip = menu };
        _tray.DoubleClick += (_, _) => RestoreModules();
    }

    private void RefreshDesktop()
    {
        if (!_visible) return;
        bool desktop = WindowsShell.DesktopHasFocus();
        foreach (ModuleWindow window in _windows.Values)
        {
            window.RefreshFiles();
            if (desktop && !_activatedDesktop) WindowsShell.SendBehindApps(window, restore: true);
        }
        _activatedDesktop = desktop;
    }

    private void AddWindow(Module module)
    {
        var window = new ModuleWindow(this, module);
        _windows.Add(module.Id, window);
        if (_visible) window.Show();
    }

    private void CreateModule()
    {
        string? name = Prompt.Text("New Module", "Module name", "");
        if (string.IsNullOrWhiteSpace(name)) return;
        int offset = 28 * (_modules.Count % 6);
        var module = new Module { Name = name.Trim(), Left = 38 + offset, Top = 50 + offset };
        _modules.Add(module);
        if (!_visible) RestoreModules();
        AddWindow(module);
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
        foreach (var window in _windows.Values)
        {
            if (!window.IsVisible) window.Show();
            window.WindowState = WindowState.Normal;
            WindowsShell.SendBehindApps(window, restore: true);
        }
        if (_windows.Count > 0) _windows.Values.First().Activate();
    }

    internal void Preview(string path)
    {
        if (_preview is { IsVisible: true }) { _preview.Close(); return; }
        _preview = new PreviewWindow(path);
        _preview.Closed += (_, _) => _preview = null;
        _preview.Show();
    }

    internal async Task Receive(Module module, string[] paths)
    {
        if (_busy) return;
        if (module.Folder is null) { module.AddShortcuts(paths.Where(Path.Exists)); QueueSave(); return; }
        string folder = module.Folder;
        _busy = true;
        try
        {
            var errors = await Task.Run(() => _moves.MoveInto(paths, folder));
            ReportFailures("Some items couldn’t be moved", errors);
        }
        finally
        {
            _busy = false;
            RefreshDesktop();
        }
    }

    private async Task UndoMoves()
    {
        if (_busy || !_moves.CanUndo) return;
        _busy = true;
        try
        {
            var errors = await Task.Run(_moves.Undo);
            ReportFailures("Some items couldn’t be returned", errors);
        }
        finally
        {
            _busy = false;
            RefreshDesktop();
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
        _refresh.Stop();
        SaveNow();
        if (_tray is not null) { _tray.Visible = false; _tray.Dispose(); }
        base.OnExit(e);
    }

    internal static void TryAction(Action action, string title, Window? owner = null)
    {
        try { action(); }
        catch (OperationCanceledException) { }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or Win32Exception or ArgumentException)
        {
            if (owner is { IsVisible: true }) MessageBox.Show(owner, error.Message, title);
            else MessageBox.Show(error.Message, title);
        }
    }
}
