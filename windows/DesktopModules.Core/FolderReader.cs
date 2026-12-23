using System.Diagnostics;
using System.Security;

namespace DesktopModules.Core;

public sealed record FolderEntry(string Path, bool IsFolder, long? Bytes, DateTime? Modified)
{
    /// <summary>Reads one file's details, for a shortcut or a row that may have changed since its folder was listed.</summary>
    public static FolderEntry For(string path)
    {
        try
        {
            FileSystemInfo info = Directory.Exists(path) ? new DirectoryInfo(path) : new FileInfo(path);
            return info.Exists ? From(info) : new(path, false, null, null);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or ArgumentException)
        {
            return new(path, false, null, null);
        }
    }

    // Windows supplies these values with the listing, so a large folder needs no further reads for each file.
    private static FolderEntry From(FileSystemInfo info) =>
        new(info.FullName, info is DirectoryInfo, (info as FileInfo)?.Length, info.LastWriteTime);

    public static FolderEntry[] List(string folder) => new DirectoryInfo(folder).EnumerateFileSystemInfos()
        .Where(info => (info.Attributes & FileAttributes.Hidden) == 0)
        .Select(info => From(info) with { Path = System.IO.Path.Combine(folder, info.Name) })
        .OrderBy(entry => System.IO.Path.GetFileName(entry.Path), StringComparer.CurrentCultureIgnoreCase).ToArray();
}

/// <summary>Identifies a full read, so the next check can tell whether another one is needed.</summary>
public sealed record FolderStamp(string Folder, DateTime Modified, DateTime ReadAt, TimeSpan Duration)
{
    // A folder's date misses some changes, such as hiding a file, and some drives never update it,
    // so the folder is still listed now and then. A slow folder is listed less often.
    private TimeSpan Lifetime => TimeSpan.FromSeconds(Math.Max(10, Duration.TotalSeconds * 10));

    internal bool IsCurrent(string folder, DateTime modified, DateTime now) =>
        Folder == folder && Modified == modified && now - ReadAt < Lifetime &&
        // Some drives keep dates to the nearest two seconds, so a newer change could share this one's date.
        (ReadAt - modified).Duration() > TimeSpan.FromSeconds(3);
}

/// <summary>One look at a linked folder. It touches the disk, so it belongs off the interface thread.</summary>
/// <param name="Trail">The subfolders that could still be opened.</param>
/// <param name="Folder">Null when the linked folder is unavailable.</param>
/// <param name="Entries">Null when nothing has changed since the last full read.</param>
/// <param name="Problem">Why the requested folder couldn't be opened, if it couldn't.</param>
public sealed record FolderReading(string[] Trail, string? Folder, FolderEntry[]? Entries,
    IReadOnlyDictionary<string, FolderEntry> Details, FolderStamp? Stamp, string? Problem)
{
    public static FolderReading Read(string? root, IReadOnlyList<string> trail, IEnumerable<string> visible,
        FolderStamp? last = null, DateTime? time = null)
    {
        DateTime now = time ?? DateTime.UtcNow;
        long started = Stopwatch.GetTimestamp();
        string[] remaining = [.. trail];
        string? problem = null;
        FolderReading Finish(string? folder, FolderEntry[]? entries, FolderStamp? stamp) => new(remaining, folder, entries,
            visible.Distinct(StringComparer.Ordinal).ToDictionary(path => path, FolderEntry.For, StringComparer.Ordinal), stamp, problem);

        if (root is null) return Finish(null, null, null);
        while (true)
        {
            try
            {
                string folder = root;
                foreach (string name in remaining)
                    folder = Module.BrowsingChild(folder, name) ?? throw new DirectoryNotFoundException("The folder is unavailable.");
                // The date comes first, so a change made during the read is caught by the next check.
                DateTime modified = Directory.GetLastWriteTimeUtc(folder);
                if (last?.IsCurrent(folder, modified, now) == true) return Finish(folder, null, last);
                FolderEntry[] entries = FolderEntry.List(folder);
                return Finish(folder, entries, new(folder, modified, now, Stopwatch.GetElapsedTime(started)));
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException or SecurityException
                or ArgumentException or NotSupportedException)
            {
                problem ??= error.Message;
                if (remaining.Length == 0) return Finish(null, [], null);
                remaining = remaining[..^1];
            }
        }
    }
}

/// <summary>
/// Runs one module's readings in the background. <paramref name="deliver"/> brings each result back to the interface thread.
/// Only one waits at a time, so a drive that stops responding can't collect a queue of them.
/// </summary>
public sealed class FolderReader(Func<string?> root, Func<IReadOnlyList<string>> visible, Action<FolderReading> show,
    Action<Action> deliver)
{
    private int _generation;
    private bool _reading;
    private bool _readAgain;
    private string[] _trail = [];
    private FolderStamp? _last;
    private List<Action<FolderReading>> _waiting = [];

    /// <summary>A light check: the folder is listed only if it appears to have changed.</summary>
    public void Check()
    {
        if (!_reading) Start(_last);
    }

    /// <summary>Lists the folder, then calls <paramref name="then"/> once the result is showing.
    /// A new trail replaces any reading of the old one.</summary>
    public void Read(IEnumerable<string>? trail = null, Action<FolderReading>? then = null)
    {
        if (trail?.ToArray() is { } requested && !requested.SequenceEqual(_trail, StringComparer.Ordinal))
        {
            Cancel();
            _trail = requested;
        }
        if (then is not null) _waiting.Add(then);
        if (_reading) _readAgain = true;
        else Start(null);
    }

    /// <summary>Forgets the folder and any reading of it, for when the module lists something else.</summary>
    public void Reset()
    {
        Cancel();
        _trail = [];
        _last = null;
    }

    private void Cancel()
    {
        _generation++;
        _reading = _readAgain = false;
        _waiting = [];
    }

    private void Start(FolderStamp? last)
    {
        _reading = true;
        int generation = _generation;
        string? folder = root();
        string[] trail = _trail;
        IReadOnlyList<string> rows = visible();
        Task.Run(() =>
        {
            var reading = FolderReading.Read(folder, trail, rows, last);
            deliver(() => Finish(reading, generation));
        });
    }

    private void Finish(FolderReading reading, int generation)
    {
        if (generation != _generation) return;
        _reading = false;
        _trail = reading.Trail;
        _last = reading.Stamp;
        show(reading);
        // Showing a reading can ask for another one.
        if (generation != _generation || _reading) return;
        if (_readAgain)
        {
            _readAgain = false;
            Start(null);
            return;
        }
        var waiting = _waiting;
        _waiting = [];
        foreach (var then in waiting) then(reading);
    }
}
