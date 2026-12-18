using System;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Media;
using System.Windows.Media.Imaging;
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

    internal static (Brush ink, Brush quiet, Brush line) Palette(Color color, ModuleTheme? theme = null)
    {
        if (theme?.TextColor is string accent) return (Brush(accent), Brush(accent), Brush("#45C0FF60"));
        return IsDark(color) ? (Brush("#FFF7EF"), Brush("#D3C7BC"), Brush("#38FFFFFF"))
            : (Brush("#211C1A"), Brush("#625650"), Brush("#3628211E"));
    }

    internal static bool IsDark(Color color)
    {
        static double Linear(byte value)
        {
            double component = value / 255d;
            return component <= 0.04045 ? component / 12.92 : Math.Pow((component + 0.055) / 1.055, 2.4);
        }
        return Linear(color.R) * 0.2126 + Linear(color.G) * 0.7152 + Linear(color.B) * 0.0722 < 0.179;
    }

    internal static Color Blend(Color source, Color target, double fraction)
    {
        byte Mix(byte first, byte second) => (byte)Math.Round(first * (1 - fraction) + second * fraction);
        return Color.FromRgb(Mix(source.R, target.R), Mix(source.G, target.G), Mix(source.B, target.B));
    }

    internal static BitmapImage ReadBackgroundImage(Stream stream)
    {
        var frame = BitmapDecoder.Create(stream, BitmapCreateOptions.DelayCreation, BitmapCacheOption.None).Frames[0];
        bool landscape = frame.PixelWidth >= frame.PixelHeight;
        int longestSide = Math.Max(frame.PixelWidth, frame.PixelHeight);
        stream.Position = 0;
        var image = new BitmapImage();
        image.BeginInit();
        image.StreamSource = stream;
        image.CacheOption = BitmapCacheOption.OnLoad;
        if (longestSide > 1440)
        {
            if (landscape) image.DecodePixelWidth = 1440;
            else image.DecodePixelHeight = 1440;
        }
        image.EndInit();
        image.Freeze();
        return image;
    }

    internal static Brush ModuleBackground(Color color, BackgroundStyle style, int transparency, int strength,
        BitmapSource? image, ModuleTheme? theme)
    {
        var fill = new SolidColorBrush(color);
        bool dark = IsDark(color);
        Color shade = dark ? Colors.White : Colors.Black;
        Color fade = dark ? Colors.Black : Colors.White;
        Brush result = fill;
        switch (style)
        {
            case BackgroundStyle.VerticalGradient:
            case BackgroundStyle.DiagonalGradient:
                double fraction = Math.Clamp(strength, 0, 100) / 100d;
                Color end = Blend(color, theme?.GradientEnd is string endColor ? ReadColor(endColor) : fade, fraction);
                bool diagonal = style == BackgroundStyle.DiagonalGradient;
                var gradient = new LinearGradientBrush(color, end,
                    new Point(diagonal ? 0 : 0.5, 0), new Point(diagonal ? 1 : 0.5, 1));
                if (theme?.GradientMidpoint is string midpoint)
                    gradient.GradientStops.Insert(1, new GradientStop(Blend(color, ReadColor(midpoint), fraction), 0.42));
                result = gradient;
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
                if (theme?.PatternColor is string markColor) shade = ReadColor(markColor);
                var drawing = new DrawingGroup();
                drawing.Children.Add(new GeometryDrawing(fill, null, new RectangleGeometry(tile)));
                drawing.Children.Add(new GeometryDrawing(new SolidColorBrush(shade), null, mark));
                result = new DrawingBrush(drawing)
                {
                    TileMode = TileMode.Tile, ViewportUnits = BrushMappingMode.Absolute,
                    ViewboxUnits = BrushMappingMode.Absolute, Viewport = tile, Viewbox = tile
                };
                break;
            case BackgroundStyle.Image when image is not null:
                var bounds = new Rect(0, 0, image.PixelWidth, image.PixelHeight);
                var rectangle = new RectangleGeometry(bounds);
                Color tint = Blend(color, fade, 0.65);
                var photo = new DrawingGroup();
                photo.Children.Add(new GeometryDrawing(new SolidColorBrush(tint), null, rectangle));
                photo.Children.Add(new ImageDrawing(image, bounds));
                tint.A = 133;
                photo.Children.Add(new GeometryDrawing(new SolidColorBrush(tint), null, rectangle));
                result = new DrawingBrush(photo) { Stretch = Stretch.UniformToFill };
                break;
        }
        result.Opacity = (100 - Math.Clamp(transparency, 0, 100)) / 100d;
        result.Freeze();
        return result;
    }

    internal static readonly ControlTemplate FileSelection = CreateFileSelection();
    internal static readonly DrawingImage ColorWheel = CreateColorWheel();
    internal static readonly Geometry OutlinedFolder = Geometry.Parse(
        "M 2,13 L 2,4 A 2,2 0 0 1 4,2 L 7,2 L 9,4 L 16,4 A 2,2 0 0 1 18,6 L 18,13 A 2,2 0 0 1 16,15 L 4,15 A 2,2 0 0 1 2,13 Z");
    internal static readonly Geometry FoldedNote = Geometry.Parse(
        "M 12,1.5 L 4,1.5 Q 2,1.5 2,3.5 L 2,12.5 Q 2,14.5 4,14.5 L 9.5,14.5 L 14,10 L 14,3.5 Q 14,1.5 12,1.5 Z M 9.5,14.5 L 9.5,11 Q 9.5,10 10.5,10 L 14,10");

    private static DrawingImage CreateColorWheel()
    {
        var drawing = new DrawingGroup();
        var center = new Point(9, 9);
        drawing.Children.Add(new GeometryDrawing(Brush("#B3B8C2"), null, new EllipseGeometry(center, 9, 9)));
        drawing.Children.Add(new GeometryDrawing(Brushes.White, null, new EllipseGeometry(center, 8, 8)));
        Color[] hues = [ReadColor("#F65050"), ReadColor("#F9D552"), ReadColor("#78DB67"),
            ReadColor("#45CCDA"), ReadColor("#5778E9"), ReadColor("#C056DF"), ReadColor("#F65050")];
        Point Edge(double degrees)
        {
            double angle = degrees * Math.PI / 180;
            return new Point(center.X + Math.Cos(angle) * 6.1, center.Y + Math.Sin(angle) * 6.1);
        }
        for (int degrees = 0; degrees < 360; degrees += 6)
        {
            var sector = new StreamGeometry();
            using (var context = sector.Open())
            {
                context.BeginFigure(center, true, true);
                context.LineTo(Edge(degrees - 1), true, false);
                context.ArcTo(Edge(degrees + 7), new Size(6.1, 6.1), 0, false, SweepDirection.Clockwise, true, false);
            }
            int hue = degrees / 60;
            Color fill = Blend(hues[hue], hues[hue + 1], (degrees % 60) / 60d);
            drawing.Children.Add(new GeometryDrawing(new SolidColorBrush(fill), null, sector));
        }
        var image = new DrawingImage(drawing);
        image.Freeze();
        return image;
    }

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
        selected.Setters.Add(new Setter(Border.BorderBrushProperty, new Binding(nameof(Control.BorderBrush))
        {
            RelativeSource = new RelativeSource(RelativeSourceMode.TemplatedParent)
        }, "Selection"));
        selected.Setters.Add(new Setter(Border.BackgroundProperty, new Binding(nameof(Control.Background))
        {
            RelativeSource = new RelativeSource(RelativeSourceMode.TemplatedParent)
        }, "Selection"));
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
