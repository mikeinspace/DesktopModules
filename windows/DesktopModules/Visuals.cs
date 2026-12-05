using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using DesktopModules.Core;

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
        return IsDark(color) ? (Brush("#FFF7EF"), Brush("#D3C7BC"), Brush("#38FFFFFF"))
            : (Brush("#211C1A"), Brush("#625650"), Brush("#3628211E"));
    }

    private static bool IsDark(Color color) => (color.R * 0.2126 + color.G * 0.7152 + color.B * 0.0722) < 146;

    internal static Brush ModuleBackground(Color color, BackgroundStyle style, int transparency)
    {
        var fill = new SolidColorBrush(color);
        Color shade = IsDark(color) ? Colors.White : Colors.Black;
        Brush result = fill;
        switch (style)
        {
            case BackgroundStyle.VerticalGradient:
            case BackgroundStyle.DiagonalGradient:
                byte Blend(byte component, byte target) => (byte)Math.Round(component * 0.76 + target * 0.24);
                var end = Color.FromRgb(Blend(color.R, shade.R), Blend(color.G, shade.G), Blend(color.B, shade.B));
                bool diagonal = style == BackgroundStyle.DiagonalGradient;
                result = new LinearGradientBrush(color, end,
                    new Point(diagonal ? 0 : 0.5, 0), new Point(diagonal ? 1 : 0.5, 1));
                break;
            case BackgroundStyle.Pinstripes:
            case BackgroundStyle.Dots:
                bool stripes = style == BackgroundStyle.Pinstripes;
                double spacing = stripes ? 9 : 12;
                var tile = new Rect(0, 0, spacing, spacing);
                Geometry mark = stripes
                    ? new RectangleGeometry(new Rect(8, 0, 1, spacing))
                    : new EllipseGeometry(new Point(7.8, 7.8), 0.8, 0.8);
                shade.A = stripes ? (byte)31 : (byte)48;
                var drawing = new DrawingGroup();
                drawing.Children.Add(new GeometryDrawing(fill, null, new RectangleGeometry(tile)));
                drawing.Children.Add(new GeometryDrawing(new SolidColorBrush(shade), null, mark));
                result = new DrawingBrush(drawing)
                {
                    TileMode = TileMode.Tile, ViewportUnits = BrushMappingMode.Absolute,
                    ViewboxUnits = BrushMappingMode.Absolute, Viewport = tile, Viewbox = tile
                };
                break;
        }
        result.Opacity = (100 - Math.Clamp(transparency, 0, 100)) / 100d;
        result.Freeze();
        return result;
    }

    internal static readonly ControlTemplate FileSelection = CreateFileSelection();

    private static ControlTemplate CreateFileSelection()
    {
        var template = new ControlTemplate(typeof(ListBoxItem));
        var surface = new FrameworkElementFactory(typeof(Border)) { Name = "Selection" };
        surface.SetValue(Border.BackgroundProperty, Brushes.Transparent);
        surface.SetValue(Border.BorderBrushProperty, Brushes.Transparent);
        surface.SetValue(Border.BorderThicknessProperty, new Thickness(2));
        surface.SetValue(Border.CornerRadiusProperty, new CornerRadius(7));
        var content = new FrameworkElementFactory(typeof(ContentPresenter));
        content.SetValue(FrameworkElement.MarginProperty, new Thickness(1));
        surface.AppendChild(content);
        template.VisualTree = surface;
        var selected = new Trigger { Property = ListBoxItem.IsSelectedProperty, Value = true };
        selected.Setters.Add(new Setter(Border.BackgroundProperty, Brush("#506497F2"), "Selection"));
        selected.Setters.Add(new Setter(Border.BorderBrushProperty, Brush("#FF4E80DF"), "Selection"));
        template.Triggers.Add(selected);
        return template;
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
