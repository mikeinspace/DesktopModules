using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace DesktopModules.Windows;

internal sealed class PreviewWindow : Window
{
    private readonly Grid _body = new();
    private MediaElement? _media;

    internal PreviewWindow(string path)
    {
        Title = Path.GetFileName(path);
        Width = 710;
        Height = 510;
        MinWidth = 340;
        MinHeight = 240;
        Background = new SolidColorBrush(Color.FromRgb(249, 248, 245));
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        ShowInTaskbar = false;
        var root = new DockPanel { Margin = new Thickness(14) };
        var open = new Button { Content = "Open in default app", Padding = new Thickness(12, 6, 12, 6),
            HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 8, 0, 0) };
        open.Click += (_, _) => App.TryAction(() => WindowsShell.Open(path), "Couldn’t open the file", this);
        DockPanel.SetDock(open, Dock.Bottom);
        root.Children.Add(open);
        root.Children.Add(_body);
        Content = root;
        PreviewKeyDown += (_, e) =>
        {
            if (e.Key is Key.Space or Key.Escape) { e.Handled = true; Close(); }
        };
        Closed += (_, _) => _media?.Close();
        Loaded += async (_, _) => await LoadPreview(path);
    }

    private async Task LoadPreview(string path)
    {
        string extension = Path.GetExtension(path).ToLowerInvariant();
        if (new[] { ".mp4", ".m4v", ".wmv", ".mp3", ".wav", ".m4a" }.Contains(extension))
        {
            _media = new MediaElement { Source = new Uri(path), LoadedBehavior = MediaState.Manual,
                UnloadedBehavior = MediaState.Close, Stretch = Stretch.Uniform, ScrubbingEnabled = true };
            _media.MediaFailed += async (_, _) => await ShowShellPreview(path);
            _body.Children.Add(_media);
            _media.Play();
            return;
        }
        string[] textExtensions = [".txt", ".md", ".csv", ".json", ".xml", ".log", ".html", ".css", ".js", ".yaml", ".yml"];
        if (textExtensions.Contains(extension) && File.Exists(path))
        {
            try
            {
                string[] lines = await Task.Run(() => File.ReadLines(path).Take(600).ToArray());
                if (!IsVisible) return;
                _body.Children.Add(new TextBox { Text = string.Join(Environment.NewLine, lines), IsReadOnly = true,
                    FontFamily = new FontFamily("Consolas"), FontSize = 14, Padding = new Thickness(10),
                    HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
                return;
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
        }
        await ShowShellPreview(path);
    }

    private async Task ShowShellPreview(string path)
    {
        ImageSource? source = await Task.Run(() => WindowsShell.Thumbnail(path, 720));
        if (!IsVisible) return;
        _body.Children.Clear();
        if (source is not null)
            _body.Children.Add(new Image { Source = source, Stretch = Stretch.Uniform });
        else
            _body.Children.Add(new TextBlock { Text = "Preview unavailable", HorizontalAlignment = HorizontalAlignment.Center,
                VerticalAlignment = VerticalAlignment.Center, FontSize = 16 });
    }
}
