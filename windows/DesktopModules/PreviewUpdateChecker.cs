using System;
using System.IO;
using System.Net.Http;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Threading;
using DesktopModules.Core;

namespace DesktopModules.Windows;

/// <summary>Unsigned preview installers are never run by the application.</summary>
internal sealed class PreviewUpdateChecker
{
    private sealed class Preferences
    {
        public Preferences() { }
        public bool Automatic { get; set; } = true;
        public DateTimeOffset LastCheck { get; set; }
        public string? LastOffered { get; set; }
    }
    private readonly string _file;
    private readonly Preferences _preferences;
    private readonly DispatcherTimer _timer = new() { Interval = TimeSpan.FromSeconds(15) };
    private readonly CancellationTokenSource _closed = new();
    private bool _running;
    private static readonly HttpClient Client = new(new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false })
    { Timeout = TimeSpan.FromSeconds(20) };
    internal PreviewUpdateChecker(string file)
    {
        _file = file;
        try { _preferences = File.Exists(file) ? JsonSerializer.Deserialize<Preferences>(File.ReadAllText(file)) ?? new() : new(); }
        catch (Exception error) when (error is IOException or JsonException or UnauthorizedAccessException) { _preferences = new(); }
        _timer.Tick += async (_, _) =>
        {
            _timer.Interval = TimeSpan.FromMinutes(5);
            await Check(false);
        };
    }
    internal bool Automatic
    {
        get => _preferences.Automatic;
        set { _preferences.Automatic = value; Save(); }
    }
    internal void Start() => _timer.Start();
    internal void Stop() { _timer.Stop(); _closed.Cancel(); }
    private void Save()
    {
        try { LayoutStore.Write(_file, _preferences); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { /* Keep the in-memory preference. */ }
    }
    internal async Task Check(bool manual)
    {
        if (_running)
        {
            if (manual) MessageBox.Show("A check is already in progress.", "Desktop Modules");
            return;
        }
        if (!manual && (!Automatic || DateTimeOffset.Now - _preferences.LastCheck < TimeSpan.FromDays(1))) return;
        var assemblyVersion = Assembly.GetExecutingAssembly().GetName().Version ?? new Version(0, 0, 0);
        var installed = new Version(assemblyVersion.Major, assemblyVersion.Minor, Math.Max(0, assemblyVersion.Build));
        string architecture = RuntimeInformation.ProcessArchitecture switch
        { Architecture.X64 => "x64", Architecture.Arm64 => "arm64", _ => "" };
        _running = true;
        _preferences.LastCheck = DateTimeOffset.Now;
        Save();
        try
        {
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(_closed.Token);
            timeout.CancelAfter(TimeSpan.FromSeconds(25));
            using var request = new HttpRequestMessage(HttpMethod.Get, "https://api.github.com/repos/mikeinspace/DesktopModules/releases?per_page=50");
            request.Headers.UserAgent.ParseAdd($"DesktopModules/{installed}");
            request.Headers.Accept.ParseAdd("application/vnd.github+json");
            using var response = await Client.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, timeout.Token);
            response.EnsureSuccessStatusCode();
            if (response.Content.Headers.ContentLength > 8_000_000) throw new InvalidDataException("Unexpected release response size.");
            // Bound even chunked responses rather than buffering arbitrarily large metadata.
            using var stream = await response.Content.ReadAsStreamAsync(timeout.Token);
            using var buffer = new MemoryStream();
            byte[] bytes = new byte[8192];
            int count;
            while ((count = await stream.ReadAsync(bytes.AsMemory(), timeout.Token)) > 0)
            {
                if (buffer.Length + count > 8_000_000) throw new InvalidDataException("Unexpected release response size.");
                buffer.Write(bytes, 0, count);
            }
            var update = PreviewUpdate.Newest(System.Text.Encoding.UTF8.GetString(buffer.ToArray()), installed, architecture);
            if (_closed.IsCancellationRequested || (!manual && !Automatic)) return;
            if (update is null)
            {
                if (manual) MessageBox.Show($"Desktop Modules {installed} is the newest available Windows preview.", "You’re up to date");
                return;
            }
            if (!manual && _preferences.LastOffered == update.Version.ToString()) return;
            _preferences.LastOffered = update.Version.ToString();
            Save();
            if (MessageBox.Show($"Desktop Modules {update.Version} is available. You’re using {installed}.\n\nThis preview requires manual installation. Open the official GitHub release to review and download?", "Desktop Modules update", MessageBoxButton.YesNo, MessageBoxImage.Information) == MessageBoxResult.Yes)
                WindowsShell.Open(update.ReleasePage.AbsoluteUri);
        }
        catch (Exception error) when (error is HttpRequestException or OperationCanceledException or JsonException or IOException or InvalidOperationException or System.Collections.Generic.KeyNotFoundException or FormatException or System.ComponentModel.Win32Exception)
        {
            if (manual && !_closed.IsCancellationRequested) MessageBox.Show("Couldn’t check for updates. Try again later or visit the Desktop Modules releases page.", "Desktop Modules");
        }
        finally { _running = false; }
    }
}
