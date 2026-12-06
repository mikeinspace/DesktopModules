namespace DesktopModules.Core;

public static class FolderSearch
{
    public sealed record Match(string Path, string[] Trail);

    public static IEnumerable<Match> Find(string root, string query, CancellationToken cancellation = default)
    {
        var pending = new Stack<(string Folder, string[] Trail)>();
        pending.Push((root, []));
        var options = new EnumerationOptions { IgnoreInaccessible = true, AttributesToSkip = FileAttributes.Hidden };
        while (pending.TryPop(out var entry))
        {
            cancellation.ThrowIfCancellationRequested();
            string[] entries;
            try { entries = Directory.GetFileSystemEntries(entry.Folder, "*", options); }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException) { continue; }
            foreach (string path in entries)
            {
                cancellation.ThrowIfCancellationRequested();
                string name = Path.GetFileName(path);
                if (name.Contains(query, StringComparison.CurrentCultureIgnoreCase))
                    yield return new Match(path, entry.Trail);
                if (query.Length > 0 && Module.BrowsingChild(entry.Folder, name) is string child)
                    pending.Push((child, [..entry.Trail, name]));
            }
        }
    }
}
