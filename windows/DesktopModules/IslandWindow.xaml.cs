using System;
using Forms = System.Windows.Forms;
using DesktopModules.Core;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;

namespace DesktopModules.Windows;

internal sealed class IslandSettings
{
    internal static readonly string[] Themes = ["Default", .. ModuleTheme.All.Select(theme => theme.Name)];
    public string AtRest { get; set; } = "Clock";
    public string Theme { get; set; } = "Default";
    public string City { get; set; } = "";
    public DateTimeOffset? Reminder { get; set; }
    public string ReminderText { get; set; } = "";
    public int Growth { get; set; }
    public DateOnly? Watered { get; set; }
    public bool SearchShortcut { get; set; }
    public bool Enabled { get; set; }
    public string Note { get; set; } = "";
    public string[] Tray { get; set; } = [];
}

internal partial class IslandWindow : Window
{
    private const double CompactWidth = 184;
    private const double ExpandedWidth = 454;
    private static readonly TimeZoneInfo Toronto = TimeZoneInfo.FindSystemTimeZoneById("Eastern Standard Time");
    private static readonly TimeZoneInfo London = TimeZoneInfo.FindSystemTimeZoneById("GMT Standard Time");
    private static readonly TimeZoneInfo Tokyo = TimeZoneInfo.FindSystemTimeZoneById("Tokyo Standard Time");
    private readonly Microsoft.VisualBasic.Devices.ComputerInfo _computer = new();
    private Point? _trayOrigin;
    private readonly IslandSettings _settings;
    private readonly Action _save;
    private readonly DispatcherTimer _clock = new() { Interval = TimeSpan.FromSeconds(1) };
    private readonly DispatcherTimer _saveNote = new() { Interval = TimeSpan.FromMilliseconds(400) };
    private bool _expanded;
    private bool _showingTray;
    private DateTimeOffset? _focusEnd;
    private DateTimeOffset? _focusCompletedUntil;
    private TimeSpan _focusDuration;
    private string? _dropConfirmation;
    private DateTimeOffset _dropConfirmationUntil;

    internal IslandWindow(IslandSettings settings, Action save)
    {
        _settings = settings;
        _save = save;
        InitializeComponent();
        CardDrag.Attach(WorldClockGrip, "World Clock");
        CardDrag.Attach(NotepadGrip, "Notepad");
        CardDrag.Attach(SystemGrip, "System Monitor");
        CardDrag.Attach(LifeGrip, "Game of Life");
        InitializeTools();
        Note.Text = settings.Note;
        _saveNote.Stop();
        _saveNote.Tick += (_, _) => FlushNote();
        _clock.Tick += (_, _) => { UpdateClock(); TickTools(); };
        SystemParameters.StaticPropertyChanged += WorkAreaChanged;
        Closed += (_, _) =>
        {
            SystemParameters.StaticPropertyChanged -= WorkAreaChanged;
            _clock.Stop();
            _toolsClosed.Cancel();
            Clips.Items.Clear();
            if (_saveNote.IsEnabled) FlushNote();
        };
        UpdateTray();
        ApplyTheme();
        UpdateClock();
        PositionWindow();
        _clock.Start();
    }

    private SolidColorBrush _selectedTab = Brushes.White;

    internal void ApplyTheme()
    {
        var theme = IslandSettings.Themes.Contains(_settings.Theme) ? ModuleTheme.Find(_settings.Theme) : null;
        IslandSurface.Background = theme is null ? Visuals.Brush("#101113") :
            Visuals.ModuleBackground(Visuals.ReadColor(theme.Color), theme.Style, 0, 100, null, theme);
        bool dark = theme is null || Visuals.IsDark(Visuals.ReadColor(theme.Color));
        _selectedTab = Visuals.Brush(theme?.Accent ?? "#EEB768");
        Resources["Accent"] = _selectedTab;
        Resources["Ink"] = Visuals.Brush(dark ? "#F6F5F3" : "#211C1A");
        Resources["Muted"] = Visuals.Brush(dark ? "#DFDFE0" : "#484140");
        Resources["Heading"] = theme is null ? Resources["Ink"] : _selectedTab;
        Resources["Card"] = Visuals.Brush(theme is null ? "#222223" : dark ? "#57000000" : "#88FFFFFF");
        Resources["ButtonFill"] = Visuals.Brush(dark ? "#303032" : "#DDFFFFFF");
        Resources["Paper"] = Visuals.Brush(theme?.Scratchpad.Paper ?? "#FFE17D");
        Resources["PaperInk"] = Visuals.Brush(theme?.Scratchpad.Text ?? "#3E2A11");
        DrawLife();
        SetPane(_showingTray, _tools);
    }

    private void WorkAreaChanged(object? sender, System.ComponentModel.PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(SystemParameters.WorkArea)) PositionWindow();
    }

    private void PositionWindow()
    {
        Rect area = SystemParameters.WorkArea;
        Width = Math.Min(_expanded ? ExpandedWidth : CompactWidth, area.Width);
        Left = area.Left + (area.Width - Width) / 2;
        Top = area.Top + 8;
    }

    private void ToggleExpanded(object sender, RoutedEventArgs e)
    {
        if (_expanded) { SetExpanded(false); return; }
        UpdateClock();
        bool hasDrop = _dropConfirmation is not null;
        bool openFocus = !hasDrop && (_focusEnd is not null || _focusCompletedUntil is not null);
        if (hasDrop || openFocus) SetPane(hasDrop);
        SetExpanded(true);
        if (openFocus) StopButton.Focus();
    }

    private void SetExpanded(bool expanded)
    {
        _expanded = expanded;
        Dashboard.Visibility = expanded ? Visibility.Visible : Visibility.Collapsed;
        UpdateClock();
        PositionWindow();
    }

    private void IslandKeyDown(object sender, KeyEventArgs e)
    {
        if (!_expanded) return;
        if (Keyboard.Modifiers == ModifierKeys.Control && e.Key is Key.D1 or Key.D2 or Key.D3)
        {
            SetPane(e.Key == Key.D2, e.Key == Key.D3);
            (_tools ? ToolsTab : _showingTray ? TrayTab : HomeTab).Focus();
            e.Handled = true;
            return;
        }
        if (e.Key != Key.Escape) return;
        SetExpanded(false);
        ClockToggle.Focus();
        e.Handled = true;
    }

    private void ShowHome(object sender, RoutedEventArgs e) => SetPane(false);

    private void ShowTray(object sender, RoutedEventArgs e) => SetPane(true);

    private void ShowTools(object sender, RoutedEventArgs e) => SetPane(false,true);

    private void SetPane(bool tray, bool tools = false)
    {
        _tools = tools;
        ToolsPane.Visibility = tools ? Visibility.Visible : Visibility.Collapsed;
        _showingTray = tray;
        HomePane.Visibility = tray || tools ? Visibility.Collapsed : Visibility.Visible;
        TrayPane.Visibility = tray ? Visibility.Visible : Visibility.Collapsed;
        var activeInk = Visuals.IsDark(_selectedTab.Color) ? Brushes.White : Brushes.Black;
        var inactive = (Brush)Resources["ButtonFill"];
        ToolsTab.Background = tools ? _selectedTab : inactive;
        ToolsTab.Foreground = tools ? activeInk : (Brush)Resources["Ink"];
        HomeTab.Background = tray || tools ? inactive : _selectedTab;
        TrayTab.Background = tray ? _selectedTab : inactive;
        HomeTab.Foreground = tray || tools ? (Brush)Resources["Ink"] : activeInk;
        TrayTab.Foreground = tray ? activeInk : (Brush)Resources["Ink"];
        UpdateClock();
    }

    private static string PowerLabel()
    {
        var power = Forms.SystemInformation.PowerStatus;
        var charge = power.BatteryChargeStatus;
        if (charge == Forms.BatteryChargeStatus.Unknown) return "Power unknown";
        if (charge.HasFlag(Forms.BatteryChargeStatus.NoSystemBattery)) return "AC power";
        string suffix = charge.HasFlag(Forms.BatteryChargeStatus.Charging) ? " charging" :
            power.PowerLineStatus == Forms.PowerLineStatus.Online ? " plugged in" : " battery";
        float level = power.BatteryLifePercent;
        return level is >= 0 and <= 1 ? $"{level:P0}{suffix}" : "Power unknown";
    }

    internal void UpdateClock()
    {
        DateTimeOffset now = DateTimeOffset.UtcNow;
        if (_focusEnd is { } end && end <= now)
        {
            _focusEnd = null;
            _focusCompletedUntil = now.AddSeconds(3);
        }
        if (_focusCompletedUntil <= now) _focusCompletedUntil = null;
        if (_dropConfirmation is not null && _dropConfirmationUntil <= now)
        {
            _dropConfirmation = null;
            TrayStatus.Text = TrayHint;
        }

        bool focusComplete = _focusCompletedUntil is not null;
        string focusText = focusComplete ? "Focus complete" : "Focus";
        double progress = 0;
        if (_focusEnd is { } activeEnd)
        {
            TimeSpan remainingTime = activeEnd - now;
            int seconds = (int)Math.Ceiling(remainingTime.TotalSeconds);
            progress = Math.Clamp(1 - remainingTime / _focusDuration, 0, 1);
            focusText = $"Focus  {seconds / 60:00}:{seconds % 60:00}";
        }
        bool trayPreview = !_expanded && _dropConfirmation is not null;
        bool showRing = !trayPreview && _focusEnd is not null;
        FocusRing.Visibility = showRing ? Visibility.Visible : Visibility.Collapsed;
        CompactCheck.Visibility = trayPreview || focusComplete ? Visibility.Visible : Visibility.Collapsed;
        if (showRing) FocusArc.Data = ProgressArc(progress);
        CompactTime.Text = trayPreview ? _dropConfirmation! :
            _focusEnd is not null || focusComplete ? focusText : _settings.AtRest switch
            {
                "Calendar" => now.ToLocalTime().ToString("ddd, MMM d", CultureInfo.CurrentCulture),
                "Battery" => PowerLabel(),
                _ => now.ToLocalTime().ToString("t", CultureInfo.CurrentCulture)
            };
        FocusStatus.Text = focusText;
        StopButton.Visibility = _focusEnd is not null || focusComplete ? Visibility.Visible : Visibility.Collapsed;
        StopButton.Content = focusComplete ? "Dismiss" : "Stop";
        AutomationProperties.SetName(ClockToggle, _expanded ? "Collapse Island" :
            trayPreview ? "Open Tray" : _focusEnd is not null || focusComplete ? "Open Focus controls" : "Expand Island");
        AutomationProperties.SetHelpText(ClockToggle, CompactTime.Text);
        if ((_expanded && !_showingTray && !_tools) || TorontoTime.Text.Length == 0)
        {
            var uptime = TimeSpan.FromMilliseconds(Environment.TickCount64);
            double memory = 1 - (double)_computer.AvailablePhysicalMemory / _computer.TotalPhysicalMemory;
            SystemStatus.Text = $"RAM {memory:P0}   ·   Up {(int)uptime.TotalHours}h {uptime.Minutes}m   ·   {PowerLabel()}";
            TorontoTime.Text = TimeZoneInfo.ConvertTime(now, Toronto).ToString("t", CultureInfo.CurrentCulture);
            LondonTime.Text = TimeZoneInfo.ConvertTime(now, London).ToString("t", CultureInfo.CurrentCulture);
            TokyoTime.Text = TimeZoneInfo.ConvertTime(now, Tokyo).ToString("t", CultureInfo.CurrentCulture);
        }
    }

    private static Geometry ProgressArc(double progress)
    {
        if (progress <= 0) return Geometry.Empty;
        const double radius = 8;
        double angle = 2 * Math.PI * progress;
        var end = new Point(9 + radius * Math.Sin(angle), 9 - radius * Math.Cos(angle));
        var geometry = new StreamGeometry();
        using (StreamGeometryContext context = geometry.Open())
        {
            context.BeginFigure(new Point(9, 1), false, false);
            context.ArcTo(end, new Size(radius, radius), 0, progress > 0.5, SweepDirection.Clockwise, true, false);
        }
        geometry.Freeze();
        return geometry;
    }

    private void StartFocus(object sender, RoutedEventArgs e)
    {
        if (sender is not Button { Tag: string duration } ||
            !int.TryParse(duration, CultureInfo.InvariantCulture, out int minutes)) return;
        _focusCompletedUntil = null;
        _focusDuration = TimeSpan.FromMinutes(minutes);
        _focusEnd = DateTimeOffset.UtcNow + _focusDuration;
        UpdateClock();
    }

    private void StopFocus(object sender, RoutedEventArgs e)
    {
        _focusCompletedUntil = null;
        _focusEnd = null;
        UpdateClock();
    }

    private void NoteChanged(object sender, TextChangedEventArgs e)
    {
        _settings.Note = Note.Text;
        if (NotePrompt is not null) NotePrompt.Visibility = Note.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
        _saveNote.Stop();
        _saveNote.Start();
    }

    private void FlushNote()
    {
        _saveNote.Stop();
        _save();
    }

    private void BeginTrayDrag(object sender, MouseButtonEventArgs e)
    {
        _trayOrigin = e.OriginalSource is DependencyObject source &&
            ItemsControl.ContainerFromElement(TrayItems, source) is ListBoxItem ? e.GetPosition(TrayItems) : null;
    }

    private void DragTrayItem(object sender, MouseEventArgs e)
    {
        if (e.LeftButton != MouseButtonState.Pressed || _trayOrigin is not Point origin ||
            TrayItems.SelectedItem is not TrayEntry item) return;
        var delta = e.GetPosition(TrayItems) - origin;
        if (Math.Abs(delta.X) < SystemParameters.MinimumHorizontalDragDistance &&
            Math.Abs(delta.Y) < SystemParameters.MinimumVerticalDragDistance) return;
        _trayOrigin = null;
        if (!Path.Exists(item.Path)) { TrayStatus.Text = "Item is unavailable"; return; }
        DragDrop.DoDragDrop(TrayItems, new DataObject(DataFormats.FileDrop, new[] { item.Path }), DragDropEffects.Copy);
    }

    private void IslandDragOver(object sender, DragEventArgs e)
    {
        if (!e.Data.GetDataPresent(DataFormats.FileDrop, false)) return;
        // A drop adds a reference, so advertise an operation that leaves the original in place.
        e.Effects = (e.AllowedEffects & DragDropEffects.Link) != 0
            ? DragDropEffects.Link : e.AllowedEffects & DragDropEffects.Copy;
        e.Handled = true;
    }

    private void IslandDrop(object sender, DragEventArgs e)
    {
        if (e.Data.GetData(DataFormats.FileDrop, false) is not string[] paths) return;
        IslandDragOver(sender, e);
        if (e.Effects == DragDropEffects.None) return;
        string[] items = _settings.Tray.Concat(paths.Where(path => Path.IsPathFullyQualified(path) && Path.Exists(path)))
            .Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
        int added = items.Length - _settings.Tray.Length;
        _settings.Tray = items;
        if (added != 0) _save();
        _dropConfirmation = added > 0 ? $"{added} added" : "Already in Tray";
        _dropConfirmationUntil = DateTimeOffset.UtcNow.AddSeconds(4);
        UpdateTray(_dropConfirmation);
        if (_expanded) SetPane(true);
        else UpdateClock();
    }

    private sealed record TrayEntry(string Path)
    {
        public string Name => System.IO.Path.GetFileName(System.IO.Path.TrimEndingDirectorySeparator(Path)) is { Length: > 0 } name
            ? name : Path;
    }

    private void UpdateTray(string? status = null)
    {
        TrayItems.ItemsSource = _settings.Tray.Select(path => new TrayEntry(path)).ToArray();
        TrayStatus.Text = status ?? TrayHint;
        UpdateTrayButtons();
    }

    private string TrayHint => _settings.Tray.Length == 0
        ? "Drop files or folders here" : "Drop more files or folders here";

    private void TraySelectionChanged(object sender, SelectionChangedEventArgs e) => UpdateTrayButtons();

    private void UpdateTrayButtons()
    {
        if (OpenItem is null || RevealItem is null || RemoveItem is null) return;
        bool selected = TrayItems.SelectedItem is TrayEntry;
        OpenItem.IsEnabled = RevealItem.IsEnabled = RemoveItem.IsEnabled = selected;
    }

    private void OpenTrayItem(object sender, RoutedEventArgs e)
    {
        if (TrayItems.SelectedItem is TrayEntry item)
            App.TryAction(() => WindowsShell.Open(item.Path), "Couldn’t open the item", this);
    }

    private void RevealTrayItem(object sender, RoutedEventArgs e)
    {
        if (TrayItems.SelectedItem is TrayEntry item)
            App.TryAction(() => WindowsShell.Reveal(item.Path), "Couldn’t show the item in Explorer", this);
    }

    private void RemoveTrayItem(object sender, RoutedEventArgs e)
    {
        if (TrayItems.SelectedItem is not TrayEntry item) return;
        _settings.Tray = _settings.Tray.Where(path => !string.Equals(path, item.Path, StringComparison.OrdinalIgnoreCase)).ToArray();
        _save();
        UpdateTray();
    }
}
