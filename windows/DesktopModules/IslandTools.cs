using System;
using System.Globalization;
using System.Net.Http;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using DesktopModules.Core;

namespace DesktopModules.Windows;

internal partial class IslandWindow
{
    private static readonly HttpClient WeatherClient = new() { Timeout = TimeSpan.FromSeconds(10) };
    private readonly CancellationTokenSource _toolsClosed = new();
    private bool _tools, _capture, _playing;
    private uint _clipSequence;
    private bool[] _cells = new bool[128];

    [DllImport("user32.dll")] private static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll", EntryPoint="PostMessageW")] private static extern bool PostMessage(IntPtr target, uint message, IntPtr from, IntPtr command);

    private void MediaCommand(object sender, RoutedEventArgs e)
    {
        int command = int.Parse((string)((Button)sender).Tag, CultureInfo.InvariantCulture);
        var handle = new WindowInteropHelper(this).Handle;
        PostMessage(handle, 0x0319, handle, (IntPtr)(command << 16));
    }

    internal static void TestTools()
    {
        var settings = new IslandSettings();
        var window = new IslandWindow(settings, () => { });
        window.SetExpanded(true);
        foreach (string theme in IslandSettings.Themes)
        {
            settings.Theme = theme;
            window.ApplyTheme();
            foreach (var (tray,tools) in new[] { (false,false), (true,false), (false,true) })
            {
                window.SetPane(tray,tools);
                window.Measure(new Size(454,650));
                window.Arrange(new Rect(0,0,454,650));
                if ((window.TrayPane.Visibility == Visibility.Visible) != tray ||
                    (window.ToolsPane.Visibility == Visibility.Visible) != tools ||
                    (window.HomePane.Visibility == Visibility.Visible) != (!tray && !tools))
                    throw new InvalidOperationException("Island navigation failed");
            }
        }
        window.StepLife(window,new RoutedEventArgs());
        window.WaterPlant(window,new RoutedEventArgs());
        window.WaterPlant(window,new RoutedEventArgs());
        if (settings.Growth != 1 || window._capture) throw new InvalidOperationException("Wrong garden or clipboard state");
        window.Close();
    }

    private void InitializeTools()
    {
        City.Text = _settings.City;
        var next = _settings.Reminder?.LocalDateTime ?? DateTime.Now.AddMinutes(30);
        ReminderDate.SelectedDate = next.Date;
        ReminderTime.Text = next.ToString("HH:mm",CultureInfo.InvariantCulture);
        ReminderText.Text = _settings.ReminderText;
        ReminderStatus.Text = _settings.Reminder is null ? "Use 24-hour time. Keep the Island running." : $"Due {next:g}";
        UpdateGarden();
        for (int i = 0; i < _cells.Length; i++)
        {
            int index = i;
            var cell = new Button { Margin = new Thickness(1), Padding = new Thickness(0) };
            System.Windows.Automation.AutomationProperties.SetName(cell,$"Cell {i + 1}");
            cell.Click += (_, _) => { _cells[index] = !_cells[index]; DrawLife(); };
            LifeBoard.Children.Add(cell);
        }
        ResetLife(this,new RoutedEventArgs());
    }

    private async void CheckWeather(object sender,RoutedEventArgs e)
    {
        string city = City.Text.Trim();
        if (city.Length == 0) return;
        var button = (Button)sender;
        button.IsEnabled = false;
        ForecastText.Text = "Checking…";
        try
        {
            var token = _toolsClosed.Token;
            using var places = JsonDocument.Parse(await WeatherClient.GetStringAsync(
                $"https://geocoding-api.open-meteo.com/v1/search?count=1&name={Uri.EscapeDataString(city)}", token));
            if (!places.RootElement.TryGetProperty("results",out var results) || results.GetArrayLength() == 0)
            { ForecastText.Text = "City not found."; return; }
            var place = results[0];
            string lat = place.GetProperty("latitude").GetDouble().ToString(CultureInfo.InvariantCulture);
            string lon = place.GetProperty("longitude").GetDouble().ToString(CultureInfo.InvariantCulture);
            using var report = JsonDocument.Parse(await WeatherClient.GetStringAsync(
                $"https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&current=temperature_2m,wind_speed_10m",token));
            var now = report.RootElement.GetProperty("current");
            ForecastText.Text = $"{place.GetProperty("name")} · {now.GetProperty("temperature_2m")} °C · Wind {now.GetProperty("wind_speed_10m")} km/h · {DateTime.Now:t}";
            _settings.City = city;
            _save();
        }
        catch (Exception ex) when (ex is HttpRequestException or OperationCanceledException or JsonException or
            InvalidOperationException or System.Collections.Generic.KeyNotFoundException or FormatException)
        { ForecastText.Text = "Weather unavailable. Try again later."; }
        finally { button.IsEnabled = true; }
    }

    private void SetReminder(object sender,RoutedEventArgs e)
    {
        if (ReminderDate.SelectedDate is not DateTime date ||
            !TimeOnly.TryParseExact(ReminderTime.Text,"HH:mm",CultureInfo.InvariantCulture,DateTimeStyles.None,out var time) ||
            date.Date + time.ToTimeSpan() <= DateTime.Now || TimeZoneInfo.Local.IsInvalidTime(date.Date + time.ToTimeSpan()))
        { ReminderStatus.Text = "Choose a future date and time (HH:mm)."; return; }
        _settings.Reminder = new DateTimeOffset(date.Date + time.ToTimeSpan());
        _settings.ReminderText = ReminderText.Text.Trim();
        ReminderStatus.Text = $"Due {_settings.Reminder:g} · Keep the Island running.";
        _save();
    }

    private void ClearReminder(object sender,RoutedEventArgs e)
    {
        _settings.Reminder = null;
        _settings.ReminderText = ReminderText.Text = "";
        ReminderStatus.Text = "No reminder set.";
        _save();
    }

    private void TickTools()
    {
        if (_settings.Reminder <= DateTimeOffset.Now)
        {
            string text = _settings.ReminderText;
            ClearReminder(this,new RoutedEventArgs());
            MessageBox.Show(this,string.IsNullOrEmpty(text) ? "Reminder due" : text,"Desktop Modules reminder");
        }
        if (_tools && _expanded)
        {
            if (_playing) StepLife(this,new RoutedEventArgs());
            UpdateGarden();
        }
        if (!_capture || _clipSequence == GetClipboardSequenceNumber()) return;
        try
        {
            uint sequence = GetClipboardSequenceNumber();
            var data = Clipboard.GetDataObject();
            if (data != null && !data.GetDataPresent("ExcludeClipboardContentFromMonitorProcessing") &&
                !data.GetDataPresent("CanIncludeInClipboardHistory") && data.GetData(DataFormats.UnicodeText) is string text &&
                text.Length is > 0 and <= 8000)
            {
                Clips.Items.Remove(text);
                Clips.Items.Insert(0,text);
                if (Clips.Items.Count > 20) Clips.Items.RemoveAt(20);
            }
            _clipSequence = sequence;
        }
        catch (ExternalException) { }
    }

    private void ToggleHistory(object sender,RoutedEventArgs e)
    {
        _capture = !_capture;
        ClearHistory(sender,e);
        CaptureToggle.Content = _capture ? "Stop and clear" : "Start history";
    }

    private void ClearHistory(object sender,RoutedEventArgs e)
    {
        Clips.Items.Clear();
        _clipSequence = GetClipboardSequenceNumber();
    }

    private void CopyHistory(object sender,RoutedEventArgs e)
    {
        if (Clips.SelectedItem is not string value) return;
        try { Clipboard.SetText(value); _clipSequence = GetClipboardSequenceNumber(); }
        catch (ExternalException) { MessageBox.Show(this,"The clipboard is busy."); }
    }

    private void UpdateGarden()
    {
        int stage = Math.Clamp(_settings.Growth,0,3);
        Garden.Text = new[] { "●  Seed", "🌱  Sprout", "🌿  Growing", "🌻  In bloom" }[stage];
        Water.Content = stage == 3 ? "Harvest" : "Water";
        Water.IsEnabled = stage == 3 || _settings.Watered != DateOnly.FromDateTime(DateTime.Today);
    }

    private void WaterPlant(object sender,RoutedEventArgs e)
    {
        if (_settings.Growth >= 3) _settings.Growth = 0;
        else
        {
            var today = DateOnly.FromDateTime(DateTime.Today);
            if (_settings.Watered == today) return;
            _settings.Watered = today;
            _settings.Growth++;
        }
        UpdateGarden();
        _save();
    }

    private void DrawLife()
    {
        for (int i = 0; i < _cells.Length; i++)
            ((Button)LifeBoard.Children[i]).Background = _cells[i] ? _selectedTab : (Brush)Resources["ButtonFill"];
    }
    private void StepLife(object sender,RoutedEventArgs e) { _cells = Life.Step(_cells,16); DrawLife(); }
    private void ToggleLife(object sender,RoutedEventArgs e) { _playing = !_playing; PlayLife.Content = _playing ? "Pause" : "Play"; }
    private void ResetLife(object sender,RoutedEventArgs e)
    {
        _playing = false;
        PlayLife.Content = "Play";
        Array.Clear(_cells);
        foreach (int index in new[] { 19,36,50,51,52,73,74,75 }) _cells[index] = true;
        DrawLife();
    }
}
