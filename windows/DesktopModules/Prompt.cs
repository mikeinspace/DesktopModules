using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using DesktopModules.Core;
using Forms = System.Windows.Forms;

namespace DesktopModules.Windows;

internal static class Prompt
{
    internal static string? Text(string title, string label, string initial, Window? owner = null)
    {
        var window = Window(title, owner);
        var stack = new StackPanel { Margin = new Thickness(18) };
        stack.Children.Add(new TextBlock { Text = label, Margin = new Thickness(0, 0, 0, 8) });
        var text = new TextBox { Text = initial, Padding = new Thickness(5, 4, 5, 4), MinWidth = 260 };
        stack.Children.Add(text);
        var ok = Buttons(stack, window);
        ok.Click += (_, _) => window.DialogResult = true;
        window.Content = stack;
        window.Loaded += (_, _) => { text.Focus(); text.SelectAll(); };
        return window.ShowDialog() == true ? text.Text : null;
    }

    internal static void Appearance(Module module, Window owner, Action change)
    {
        var window = Window($"{module.Name} Appearance", owner);
        var stack = new StackPanel { Margin = new Thickness(18), MinWidth = 270 };
        var color = new Button { Content = "Background color", Padding = new Thickness(9, 5, 9, 5),
            HorizontalContentAlignment = HorizontalAlignment.Left, Background = Visuals.Brush(module.Color) };
        color.Foreground = Visuals.Palette(Visuals.ReadColor(module.Color)).ink;
        color.Click += (_, _) =>
        {
            Color selected = Visuals.ReadColor(module.Color);
            using var picker = new Forms.ColorDialog { Color = System.Drawing.Color.FromArgb(selected.R, selected.G, selected.B),
                FullOpen = true };
            if (picker.ShowDialog() != Forms.DialogResult.OK) return;
            module.Color = $"#{picker.Color.R:X2}{picker.Color.G:X2}{picker.Color.B:X2}";
            color.Background = Visuals.Brush(module.Color);
            color.Foreground = Visuals.Palette(Visuals.ReadColor(module.Color)).ink;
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
        style.SelectionChanged += (_, _) =>
        {
            if (style.SelectedItem is not ComboBoxItem { Tag: BackgroundStyle selected }) return;
            module.BackgroundStyle = selected;
            change();
        };
        stack.Children.Add(new Label { Content = "Background style", Target = style, Padding = new Thickness(0, 12, 0, 4) });
        stack.Children.Add(style);
        AddSlider(stack, "Transparency", 0, 100, module.Transparency, value => { module.Transparency = value; change(); });
        AddSlider(stack, "Icon size", 60, 160, module.IconSize, value => { module.IconSize = value; change(); });
        Buttons(stack, window, "Done", false).Click += (_, _) => window.Close();
        window.Content = stack;
        window.ShowDialog();
    }

    private static void AddSlider(Panel stack, string title, int min, int max, int initial, Action<int> change)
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
