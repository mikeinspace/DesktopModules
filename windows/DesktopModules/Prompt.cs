using System;
using System.IO;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using DesktopModules.Core;
using Forms = System.Windows.Forms;

namespace DesktopModules.Windows;

internal static class Prompt
{
    internal sealed record FileResult(Guid Module, string Name, string Path, string[] Trail);

    internal static FileResult? FindFile(Func<string, CancellationToken, IEnumerable<FileResult>> find)
    {
        var window = Window("Find a File", null);
        var stack = new StackPanel { Margin = new Thickness(16), Width = 455 };
        var search = new TextBox { Padding = new Thickness(5), Margin = new Thickness(0, 0, 0, 8) };
        System.Windows.Automation.AutomationProperties.SetName(search, "File or folder name");
        var files = new ListBox { MinHeight = 120, MaxHeight = 270 };
        stack.Children.Add(new TextBlock { Text = "File or folder name", Margin = new Thickness(0, 0, 0, 4) });
        stack.Children.Add(search);
        stack.Children.Add(files);
        var status = new TextBlock { Margin = new Thickness(1, 4, 0, 0), Foreground = SystemColors.GrayTextBrush };
        stack.Children.Add(status);
        var go = Buttons(stack, window, "Show in Module");
        go.Click += (_, _) => window.DialogResult = true;
        files.MouseDoubleClick += (_, _) => { if (files.SelectedItem is ListBoxItem) window.DialogResult = true; };
        files.SelectionChanged += (_, _) => go.IsEnabled = files.SelectedItem is ListBoxItem;
        CancellationTokenSource? pending = null;
        async Task Filter()
        {
            pending?.Cancel();
            var job = new CancellationTokenSource();
            pending = job;
            files.Items.Clear();
            go.IsEnabled = false;
            status.Text = "Searching…";
            string query = search.Text.Trim();
            try
            {
                if (query.Length > 0) await Task.Delay(140, job.Token);
                var results = await Task.Run(() => find(query, job.Token)
                    .OrderBy(item => Path.GetFileName(item.Path), StringComparer.CurrentCultureIgnoreCase)
                    .ThenBy(item => item.Path, StringComparer.CurrentCultureIgnoreCase).Take(150).ToArray(), job.Token);
                if (pending != job || job.IsCancellationRequested) return;
                foreach (var item in results)
                {
                    var row = new StackPanel { Margin = new Thickness(1, 2, 1, 2) };
                    row.Children.Add(new TextBlock { Text = Path.GetFileName(item.Path), FontWeight = FontWeights.SemiBold });
                    row.Children.Add(new TextBlock { Text = $"{item.Name} · {Path.GetDirectoryName(item.Path)}",
                        Foreground = SystemColors.GrayTextBrush, TextTrimming = TextTrimming.CharacterEllipsis });
                    files.Items.Add(new ListBoxItem { Tag = item, ToolTip = item.Path, Content = row,
                        HorizontalContentAlignment = HorizontalAlignment.Stretch });
                }
                status.Text = files.Items.Count == 0 ? "No matching files" : "";
                if (files.Items.Count > 0) files.SelectedIndex = 0;
            }
            catch (OperationCanceledException) { }
            finally
            {
                if (pending == job) pending = null;
                job.Dispose();
            }
        }
        search.TextChanged += async (_, _) => await Filter();
        window.Closed += (_, _) => pending?.Cancel();
        window.Content = stack;
        window.Loaded += async (_, _) => { search.Focus(); await Filter(); };
        return window.ShowDialog() == true ? (files.SelectedItem as ListBoxItem)?.Tag as FileResult : null;
    }

    internal static string? Text(string title, string label, string initial, Window? owner = null)
    {
        var window = Window(title, owner);
        var stack = new StackPanel { Margin = new Thickness(18) };
        stack.Children.Add(new TextBlock { Text = label, MaxWidth = 380, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 8) });
        var text = new TextBox { Text = initial, Padding = new Thickness(5, 4, 5, 4), MinWidth = 260 };
        stack.Children.Add(text);
        var ok = Buttons(stack, window);
        ok.Click += (_, _) => window.DialogResult = true;
        window.Content = stack;
        window.Loaded += (_, _) => { text.Focus(); text.SelectAll(); };
        return window.ShowDialog() == true ? text.Text : null;
    }

    /// <summary>Returns the layout to use in place of a damaged one, or null to quit.</summary>
    internal static LayoutRecovery? RecoverLayout(IReadOnlyList<LayoutRecovery> backups, List<Module> starter)
    {
        LayoutRecovery? choice = null;
        RecoveryWindow(backups, starter, recovery => choice = recovery).ShowDialog();
        return choice;
    }

    private static Window RecoveryWindow(IReadOnlyList<LayoutRecovery> backups, List<Module> starter, Action<LayoutRecovery> choose)
    {
        var window = Window("Desktop Modules", null);
        window.ShowInTaskbar = true;
        var stack = new StackPanel { Margin = new Thickness(18), Width = 400 };
        stack.Children.Add(new TextBlock { Text = "Your saved layout is damaged", FontSize = 16, FontWeight = FontWeights.SemiBold });
        stack.Children.Add(new TextBlock
        {
            Text = (backups.Count > 0 ? "Choose a daily backup to restore, or start with a new layout."
                : "No daily backup could be read. You can start with a new layout.") +
                " Your files aren’t affected, and a copy of the damaged layout is kept.",
            TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 10)
        });
        var list = new ListBox { MaxHeight = 210 };
        System.Windows.Automation.AutomationProperties.SetName(list, "Daily backups");
        foreach (LayoutRecovery backup in backups)
        {
            string count = backup.Modules.Count == 1 ? "1 module" : $"{backup.Modules.Count} modules";
            list.Items.Add(new ListBoxItem { Content = $"{backup.Saved:f} · {count}", Tag = backup, Padding = new Thickness(6, 5, 6, 5) });
        }
        void Finish(LayoutRecovery recovery)
        {
            choose(recovery);
            window.Close();
        }
        void Restore()
        {
            if (list.SelectedItem is ListBoxItem { Tag: LayoutRecovery backup }) Finish(backup);
        }
        if (backups.Count > 0)
        {
            list.SelectedIndex = 0;
            list.MouseDoubleClick += (_, _) => Restore();
            stack.Children.Add(list);
        }
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 14, 0, 0) };
        Button Add(string text, Action? action)
        {
            var button = new Button { Content = text, IsCancel = action is null, Padding = new Thickness(12, 5, 12, 5),
                Margin = new Thickness(8, 0, 0, 0) };
            if (action is not null) button.Click += (_, _) => action();
            row.Children.Add(button);
            return button;
        }
        Add("Quit", null);
        var fresh = Add("Start New Layout", () => Finish(new(DateTime.Now, starter)));
        (backups.Count > 0 ? Add("Restore Backup", Restore) : fresh).IsDefault = true;
        stack.Children.Add(row);
        window.Content = stack;
        return window;
    }

    internal static void TestRecovery()
    {
        List<Module> starter = [new Module()], saved = [new Module(), new Module()];
        foreach (int count in new[] { 0, 7 })
        {
            LayoutRecovery? chosen = null;
            var backups = Enumerable.Range(0, count).Select(day => new LayoutRecovery(DateTime.Today.AddDays(-day), saved)).ToArray();
            var window = RecoveryWindow(backups, starter, recovery => chosen = recovery);
            var content = (StackPanel)window.Content;
            content.Measure(new Size(436, 600));
            content.Arrange(new Rect(content.DesiredSize));
            var buttons = content.Children.OfType<StackPanel>().Single().Children.OfType<Button>().ToArray();
            if (buttons.Length != (count > 0 ? 3 : 2) || content.Children.OfType<ListBox>().Any() != count > 0)
                throw new InvalidOperationException("Layout recovery window check failed.");
            buttons.Single(button => button.IsDefault).RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent));
            if (chosen?.Modules != (count > 0 ? saved : starter)) throw new InvalidOperationException("Layout recovery choice check failed.");
        }
    }

    internal static void Appearance(Module module, Window owner, Action change)
    {
        var window = Window($"{module.Name} Appearance", owner);
        var stack = new StackPanel { Margin = new Thickness(18), MinWidth = 270 };
        var theme = new ComboBox { Margin = new Thickness(0, 0, 0, 9) };
        System.Windows.Automation.AutomationProperties.SetName(theme, "Theme");
        theme.Items.Add(new ComboBoxItem { Content = "Custom" });
        theme.SelectedIndex = 0;
        foreach (ModuleTheme preset in ModuleTheme.All)
        {
            var option = new StackPanel { Orientation = Orientation.Horizontal };
            option.Children.Add(new Border
            {
                Width = 24, Height = 15, CornerRadius = new CornerRadius(3), Margin = new Thickness(0, 0, 8, 0),
                Background = Visuals.ModuleBackground(Visuals.ReadColor(preset.Color), preset.Style, 0, 100, null, preset)
            });
            option.Children.Add(new TextBlock { Text = preset.Name, VerticalAlignment = VerticalAlignment.Center });
            var item = new ComboBoxItem { Content = option, Tag = preset };
            System.Windows.Automation.AutomationProperties.SetName(item, preset.Name);
            theme.Items.Add(item);
            if (preset.Name == module.Theme) theme.SelectedItem = item;
        }
        stack.Children.Add(new Label { Content = "Theme", Target = theme, Padding = new Thickness(0, 0, 0, 4) });
        stack.Children.Add(theme);

        var color = new Button { Content = "Background color", Padding = new Thickness(9, 5, 9, 5),
            HorizontalContentAlignment = HorizontalAlignment.Left, BorderThickness = new Thickness(1),
            BorderBrush = SystemColors.ControlDarkDarkBrush, Background = Visuals.Brush(module.Color) };
        void SyncColor()
        {
            color.Background = Visuals.Brush(module.Color);
            color.Foreground = Visuals.Palette(Visuals.ReadColor(module.Color)).ink;
        }
        void MarkCustom()
        {
            module.Theme = null;
            theme.SelectedIndex = 0;
        }
        SyncColor();
        color.Click += (_, _) =>
        {
            if (PickColor(Visuals.ReadColor(module.Color)) is not string selected) return;
            if (string.Equals(module.Color, selected, StringComparison.OrdinalIgnoreCase)) return;
            module.Color = selected;
            MarkCustom();
            SyncColor();
            change();
        };
        stack.Children.Add(color);
        var style = new ComboBox { Margin = new Thickness(0, 0, 0, 1) };
        System.Windows.Automation.AutomationProperties.SetName(style, "Background style");
        foreach (var option in Enum.GetValues<BackgroundStyle>())
        {
            string title = option switch
            {
                BackgroundStyle.VerticalGradient => "Vertical Gradient",
                BackgroundStyle.DiagonalGradient => "Diagonal Gradient",
                _ => option.ToString()
            };
            style.Items.Add(new ComboBoxItem { Content = title, Tag = option });
        }
        style.SelectedIndex = Enum.IsDefined(module.BackgroundStyle) ? (int)module.BackgroundStyle : 0;
        var imageRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
        var chooseImage = new Button { Content = "Choose Image…", Padding = new Thickness(8, 4, 8, 4) };
        var removeImage = new Button { Content = "Remove Image", Padding = new Thickness(8, 4, 8, 4),
            Margin = new Thickness(6, 0, 0, 0), IsEnabled = module.BackgroundImage is not null };
        imageRow.Children.Add(chooseImage);
        imageRow.Children.Add(removeImage);
        bool ChooseImage()
        {
            var picker = new Microsoft.Win32.OpenFileDialog
            {
                Title = "Choose background image",
                Filter = "Image files|*.png;*.jpg;*.jpeg;*.bmp;*.gif;*.tif;*.tiff|All files|*.*"
            };
            if (picker.ShowDialog(window) != true) return false;
            bool loaded = false;
            App.TryAction(() =>
            {
                using var input = File.OpenRead(picker.FileName);
                using var output = new MemoryStream();
                try
                {
                    var encoder = new JpegBitmapEncoder { QualityLevel = 82 };
                    encoder.Frames.Add(BitmapFrame.Create(Visuals.ReadBackgroundImage(input)));
                    encoder.Save(output);
                }
                catch (Exception error) when (error is NotSupportedException or FormatException)
                {
                    throw new IOException("Choose an image that Windows can open.", error);
                }
                module.BackgroundImage = output.ToArray();
                loaded = true;
            }, "Couldn’t use this background image", window);
            if (!loaded) return false;
            removeImage.IsEnabled = true;
            if (module.BackgroundStyle == BackgroundStyle.Image) change();
            else style.SelectedIndex = (int)BackgroundStyle.Image;
            return true;
        }
        chooseImage.Click += (_, _) => ChooseImage();
        removeImage.Click += (_, _) =>
        {
            module.BackgroundImage = null;
            removeImage.IsEnabled = false;
            if (module.BackgroundStyle == BackgroundStyle.Image) style.SelectedIndex = (int)BackgroundStyle.Solid;
            else change();
        };
        stack.Children.Add(new Label { Content = "Background style", Target = style, Padding = new Thickness(0, 12, 0, 4) });
        stack.Children.Add(style);
        bool IsGradient() => module.BackgroundStyle is BackgroundStyle.VerticalGradient or BackgroundStyle.DiagonalGradient;
        var strength = AddSlider(stack, "Gradient strength", 0, 100, module.GradientStrength,
            value =>
            {
                if (module.GradientStrength == value) return;
                module.GradientStrength = value;
                change();
            });
        strength.IsEnabled = IsGradient();
        style.SelectionChanged += (_, _) =>
        {
            if (style.SelectedItem is not ComboBoxItem { Tag: BackgroundStyle selected } || selected == module.BackgroundStyle) return;
            if (selected == BackgroundStyle.Image && module.BackgroundImage is null && !ChooseImage())
            {
                style.SelectedIndex = (int)module.BackgroundStyle;
                return;
            }
            module.BackgroundStyle = selected;
            MarkCustom();
            strength.IsEnabled = IsGradient();
            change();
        };
        theme.SelectionChanged += (_, _) =>
        {
            var preset = (theme.SelectedItem as ComboBoxItem)?.Tag as ModuleTheme;
            if (preset?.Name == module.Theme) return;
            if (preset is null) module.Theme = null;
            else preset.ApplyTo(module);
            SyncColor();
            style.SelectedIndex = (int)module.BackgroundStyle;
            strength.Value = module.GradientStrength;
            strength.IsEnabled = IsGradient();
            change();
        };
        stack.Children.Add(imageRow);
        AddSlider(stack, "Transparency", 0, 100, module.Transparency, value => { module.Transparency = value; change(); });
        AddSlider(stack, "Icon size", 60, 160, module.IconSize, value => { module.IconSize = value; change(); });
        Buttons(stack, window, "Done", false).Click += (_, _) => window.Close();
        window.Content = stack;
        window.ShowDialog();
    }

    internal static string? PickColor(Color selected)
    {
        using var picker = new Forms.ColorDialog
        {
            Color = System.Drawing.Color.FromArgb(selected.R, selected.G, selected.B), FullOpen = true
        };
        return picker.ShowDialog() == Forms.DialogResult.OK ? $"#{picker.Color.R:X2}{picker.Color.G:X2}{picker.Color.B:X2}" : null;
    }

    private static Slider AddSlider(Panel stack, string title, int min, int max, int initial, Action<int> change)
    {
        var label = new TextBlock { Text = $"{title}   {initial}%", Margin = new Thickness(0, 12, 0, 4) };
        var slider = new Slider { Minimum = min, Maximum = max, Value = initial, SmallChange = 1 };
        System.Windows.Automation.AutomationProperties.SetName(slider, title);
        slider.ValueChanged += (_, _) =>
        {
            int value = (int)Math.Round(slider.Value);
            label.Text = $"{title}   {value}%";
            change(value);
        };
        stack.Children.Add(label);
        stack.Children.Add(slider);
        return slider;
    }

    private static Button Buttons(Panel parent, Window owner, string text = "OK", bool cancel = true)
    {
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right,
            Margin = new Thickness(0, 14, 0, 0) };
        if (cancel) row.Children.Add(new Button { Content = "Cancel", IsCancel = true,
            Margin = new Thickness(0, 0, 8, 0), Padding = new Thickness(12, 5, 12, 5) });
        var button = new Button { Content = text, IsDefault = true, Padding = new Thickness(13, 5, 13, 5) };
        row.Children.Add(button);
        parent.Children.Add(row);
        return button;
    }

    private static Window Window(string title, Window? owner)
    {
        var dialog = new Window { Title = title, SizeToContent = SizeToContent.WidthAndHeight, ShowInTaskbar = false,
            ResizeMode = ResizeMode.NoResize, Background = Visuals.Brush("#FAF8F4"), WindowStartupLocation =
                owner is null ? WindowStartupLocation.CenterScreen : WindowStartupLocation.CenterOwner };
        if (owner is not null && owner.IsLoaded) dialog.Owner = owner;
        return dialog;
    }
}
