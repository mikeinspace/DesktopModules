using System;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace DesktopModules.Windows;

internal static class Visuals
{
    internal static Color ReadColor(string value)
    {
        try
        {
            if (ColorConverter.ConvertFromString(value) is Color color) return color;
        }
        catch (FormatException) { }
        return Color.FromRgb(245, 243, 238);
    }

    internal static SolidColorBrush Brush(string value) => new(ReadColor(value));

    internal static (Brush ink, Brush quiet, Brush line) Palette(Color color)
    {
        bool dark = (color.R * 0.2126 + color.G * 0.7152 + color.B * 0.0722) < 146;
        return dark ? (Brush("#FFF7EF"), Brush("#D3C7BC"), Brush("#38FFFFFF"))
            : (Brush("#211C1A"), Brush("#625650"), Brush("#3628211E"));
    }

    internal static Button IconButton(string glyph, string tooltip)
    {
        var button = new Button { Content = glyph, FontFamily = new FontFamily("Segoe Fluent Icons"), FontSize = 14,
            Background = Brushes.Transparent, BorderThickness = new Thickness(0), Padding = new Thickness(0),
            Width = 29, Height = 29, ToolTip = tooltip };
        System.Windows.Automation.AutomationProperties.SetName(button, tooltip);
        return button;
    }
}
