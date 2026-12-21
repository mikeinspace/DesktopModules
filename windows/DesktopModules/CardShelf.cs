using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using DesktopModules.Core;
using Forms = System.Windows.Forms;

namespace DesktopModules.Windows;

/// <summary>Reusable card collection for standalone modules and file sidebars.
/// Live cards are updated by the visible desktop refresh only.</summary>
internal sealed class CardShelf : DockPanel
{
    private readonly Module _module;
    private readonly Action _save;
    private readonly ScrollViewer _scroll = new() { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled };
    private readonly WrapPanel _tiles = new();
    private readonly Dictionary<string, Border> _cards = [];
    private readonly Dictionary<string, Action> _refresh = [];
    private readonly TextBlock _empty = new() { Text = "Choose + Add Card to get started.", TextWrapping = TextWrapping.Wrap, Margin = new Thickness(8) };
    private readonly Button _add = new() { Content = "+ Add Card", Padding = new Thickness(6, 3, 6, 3), Margin = new Thickness(0, 0, 0, 4), HorizontalAlignment = HorizontalAlignment.Right };
    private static readonly Brush White = Visuals.Brush("#F8FAFC");
    private static readonly Brush Muted = Visuals.Brush("#AFB9CD");
    private static readonly Brush Accent = Visuals.Brush("#79E5BF");
    private static readonly Brush ButtonFill = Visuals.Brush("#393F50");

    internal CardShelf(Module module, Action save)
    {
        _module = module;
        _save = save;
        _module.Cards = ModuleCards.Normalize(_module.Cards);
        _add.Click += (_, _) => OpenAddMenu(_add);
        SetDock(_add, Dock.Top);
        Children.Add(_add);
        SetDock(_empty, Dock.Top);
        Children.Add(_empty);
        _scroll.Content = _tiles;
        Children.Add(_scroll);
        SizeChanged += (_, _) => Reflow();
        _scroll.ScrollChanged += (_, e) => { if (e.ViewportWidthChange != 0) Reflow(); };
        Rebuild();
    }

    internal void ApplyAppearance(Brush ink)
    {
        _empty.Foreground = ink;
        _add.Foreground = ink;
        _add.Background = Brushes.Transparent;
        _add.BorderBrush = ink;
    }

    internal void OpenAddMenu(FrameworkElement anchor)
    {
        var menu = new ContextMenu { PlacementTarget = anchor, Placement = PlacementMode.Bottom };
        foreach (string card in ModuleCards.Available.Where(card => !_module.Cards.Contains(card)))
            AddCommand(menu, card, () =>
            {
                if (ModuleCards.Add(_module, card)) { Rebuild(); _save(); }
            });
        if (menu.Items.Count == 0) menu.Items.Add(new MenuItem { Header = "All cards added", IsEnabled = false });
        menu.IsOpen = true;
    }

    internal void Rebuild()
    {
        foreach (string removed in _cards.Keys.Where(name => !_module.Cards.Contains(name)).ToArray())
        {
            _cards.Remove(removed);
            _refresh.Remove(removed);
        }
        _tiles.Children.Clear();
        foreach (string name in _module.Cards)
        {
            if (!_cards.TryGetValue(name, out var card)) _cards[name] = card = Build(name);
            _tiles.Children.Add(card);
        }
        _empty.Visibility = _cards.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        Reflow();
    }

    internal void Tick()
    {
        if (!IsVisible) return;
        foreach (Action update in _refresh.Values) update();
    }

    private void Reflow()
    {
        double width = _scroll.ViewportWidth;
        if (!double.IsFinite(width) || width <= 0) width = ActualWidth - 18;
        if (width <= 0) return;
        int columns = _module.CardOnly && _cards.Count > 1 ? Math.Max(1, (int)(width / 214)) : 1;
        columns = Math.Min(columns, _cards.Count == 0 ? 1 : _cards.Count);
        double tileWidth = Math.Max(1, Math.Floor(width / columns) - 6);
        foreach (var card in _cards.Values) if (Math.Abs(card.Width - tileWidth) > 0.5 || double.IsNaN(card.Width)) card.Width = tileWidth;
    }

    internal int CardCount => _tiles.Children.Count;

    private static void AddCommand(ContextMenu menu, string title, Action action, bool enabled = true)
    {
        var item = new MenuItem { Header = title, IsEnabled = enabled };
        item.Click += (_, _) => action();
        menu.Items.Add(item);
    }

    private Border Build(string name)
    {
        Brush surface = name switch
        {
            "World Clock" => Visuals.Brush("#252647"),
            "Battery" => Visuals.Brush("#23473F"),
            "Notepad" => Visuals.Brush("#403A28"),
            "Game of Life" => Visuals.Brush("#233840"),
            _ => Visuals.Brush("#293241")
        };
        var shell = new Border { CornerRadius = new CornerRadius(10), Background = SystemParameters.HighContrast ? SystemColors.WindowBrush : surface,
            Margin = new Thickness(3), Padding = new Thickness(9), Height = 190 };
        TextElementForeground(shell, SystemParameters.HighContrast ? SystemColors.WindowTextBrush : White);
        var layout = new DockPanel();
        shell.Child = layout;
        var head = new DockPanel { Margin = new Thickness(0, 0, 0, 7) };
        DockPanel.SetDock(head, Dock.Top);
        layout.Children.Add(head);
        var options = MakeButton("⋯");
        options.Padding = new Thickness(5, 0, 5, 0);
        AutomationProperties.SetName(options, name + " card options");
        options.ToolTip = name + " card options";
        DockPanel.SetDock(options, Dock.Right);
        head.Children.Add(options);
        var title = Label("⠿  " + name, 13, FontWeights.SemiBold);
        CardDrag.Attach(title, name);
        title.VerticalAlignment = VerticalAlignment.Center;
        head.Children.Add(title);
        options.Click += (_, _) =>
        {
            int index = _module.Cards.IndexOf(name);
            var menu = new ContextMenu { PlacementTarget = options, Placement = PlacementMode.Bottom };
            AddCommand(menu, "Move Earlier", () => { if (ModuleCards.Move(_module, name, -1)) { Rebuild(); _save(); } }, index > 0);
            AddCommand(menu, "Move Later", () => { if (ModuleCards.Move(_module, name, 1)) { Rebuild(); _save(); } }, index < _module.Cards.Count - 1);
            menu.Items.Add(new Separator());
            AddCommand(menu, "Remove Card", () => { _module.Cards.Remove(name); Rebuild(); _save(); });
            menu.IsOpen = true;
        };
        layout.Children.Add(name switch
        {
            "World Clock" => WorldClock(name),
            "Battery" => Battery(name),
            "System Monitor" => SystemMonitor(name),
            "Notepad" => Notepad(),
            "Calculator" => Calculator(),
            "Game of Life" => LifeBoard(name),
            _ => new TextBlock { Text = "Card unavailable." }
        });
        return shell;
    }

    private static void TextElementForeground(DependencyObject element, Brush ink) =>
        System.Windows.Documents.TextElement.SetForeground(element, ink);

    private static TextBlock Label(string text, double size = 12, FontWeight? weight = null) =>
        new() { Text = text, FontSize = size, FontWeight = weight ?? FontWeights.Normal, TextTrimming = TextTrimming.CharacterEllipsis };
    private static Button MakeButton(string title) => new()
    {
        Content = title, Padding = new Thickness(4, 2, 4, 2), Margin = new Thickness(2),
        Background = SystemParameters.HighContrast ? SystemColors.ControlBrush : ButtonFill,
        Foreground = SystemParameters.HighContrast ? SystemColors.ControlTextBrush : White,
        BorderThickness = new Thickness(0), MinHeight = 22
    };

    private FrameworkElement WorldClock(string key)
    {
        var body = new StackPanel();
        var zones = new[] { ("Toronto", "Eastern Standard Time"), ("London", "GMT Standard Time"), ("Tokyo", "Tokyo Standard Time") };
        var readings = new List<(TextBlock Label, TimeZoneInfo Zone)>();
        foreach (var (city, id) in zones)
        {
            var row = new DockPanel { Margin = new Thickness(0, 10, 0, 5) };
            var time = Label("", 18, FontWeights.SemiBold);
            SetDock(time, Dock.Right);
            row.Children.Add(time);
            row.Children.Add(Label(city, 13));
            body.Children.Add(row);
            readings.Add((time, TimeZoneInfo.FindSystemTimeZoneById(id)));
        }
        _refresh[key] = () =>
        {
            var now = DateTimeOffset.UtcNow;
            foreach (var (label, zone) in readings) label.Text = TimeZoneInfo.ConvertTime(now, zone).ToString("t", CultureInfo.CurrentCulture);
        };
        _refresh[key]();
        return body;
    }

    private FrameworkElement Battery(string key)
    {
        var body = new StackPanel();
        var value = Label("", 29, FontWeights.Bold);
        var bar = new ProgressBar { Height = 8, Maximum = 100, Margin = new Thickness(0, 9, 0, 7), Foreground = Accent };
        var state = Label("");
        body.Children.Add(value); body.Children.Add(bar); body.Children.Add(state);
        _refresh[key] = () =>
        {
            var power = Forms.SystemInformation.PowerStatus;
            var charge = power.BatteryChargeStatus;
            bool absent = charge != Forms.BatteryChargeStatus.Unknown && charge.HasFlag(Forms.BatteryChargeStatus.NoSystemBattery);
            float level = power.BatteryLifePercent;
            bool known = !absent && charge != Forms.BatteryChargeStatus.Unknown && level is >= 0 and <= 1;
            value.Text = absent ? "AC power" : known ? $"{level:P0}" : "Unknown";
            bar.Visibility = known ? Visibility.Visible : Visibility.Collapsed;
            bar.Value = known ? level * 100 : 0;
            state.Text = absent ? "No battery detected" : known && charge.HasFlag(Forms.BatteryChargeStatus.Charging) ? "Charging" :
                power.PowerLineStatus == Forms.PowerLineStatus.Online ? "Plugged in" : "On battery";
        };
        _refresh[key]();
        return body;
    }

    private FrameworkElement SystemMonitor(string key)
    {
        var body = new StackPanel();
        var memory = Label("", 23, FontWeights.Bold);
        var bar = new ProgressBar { Height = 8, Maximum = 100, Margin = new Thickness(0, 8, 0, 12), Foreground = Accent };
        var uptime = Label("");
        body.Children.Add(Label("Memory usage")); body.Children.Add(memory); body.Children.Add(bar); body.Children.Add(uptime);
        var computer = new Microsoft.VisualBasic.Devices.ComputerInfo();
        _refresh[key] = () =>
        {
            double usage = computer.TotalPhysicalMemory == 0 ? 0 :
                Math.Clamp(1 - (double)computer.AvailablePhysicalMemory / computer.TotalPhysicalMemory, 0, 1);
            memory.Text = $"{usage:P0}"; bar.Value = usage * 100;
            var up = TimeSpan.FromMilliseconds(Environment.TickCount64);
            uptime.Text = $"Uptime {(int)up.TotalHours}h {up.Minutes}m";
        };
        _refresh[key]();
        return body;
    }

    private FrameworkElement Notepad()
    {
        var input = new TextBox { Text = _module.CardNote, AcceptsReturn = true, TextWrapping = TextWrapping.Wrap,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Padding = new Thickness(7), Background = Visuals.Brush("#FFF2C8"),
            Foreground = Visuals.Brush("#3D3020"), BorderThickness = new Thickness(0) };
        AutomationProperties.SetName(input, "Card note");
        input.TextChanged += (_, _) => { _module.CardNote = input.Text; _save(); };
        return input;
    }

    private FrameworkElement Calculator()
    {
        var panel = new DockPanel();
        var display = Label("0", 21, FontWeights.Bold);
        display.TextAlignment = TextAlignment.Right;
        display.Margin = new Thickness(0, 0, 4, 4);
        SetDock(display, Dock.Top);
        panel.Children.Add(display);
        var keys = new UniformGrid { Columns = 4, Rows = 5 };
        panel.Children.Add(keys);
        decimal? stored = null;
        string? pending = null;
        bool fresh = true;
        void Press(string key)
        {
            if (key == "C") { display.Text = "0"; stored = null; pending = null; fresh = true; return; }
            if (key.Length == 1 && (char.IsDigit(key[0]) || key == "."))
            {
                if (fresh || display.Text == "Error") { display.Text = key == "." ? "0." : key; fresh = false; }
                else if (display.Text.Length < 20 && (key != "." || !display.Text.Contains('.')))
                    display.Text = display.Text == "0" && key != "." ? key : display.Text + key;
                return;
            }
            if (!decimal.TryParse(display.Text, NumberStyles.Number, CultureInfo.InvariantCulture, out decimal value)) return;
            try
            {
                if (stored is decimal previous && pending is not null && !fresh)
                    value = pending switch { "+" => previous + value, "−" => previous - value, "×" => previous * value, "÷" => previous / value, _ => value };
                display.Text = value.ToString("G", CultureInfo.InvariantCulture);
                stored = key == "=" ? null : value;
                pending = key == "=" ? null : key;
                fresh = true;
            }
            catch (ArithmeticException) { display.Text = "Error"; stored = null; pending = null; fresh = true; }
        }
        foreach (string key in new[] { "C", "", "", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "", "0", ".", "=" })
        {
            var button = MakeButton(key);
            if (key.Length == 0) { button.Visibility = Visibility.Hidden; keys.Children.Add(button); continue; }
            button.MinHeight = 16; button.Padding = new Thickness(2, 0, 2, 0);
            button.Click += (_, _) => Press(key);
            keys.Children.Add(button);
        }
        return panel;
    }

    private FrameworkElement LifeBoard(string key)
    {
        const int width = 12;
        bool[] cells = new bool[width * 6];
        var panel = new DockPanel();
        var controls = new StackPanel { Orientation = Orientation.Horizontal };
        var play = MakeButton("Play");
        var step = MakeButton("Step");
        var reset = MakeButton("Reset");
        controls.Children.Add(play); controls.Children.Add(step); controls.Children.Add(reset);
        SetDock(controls, Dock.Bottom); panel.Children.Add(controls);
        var board = new UniformGrid { Columns = width, Rows = 6, Margin = new Thickness(0, 1, 0, 4) };
        panel.Children.Add(board);
        bool running = false;
        void Draw()
        {
            for (int i = 0; i < cells.Length; i++) ((Button)board.Children[i]).Background =
                cells[i] ? Visuals.Brush("#C6FF79") : Visuals.Brush("#36484C");
        }
        void Reset()
        {
            Array.Clear(cells);
            foreach (int i in new[] { 14, 27, 37, 38, 39 }) cells[i] = true;
            running = false; play.Content = "Play"; Draw();
        }
        for (int i = 0; i < cells.Length; i++)
        {
            int index = i;
            var button = MakeButton("");
            button.MinHeight = 0; button.Margin = new Thickness(1); button.Padding = new Thickness(0);
            AutomationProperties.SetName(button, $"Life cell {i + 1}");
            button.Click += (_, _) => { cells[index] = !cells[index]; Draw(); };
            board.Children.Add(button);
        }
        void Step() { cells = Life.Step(cells, width); Draw(); }
        play.Click += (_, _) => { running = !running; play.Content = running ? "Pause" : "Play"; };
        step.Click += (_, _) => Step();
        reset.Click += (_, _) => Reset();
        _refresh[key] = () => { if (running) Step(); };
        Reset();
        return panel;
    }
}
