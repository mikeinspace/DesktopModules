using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Data;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;
using DesktopModules.Core;

namespace DesktopModules.Windows;

internal sealed class Scratchpad : Border
{
    private static readonly (string Name, string Hex)[] StickyColors =
    [
        ("Butter Yellow", "#FFF0A8"), ("Baby Blue", "#CBE7FF"), ("Mint", "#D3F4E4"),
        ("Pistachio", "#E2EDC1"), ("Lavender", "#E7DDFA"), ("Ballet Pink", "#F9D7E9"),
        ("Peach", "#FFDDC9"), ("Sea Glass", "#D1F2F1"), ("Periwinkle", "#DEE3FF"), ("Cream", "#F6EDD8")
    ];
    private static readonly FontFamily CheckboxFont = new("Segoe UI Symbol");
    private readonly Module _module;
    private readonly Action _save;
    private readonly TextBlock _status = new() { Foreground = Visuals.Brush("#6E561E"), FontSize = 11,
        VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 7, 0) };
    private readonly RichTextBox _editor = new() { BorderThickness = new Thickness(0), Background = Brushes.Transparent,
        Foreground = Visuals.Brush("#30240E"), FontSize = 14, Padding = new Thickness(9, 8, 9, 6),
        VerticalScrollBarVisibility = ScrollBarVisibility.Auto, IsUndoEnabled = true, AcceptsReturn = true, IsDocumentEnabled = true };
    private bool _loaded;
    private readonly Border _band = new() { CornerRadius = new CornerRadius(11, 11, 0, 0),
        BorderThickness = new Thickness(0, 0, 0, 1), Height = 34, Padding = new Thickness(9, 0, 6, 0) };
    private readonly TextBlock _title = new() { Text = "Scratchpad", FontWeight = FontWeights.Bold,
        FontFamily = new FontFamily("Segoe Print"), FontSize = 16,
        TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center };
    private readonly Button _checklist = Visuals.IconButton("\uE9D5", "Add or toggle checklist item");
    private (string? Theme, string? NoteColor)? _lastAppearance;

    internal Scratchpad(Module module, Action save)
    {
        _module = module;
        _save = save;
        CornerRadius = new CornerRadius(12);
        var body = new DockPanel();
        Child = body;
        var header = new DockPanel();
        _band.Child = header;
        _checklist.Click += (_, _) => Toggle(_editor.CaretPosition.Paragraph, true);
        DockPanel.SetDock(_checklist, Dock.Right);
        DockPanel.SetDock(_status, Dock.Right);
        var color = Visuals.IconButton("", "Scratchpad colors");
        color.Content = new Image { Width = 18, Height = 18, Source = Visuals.ColorWheel };
        color.FontFamily = new FontFamily("Segoe UI");
        color.Width = 25;
        AttachColorPopup(color);
        DockPanel.SetDock(color, Dock.Right);
        header.Children.Add(_checklist);
        header.Children.Add(color);
        header.Children.Add(_status);
        header.Children.Add(_title);
        DockPanel.SetDock(_band, Dock.Top);
        body.Children.Add(_band);
        body.Children.Add(_editor);

        var document = new FlowDocument { PagePadding = new Thickness(0) };
        document.SetBinding(TextElement.ForegroundProperty, new Binding(nameof(RichTextBox.Foreground)) { Source = _editor });
        document.SetBinding(TextElement.FontFamilyProperty, new Binding(nameof(RichTextBox.FontFamily)) { Source = _editor });
        document.Resources.Add(typeof(Paragraph), new Style(typeof(Paragraph))
        {
            Setters = { new Setter(Block.MarginProperty, new Thickness(0)) }
        });
        foreach (NoteLine line in module.Notes)
        {
            var paragraph = new Paragraph();
            foreach (NoteRun run in line.Runs)
                paragraph.Inlines.Add(run.Path is null ? new Run(run.Text) : FileLink(run.Text, run.Path));
            StyleMarker(paragraph);
            document.Blocks.Add(paragraph);
        }
        if (document.Blocks.Count == 0) document.Blocks.Add(new Paragraph());
        _editor.Document = document;
        ApplyAppearance();
        _status.Text = module.Notes.Any(line => line.Runs.Count > 0) ? "Saved" : "";

        DataObject.AddPastingHandler(_editor, (_, e) =>
        {
            if (e.SourceDataObject.GetDataPresent(DataFormats.UnicodeText)) e.FormatToApply = DataFormats.UnicodeText;
            else e.CancelCommand();
        });
        _editor.TextChanged += (_, _) => Save();
        bool hoveringCheckbox = false;
        _editor.PreviewMouseMove += (_, e) =>
        {
            bool overCheckbox = HitCheckbox(e.GetPosition(_editor)) is not null;
            if (overCheckbox == hoveringCheckbox) return;
            hoveringCheckbox = overCheckbox;
            Mouse.UpdateCursor();
        };
        _editor.MouseLeave += (_, _) => { hoveringCheckbox = false; Mouse.UpdateCursor(); };
        AddHandler(Mouse.QueryCursorEvent, new QueryCursorEventHandler((_, e) =>
        {
            if (!_editor.IsMouseOver || HitCheckbox(e.GetPosition(_editor)) is null) return;
            e.Cursor = Cursors.Arrow;
            e.Handled = true;
        }), handledEventsToo: true);
        _editor.PreviewMouseLeftButtonDown += (_, e) =>
        {
            if (HitCheckbox(e.GetPosition(_editor)) is not Paragraph line) return;
            Toggle(line, false);
            e.Handled = true;
        };
        _editor.PreviewKeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter || Keyboard.Modifiers != ModifierKeys.None || !_editor.Selection.IsEmpty) return;
            Paragraph? line = _editor.CaretPosition.Paragraph;
            if (line is null || Marker(line) is null) return;
            string remaining = new TextRange(_editor.CaretPosition, line.ContentEnd).Text;
            if (remaining.Length != 0) return;
            _editor.BeginChange();
            try
            {
                TextPointer next = _editor.CaretPosition.InsertParagraphBreak();
                next.InsertTextInRun("☐ ");
                StyleMarker(next.Paragraph!);
                _editor.CaretPosition = next.Paragraph!.ContentEnd.GetInsertionPosition(LogicalDirection.Backward);
            }
            finally { _editor.EndChange(); }
            e.Handled = true;
        };

        AllowDrop = true;
        PreviewDragOver += (_, e) =>
        {
            if (!e.Data.GetDataPresent(DataFormats.FileDrop)) return;
            e.Effects = e.AllowedEffects.HasFlag(DragDropEffects.Link) ? DragDropEffects.Link
                : e.AllowedEffects.HasFlag(DragDropEffects.Copy) ? DragDropEffects.Copy : DragDropEffects.None;
            BorderBrush = Visuals.Brush("#775614");
            BorderThickness = new Thickness(e.Effects == DragDropEffects.None ? 0 : 2);
            _status.Text = e.Effects == DragDropEffects.None ? "" : "Link files";
            e.Handled = true;
        };
        PreviewDragLeave += (_, _) => ResetDrop();
        PreviewDrop += (_, e) =>
        {
            if (e.Data.GetData(DataFormats.FileDrop) is not string[] paths) return;
            e.Effects = e.AllowedEffects.HasFlag(DragDropEffects.Link) ? DragDropEffects.Link
                : e.AllowedEffects.HasFlag(DragDropEffects.Copy) ? DragDropEffects.Copy : DragDropEffects.None;
            e.Handled = true;
            ResetDrop();
            if (e.Effects == DragDropEffects.None) return;
            TextPointer? point = _editor.GetPositionFromPoint(e.GetPosition(_editor), true);
            _editor.BeginChange();
            try
            {
                TextPointer position = point?.Paragraph is not null ? point : _editor.Document.ContentEnd
                    .GetInsertionPosition(LogicalDirection.Backward);
                foreach (string path in paths.Where(Path.Exists))
                {
                    position.InsertTextInRun(" ");
                    position = position.GetInsertionPosition(LogicalDirection.Forward);
                    var link = new Hyperlink(new Run(Path.GetFileName(path)), position);
                    ConfigureLink(link, path);
                    position = link.ElementEnd;
                }
                _editor.CaretPosition = position.GetInsertionPosition(LogicalDirection.Backward);
            }
            finally { _editor.EndChange(); }
            _editor.Focus();
            e.Handled = true;
        };
        _loaded = true;
    }

    internal void ApplyAppearance()
    {
        var appearance = (_module.Theme, _module.NoteColor);
        if (_lastAppearance == appearance) return;
        _lastAppearance = appearance;
        ModuleTheme? theme = ModuleTheme.Find(_module.Theme);
        string? custom = _module.NoteColor;
        Color paper = Visuals.ReadColor(custom ?? theme?.Scratchpad.Paper ?? "#FFF0B0");
        bool dark = Visuals.IsDark(paper);
        Brush ink = custom is null && theme is not null ? Visuals.Brush(theme.Scratchpad.Text)
            : dark ? Brushes.White : Brushes.Black;
        Background = new SolidColorBrush(paper);
        _title.Foreground = _status.Foreground = _editor.Foreground = _checklist.Foreground = ink;
        _editor.CaretBrush = ink;
        Color customBand = Visuals.Blend(paper, Colors.Black, 0.14);
        if (!dark && Visuals.IsDark(customBand)) customBand = paper;
        _band.Background = custom is null ? Visuals.Brush(theme?.Scratchpad.Header ?? "#FFE382") : new SolidColorBrush(customBand);
        _band.BorderBrush = new SolidColorBrush(dark ? Color.FromArgb(56, 255, 255, 255) : Color.FromArgb(56, 0, 0, 0));
    }

    private void AttachColorPopup(Button colorButton)
    {
        var popup = new Popup { PlacementTarget = colorButton, Placement = PlacementMode.Bottom,
            StaysOpen = false, AllowsTransparency = true };
        var contents = new StackPanel { Margin = new Thickness(22, 11, 22, 12) };
        var chrome = new Border { Background = SystemColors.WindowBrush, BorderBrush = SystemColors.ActiveBorderBrush,
            BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(9), Child = contents };
        TextElement.SetFontFamily(chrome, new FontFamily("Segoe UI"));
        TextElement.SetFontSize(chrome, 12);
        popup.Child = chrome;
        contents.Children.Add(new TextBlock { Text = "Background colour", FontWeight = FontWeights.SemiBold,
            Foreground = SystemColors.WindowTextBrush, Margin = new Thickness(0, 0, 0, 7) });
        var chips = new UniformGrid { Columns = 5 };
        contents.Children.Add(chips);
        void Select(string? picked)
        {
            popup.IsOpen = false;
            if (_module.NoteColor != picked)
            {
                _module.NoteColor = picked;
                ApplyAppearance();
                _save();
            }
            _editor.Focus();
        }
        var labels = new List<(string Hex, Button Button, System.Windows.Shapes.Path Check)>();
        foreach (var (name, hex) in StickyColors)
        {
            var mark = new System.Windows.Shapes.Path { Data = Geometry.Parse("M 1,6 L 5,10 L 13,1"),
                Stroke = Brushes.Black, StrokeThickness = 2, StrokeLineJoin = PenLineJoin.Round,
                HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
            var chip = new Button { ToolTip = name, Margin = new Thickness(2), Padding = new Thickness(1),
                Content = new Border { Width = 32, Height = 28, CornerRadius = new CornerRadius(5),
                    Background = Visuals.Brush(hex), Child = mark } };
            System.Windows.Automation.AutomationProperties.SetName(chip, name);
            chip.Click += (_, _) => Select(hex);
            chips.Children.Add(chip);
            labels.Add((hex, chip, mark));
        }
        var follow = new CheckBox { Content = "Match theme", Margin = new Thickness(0, 8, 0, 0),
            Foreground = SystemColors.WindowTextBrush };
        follow.Click += (_, _) => Select(null);
        contents.Children.Add(follow);
        colorButton.Click += (_, _) =>
        {
            if (popup.IsOpen) { popup.IsOpen = false; return; }
            Button? selected = null;
            foreach (var (hex, chip, mark) in labels)
            {
                bool active = string.Equals(_module.NoteColor, hex, StringComparison.OrdinalIgnoreCase);
                mark.Visibility = active ? Visibility.Visible : Visibility.Hidden;
                if (active) selected = chip;
            }
            follow.IsChecked = _module.NoteColor is null;
            popup.IsOpen = true;
            (selected ?? labels[0].Button).Focus();
        };
        chrome.PreviewKeyDown += (_, e) =>
        {
            if (e.Key != Key.Escape) return;
            popup.IsOpen = false;
            colorButton.Focus();
            e.Handled = true;
        };
        IsVisibleChanged += (_, _) => { if (!IsVisible) popup.IsOpen = false; };
    }

    internal void FocusEditor() => _editor.Focus();

    private void ResetDrop()
    {
        BorderThickness = new Thickness(0);
        _status.Text = _module.Notes.Any(line => line.Runs.Count > 0) ? "Saved" : "";
    }

    private Paragraph? HitCheckbox(Point point)
    {
        var position = _editor.GetPositionFromPoint(point, true);
        Paragraph? line = position?.Paragraph;
        TextRange? marker = line is null ? null : Marker(line);
        if (marker is null) return null;
        Rect left = marker.Start.GetCharacterRect(LogicalDirection.Forward);
        Rect right = marker.End.GetCharacterRect(LogicalDirection.Backward);
        if (left.IsEmpty || right.IsEmpty) return null;
        left.Union(right);
        left.Inflate(1, 0);
        return left.Contains(point) ? line : null;
    }

    private static TextRange? Marker(Paragraph line)
    {
        TextPointer start = line.ContentStart.GetInsertionPosition(LogicalDirection.Forward);
        TextPointer? end = start.GetPositionAtOffset(1, LogicalDirection.Forward);
        if (end is null || end.CompareTo(line.ContentEnd) > 0) return null;
        var range = new TextRange(start, end);
        return range.Text is "☐" or "☑" ? range : null;
    }

    private static void StyleMarker(Paragraph line)
    {
        if (Marker(line) is not TextRange marker) return;
        marker.ApplyPropertyValue(TextElement.FontFamilyProperty, CheckboxFont);
        marker.ApplyPropertyValue(TextElement.FontSizeProperty, 22d);
    }

    private void Toggle(Paragraph? line, bool insert)
    {
        if (line is null) return;
        _editor.BeginChange();
        try
        {
            if (Marker(line) is TextRange mark) mark.Text = mark.Text == "☐" ? "☑" : "☐";
            else if (insert) line.ContentStart.InsertTextInRun("☐ ");
            StyleMarker(line);
        }
        finally { _editor.EndChange(); }
        _editor.Focus();
    }

    private Hyperlink FileLink(string label, string path)
    {
        var link = new Hyperlink(new Run(label));
        ConfigureLink(link, path);
        return link;
    }

    private void ConfigureLink(Hyperlink link, string path)
    {
        link.SetBinding(TextElement.ForegroundProperty, new Binding(nameof(RichTextBox.Foreground)) { Source = _editor });
        link.Tag = path;
        link.NavigateUri = new Uri(path, UriKind.Absolute);
        link.RequestNavigate += (_, e) =>
        {
            App.TryAction(() => WindowsShell.Open(path), "Couldn’t open the linked item", Window.GetWindow(this));
            e.Handled = true;
        };
    }

    private void Save()
    {
        if (!_loaded) return;
        var notes = new List<NoteLine>();
        foreach (Paragraph paragraph in _editor.Document.Blocks.OfType<Paragraph>())
        {
            var runs = new List<NoteRun>();
            Collect(paragraph.Inlines, runs);
            notes.Add(new NoteLine(runs));
        }
        _module.Notes = notes;
        _status.Text = notes.Any(line => line.Runs.Count > 0) ? "Saved" : "";
        _save();
    }

    private static void Collect(InlineCollection collection, List<NoteRun> runs, string? path = null)
    {
        foreach (Inline inline in collection)
        {
            switch (inline)
            {
                case Run { Text.Length: > 0 } text: runs.Add(new NoteRun(text.Text, path)); break;
                case LineBreak: runs.Add(new NoteRun("\n")); break;
                case Hyperlink link: Collect(link.Inlines, runs, link.Tag as string); break;
                case Span span: Collect(span.Inlines, runs, path); break;
            }
        }
    }
}
