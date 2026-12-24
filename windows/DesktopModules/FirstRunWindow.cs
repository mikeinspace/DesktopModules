using System;
using System.Collections.Generic;
using System.IO;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using DesktopModules.Core;
using Microsoft.Win32;

namespace DesktopModules.Windows;

/// <summary>The setup page a new user sees once, before anything is saved.</summary>
internal sealed class FirstRunWindow : Window
{
    private const double PreviewScale = 0.3;
    private static readonly (string name, bool island, bool cards)[] Desktops =
        [("Files", false, false), ("Files and the Island", true, false), ("Files, Island and cards", true, true)];
    private readonly List<(Border frame, bool island, bool cards)> _previews = [];
    private FirstRunChoice _choice;

    /// <summary>Returns null when the user skips or closes the page.</summary>
    internal static FirstRunChoice? Ask()
    {
        var window = new FirstRunWindow();
        return window.ShowDialog() == true ? window._choice : null;
    }

    internal FirstRunWindow()
    {
        string documents = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
        string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        string downloads = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads");
        _choice = new FirstRunChoice(documents);
        Title = "Desktop Modules";
        SizeToContent = SizeToContent.WidthAndHeight;
        ResizeMode = ResizeMode.NoResize;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        Background = Visuals.Brush("#FAF8F4");
        Foreground = Visuals.Brush("#211C1A");

        var page = new StackPanel { Width = 780, Margin = new Thickness(30, 22, 30, 20) };
        page.Children.Add(new TextBlock { Text = "Set up your desktop", FontSize = 24, FontWeight = FontWeights.Bold,
            Margin = new Thickness(0, 0, 0, 16) });

        var desktops = new UniformGrid { Rows = 1, Margin = new Thickness(-6, 0, -6, 0) };
        foreach (var (name, island, cards) in Desktops)
        {
            var frame = new Border { Width = 236, Height = 180, CornerRadius = new CornerRadius(6) };
            var content = new StackPanel();
            content.Children.Add(frame);
            content.Children.Add(new TextBlock { Text = name, FontWeight = FontWeights.SemiBold, Margin = new Thickness(2, 7, 0, 2) });
            _previews.Add((frame, island, cards));
            desktops.Children.Add(Option("Desktop", name, content, _choice.Island == island && _choice.Cards == cards,
                () => _choice = _choice with { Island = island, Cards = cards }));
        }
        page.Children.Add(desktops);

        page.Children.Add(Heading("Folder to show"));
        var folders = new UniformGrid { Rows = 1, Margin = new Thickness(-6, 0, -6, 0) };
        foreach (var (name, path) in new[] { ("Desktop", desktop), ("Documents", documents), ("Downloads", downloads) })
        {
            var option = Option("Folder", name, FolderLabel(name), path == documents, () => SelectFolder(path));
            option.IsEnabled = Directory.Exists(path);
            folders.Children.Add(option);
        }
        folders.Children.Add(OtherFolder());
        page.Children.Add(folders);
        page.Children.Add(new TextBlock { Text = "Nothing moves now. Files you drop in later will move into this folder.",
            Foreground = Visuals.Brush("#625650"), Margin = new Thickness(0, 6, 0, 0) });

        page.Children.Add(Heading("Theme"));
        var themes = new UniformGrid { Rows = 1, Margin = new Thickness(-6, 0, -6, 0) };
        foreach (ModuleTheme theme in ModuleTheme.All)
        {
            var content = new StackPanel();
            content.Children.Add(new Border { Height = 34, CornerRadius = new CornerRadius(6), Background = Fill(theme) });
            content.Children.Add(new TextBlock { Text = theme.Name, FontSize = 11, FontWeight = FontWeights.SemiBold,
                Margin = new Thickness(0, 5, 0, 0) });
            themes.Children.Add(Option("Theme", theme.Name, content, theme.Name == _choice.Theme, () =>
            {
                _choice = _choice with { Theme = theme.Name };
                DrawPreviews();
            }));
        }
        page.Children.Add(themes);

        var buttons = new DockPanel { Margin = new Thickness(0, 18, 0, 0), LastChildFill = false };
        var skip = new Button { Content = "Skip Setup", Padding = new Thickness(13, 6, 13, 6) };
        skip.Click += (_, _) => Close();
        DockPanel.SetDock(skip, Dock.Left);
        var done = new Button { Content = "Set Up My Desktop", IsDefault = true, Padding = new Thickness(16, 6, 16, 6),
            FontWeight = FontWeights.SemiBold };
        done.Click += (_, _) => DialogResult = true;
        DockPanel.SetDock(done, Dock.Right);
        buttons.Children.Add(skip);
        buttons.Children.Add(done);
        page.Children.Add(buttons);
        Content = page;
        DrawPreviews();
    }

    private void SelectFolder(string path)
    {
        _choice = _choice with { Folder = path };
        DrawPreviews();
    }

    private RadioButton OtherFolder()
    {
        string? chosen = null;
        RadioButton? option = null;
        RadioButton? previous = null;
        option = Option("Folder", "Choose…", FolderLabel("Choose…"), false, () => { });
        // Remember what was selected, so cancelling the picker can put it back.
        option.PreviewMouseLeftButtonDown += (_, _) => previous = Selected();
        option.PreviewKeyDown += (_, _) => previous = Selected();
        option.Click += (_, _) =>
        {
            var picker = new OpenFolderDialog { Title = "Choose a folder to show" };
            if (picker.ShowDialog(this) == true)
            {
                chosen = picker.FolderName;
                option.Content = FolderLabel(FirstRunChoice.NameFor(chosen));
                AutomationProperties.SetName(option, FirstRunChoice.NameFor(chosen));
            }
            if (chosen is not null) SelectFolder(chosen);
            else if (previous is not null) previous.IsChecked = true;
        };
        return option;

        RadioButton? Selected()
        {
            foreach (object child in ((Panel)option!.Parent).Children)
                if (child is RadioButton { IsChecked: true } button) return button;
            return null;
        }
    }

    private static TextBlock Heading(string text) =>
        new() { Text = text, FontWeight = FontWeights.SemiBold, FontSize = 14, Margin = new Thickness(0, 16, 0, 6) };

    private static UIElement FolderLabel(string name)
    {
        var row = new DockPanel { Margin = new Thickness(6, 6, 6, 6) };
        row.Children.Add(new System.Windows.Shapes.Path { Data = Visuals.OutlinedFolder, Stroke = Visuals.Brush("#625650"),
            StrokeThickness = 1.5, Width = 20, Height = 17, VerticalAlignment = VerticalAlignment.Center });
        row.Children.Add(new TextBlock { Text = name, FontWeight = FontWeights.SemiBold, Margin = new Thickness(8, 0, 0, 0),
            TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center });
        return row;
    }

    private static readonly ControlTemplate OptionTemplate = CreateOptionTemplate();

    private static ControlTemplate CreateOptionTemplate()
    {
        var surface = new FrameworkElementFactory(typeof(Border), "Surface");
        surface.SetValue(Border.BackgroundProperty, Brushes.Transparent);
        surface.SetValue(Border.BorderBrushProperty, Visuals.Brush("#C9C1B8"));
        surface.SetValue(Border.BorderThicknessProperty, new Thickness(2));
        surface.SetValue(Border.CornerRadiusProperty, new CornerRadius(9));
        surface.SetValue(Border.PaddingProperty, new Thickness(4));
        surface.AppendChild(new FrameworkElementFactory(typeof(ContentPresenter)));
        var template = new ControlTemplate(typeof(RadioButton)) { VisualTree = surface };
        var hover = new Trigger { Property = IsMouseOverProperty, Value = true };
        hover.Setters.Add(new Setter(Border.BorderBrushProperty, Visuals.Brush("#8F857B"), "Surface"));
        var selected = new Trigger { Property = ToggleButton.IsCheckedProperty, Value = true };
        selected.Setters.Add(new Setter(Border.BorderBrushProperty, Visuals.Brush("#0A63D8"), "Surface"));
        selected.Setters.Add(new Setter(Border.BackgroundProperty, Visuals.Brush("#DCEBFF"), "Surface"));
        var disabled = new Trigger { Property = IsEnabledProperty, Value = false };
        disabled.Setters.Add(new Setter(OpacityProperty, 0.45, "Surface"));
        template.Triggers.Add(hover);
        template.Triggers.Add(selected);
        template.Triggers.Add(disabled);
        template.Seal();
        return template;
    }

    private static RadioButton Option(string group, string name, UIElement content, bool selected, Action choose)
    {
        var option = new RadioButton { GroupName = group, Content = content, IsChecked = selected, Template = OptionTemplate,
            Margin = new Thickness(6, 0, 6, 0) };
        AutomationProperties.SetName(option, name);
        option.Checked += (_, _) => choose();
        return option;
    }

    private static Brush Fill(ModuleTheme theme) =>
        Visuals.ModuleBackground(Visuals.ReadColor(theme.Color), theme.Style, 0, 100, null, theme);

    private void DrawPreviews()
    {
        foreach (var (frame, island, cards) in _previews) frame.Child = Preview(island, cards);
    }

    /// <summary>A small drawing of the finished desktop. File names are examples, so no folder is read yet.</summary>
    private Viewbox Preview(bool island, bool cards)
    {
        ModuleTheme theme = ModuleTheme.Find(_choice.Theme)!;
        Brush ink = Visuals.Palette(Visuals.ReadColor(theme.Color), theme).ink;
        var desktop = new Canvas { Width = 236 / PreviewScale, Height = 180 / PreviewScale, ClipToBounds = true,
            Background = new LinearGradientBrush(Visuals.ReadColor("#A9C4DC"), Visuals.ReadColor("#3F6286"), 90) };

        void Add(FrameworkElement child, double left, double top, double width, double height, double radius)
        {
            var panel = new Border { Width = width, Height = height, CornerRadius = new CornerRadius(radius),
                Background = Fill(theme), Child = child };
            Canvas.SetLeft(panel, left);
            Canvas.SetTop(panel, top);
            desktop.Children.Add(panel);
        }
        TextBlock Label(string text, double size) => new() { Text = text, FontSize = size, Foreground = ink,
            FontWeight = FontWeights.SemiBold, TextTrimming = TextTrimming.CharacterEllipsis };

        var files = new DockPanel { Margin = new Thickness(18) };
        TextBlock title = Label(FirstRunChoice.NameFor(_choice.Folder), 23);
        DockPanel.SetDock(title, Dock.Top);
        files.Children.Add(title);
        var tiles = new UniformGrid { Rows = 1 };
        foreach (var (name, folder) in new[] { ("Letters", true), ("Photos", true), ("Budget", false), ("Notes", false) })
        {
            var tile = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            tile.Children.Add(folder
                ? new System.Windows.Shapes.Path { Data = Visuals.OutlinedFolder, Fill = Visuals.Brush("#F2C55C"),
                    Stretch = Stretch.Uniform, Width = 60, Height = 56 }
                : new Border { Width = 44, Height = 56, Background = Brushes.White, BorderBrush = Visuals.Brush("#A9B2BD"),
                    BorderThickness = new Thickness(1) });
            TextBlock label = Label(name, 17);
            label.HorizontalAlignment = HorizontalAlignment.Center;
            label.Margin = new Thickness(0, 8, 0, 0);
            tile.Children.Add(label);
            tiles.Children.Add(tile);
        }
        files.Children.Add(tiles);
        Add(files, 30, 60, 424, 262, 16);

        if (cards)
        {
            var row = new UniformGrid { Rows = 1, Margin = new Thickness(12, 48, 12, 16) };
            foreach (var (name, fill, text) in new[] { ("World Clock", "#1C213F", "#F4EAD2"), ("Notepad", "#FFE17D", "#3E2A11") })
                row.Children.Add(new Border { Background = Visuals.Brush(fill), CornerRadius = new CornerRadius(12), Margin = new Thickness(6, 0, 6, 0),
                    Child = new TextBlock { Text = name, FontSize = 20, FontWeight = FontWeights.SemiBold,
                        Foreground = Visuals.Brush(text), Margin = new Thickness(14, 10, 0, 0) } });
            Add(row, 30, 346, 480, 226, 16);
        }
        if (island)
        {
            TextBlock time = Label("10:00", 18);
            time.HorizontalAlignment = HorizontalAlignment.Center;
            time.VerticalAlignment = VerticalAlignment.Center;
            Add(time, 500, 10, 184, 42, 16);
        }
        return new Viewbox { Child = desktop, Stretch = Stretch.Uniform };
    }
}
