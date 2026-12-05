using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;
using DesktopModules.Core;

namespace DesktopModules.Windows;

internal sealed class Scratchpad : Border
{
    private readonly Module _module;
    private readonly Action _save;
    private readonly TextBlock _status = new() { Foreground = Visuals.Brush("#6E561E"), FontSize = 11,
        VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 7, 0) };
    private readonly RichTextBox _editor = new() { BorderThickness = new Thickness(0), Background = Brushes.Transparent,
        Foreground = Visuals.Brush("#30240E"), FontSize = 14, Padding = new Thickness(9, 8, 9, 6),
        VerticalScrollBarVisibility = ScrollBarVisibility.Auto, IsUndoEnabled = true, AcceptsReturn = true, IsDocumentEnabled = true };
    private bool _loaded;

    internal Scratchpad(Module module, Action save)
    {
        _module = module;
        _save = save;
        CornerRadius = new CornerRadius(12);
        Background = Visuals.Brush("#FFF0B0");
        var body = new DockPanel();
        Child = body;
        var band = new Border { Background = Visuals.Brush("#FFE382"), CornerRadius = new CornerRadius(11, 11, 0, 0),
            BorderBrush = Visuals.Brush("#E6C55F"), BorderThickness = new Thickness(0, 0, 0, 1),
            Height = 34, Padding = new Thickness(9, 0, 6, 0) };
        var header = new DockPanel();
        band.Child = header;
        var checklist = Visuals.IconButton("\uE9D5", "Add or toggle checklist item");
        checklist.Foreground = Visuals.Brush("#59431B");
        checklist.Click += (_, _) => Toggle(_editor.CaretPosition.Paragraph, true);
        DockPanel.SetDock(checklist, Dock.Right);
        DockPanel.SetDock(_status, Dock.Right);
        var swatch = new Border { Width = 13, Height = 13, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(5) };
        var color = Visuals.IconButton("", "Scratchpad color");
        color.Content = swatch;
        color.Width = 25;
        var reset = new MenuItem { Header = "Reset Scratchpad Color" };
        color.ContextMenu = new ContextMenu();
        color.ContextMenu.Items.Add(reset);
        DockPanel.SetDock(color, Dock.Right);
        header.Children.Add(checklist);
        header.Children.Add(color);
        header.Children.Add(_status);
        var title = new TextBlock { Text = "Scratchpad", FontFamily = new FontFamily("Segoe Print"),
            FontWeight = FontWeights.Bold, FontSize = 16, Foreground = Visuals.Brush("#30240E"),
            TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center };
        header.Children.Add(title);
        Color Paper() => Visuals.ReadColor(module.NoteColor ?? "#FFF0B0");
        void ApplyColor()
        {
            Color paper = Paper();
            bool dark = Visuals.IsDark(paper);
            var ink = dark ? Brushes.White : Brushes.Black;
            Background = swatch.Background = new SolidColorBrush(paper);
            swatch.BorderBrush = ink;
            title.Foreground = _status.Foreground = _editor.Foreground = checklist.Foreground = ink;
            _editor.CaretBrush = ink;
            band.Background = module.NoteColor is null ? Visuals.Brush("#FFE382")
                : new SolidColorBrush(Visuals.Blend(paper, dark ? Colors.Black : Colors.White, 0.12));
            band.BorderBrush = new SolidColorBrush(dark ? Color.FromArgb(56, 255, 255, 255) : Color.FromArgb(56, 0, 0, 0));
        }
        ApplyColor();
        color.Click += (_, _) =>
        {
            if (Prompt.PickColor(Paper()) is not string picked) return;
            module.NoteColor = picked;
            ApplyColor();
            _save();
        };
        reset.Click += (_, _) => { module.NoteColor = null; ApplyColor(); _save(); };
        DockPanel.SetDock(band, Dock.Top);
        body.Children.Add(band);
        body.Children.Add(_editor);

        var document = new FlowDocument { PagePadding = new Thickness(0) };
        document.SetBinding(TextElement.ForegroundProperty, new Binding(nameof(RichTextBox.Foreground)) { Source = _editor });
        document.Resources.Add(typeof(Paragraph), new Style(typeof(Paragraph))
        {
            Setters = { new Setter(Block.MarginProperty, new Thickness(0)) }
        });
        foreach (NoteLine line in module.Notes)
        {
            var paragraph = new Paragraph();
            foreach (NoteRun run in line.Runs)
                paragraph.Inlines.Add(run.Path is null ? new Run(run.Text) : FileLink(run.Text, run.Path));
            document.Blocks.Add(paragraph);
        }
        if (document.Blocks.Count == 0) document.Blocks.Add(new Paragraph());
        _editor.Document = document;
        _status.Text = module.Notes.Any(line => line.Runs.Count > 0) ? "Saved" : "";

        DataObject.AddPastingHandler(_editor, (_, e) =>
        {
            if (e.SourceDataObject.GetDataPresent(DataFormats.UnicodeText)) e.FormatToApply = DataFormats.UnicodeText;
            else e.CancelCommand();
        });
        _editor.TextChanged += (_, _) => Save();
        _editor.PreviewMouseMove += (_, e) =>
            _editor.Cursor = HitCheckbox(e.GetPosition(_editor)) is null ? Cursors.IBeam : Cursors.Arrow;
        _editor.MouseLeave += (_, _) => _editor.ClearValue(CursorProperty);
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

    internal void FocusEditor() => _editor.Focus();

    private void ResetDrop()
    {
        BorderThickness = new Thickness(0);
        _status.Text = _module.Notes.Any(line => line.Runs.Count > 0) ? "Saved" : "";
    }

    private Paragraph? HitCheckbox(Point point)
    {
        var position = _editor.GetPositionFromPoint(point, false);
        Paragraph? line = position?.Paragraph;
        TextRange? marker = line is null ? null : Marker(line);
        if (marker is null) return null;
        Rect left = marker.Start.GetCharacterRect(LogicalDirection.Forward);
        Rect right = marker.End.GetCharacterRect(LogicalDirection.Backward);
        if (left.IsEmpty || right.IsEmpty) return null;
        left.Union(right);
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

    private void Toggle(Paragraph? line, bool insert)
    {
        if (line is null) return;
        _editor.BeginChange();
        try
        {
            if (Marker(line) is TextRange mark) mark.Text = mark.Text == "☐" ? "☑" : "☐";
            else if (insert) line.ContentStart.InsertTextInRun("☐ ");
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
