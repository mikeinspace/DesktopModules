namespace DesktopModules.Core;

public sealed class FileMoves(Func<string, string?> identity)
{
    private sealed record Receipt(string Source, string Target, string Item, string Parent);
    private List<Receipt> latest = [];
    public Guid? UndoBatch { get; private set; }
    public bool CanUndo => latest.Count > 0;

    public IReadOnlyList<string> MoveInto(IEnumerable<string> items, string folder) => MoveInto(items, folder, out _);

    public IReadOnlyList<string> MoveInto(IEnumerable<string> items, string folder, out List<string> successful)
    {
        successful = [];
        var recorded = new List<Receipt>();
        var errors = new List<string>();
        foreach (string original in items.Distinct(StringComparer.OrdinalIgnoreCase))
        {
            try
            {
                string source = Path.GetFullPath(original);
                string target = Path.Combine(folder, Path.GetFileName(source));
                if (string.Equals(source, target, StringComparison.OrdinalIgnoreCase)) continue;
                string? parent = identity(Path.GetDirectoryName(source)!);
                Move(source, target);
                successful.Add(source);
                if (identity(target) is string item && parent is not null)
                    recorded.Add(new Receipt(source, target, item, parent));
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException or ArgumentException)
            {
                errors.Add($"{Path.GetFileName(original)}: {error.Message}");
            }
        }
        if (recorded.Count > 0)
        {
            latest = recorded;
            UndoBatch = Guid.NewGuid();
        }
        return errors;
    }

    public IReadOnlyList<string> Undo()
    {
        var errors = new List<string>();
        var failed = new List<Receipt>();
        for (int index = latest.Count - 1; index >= 0; index--)
        {
            Receipt receipt = latest[index];
            try
            {
                if (identity(receipt.Target) != receipt.Item || identity(Path.GetDirectoryName(receipt.Source)!) != receipt.Parent)
                    throw new IOException("The moved item or its original folder has changed.");
                Move(receipt.Target, receipt.Source);
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                failed.Add(receipt);
                errors.Add($"{Path.GetFileName(receipt.Target)}: {error.Message}");
            }
        }
        failed.Reverse();
        latest = failed;
        if (failed.Count == 0) UndoBatch = null;
        return errors;
    }

    public static string Rename(string path, string name)
    {
        string stem = name.Split('.')[0].ToUpperInvariant();
        bool reserved = stem is "CON" or "PRN" or "AUX" or "NUL" ||
            (stem.Length == 4 && (stem.StartsWith("COM") || stem.StartsWith("LPT")) && "123456789¹²³".Contains(stem[3]));
        if (string.IsNullOrWhiteSpace(name) || name.EndsWith('.') || name.EndsWith(' ') || reserved
            || name.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 || name.Contains('/') || name.Contains('\\'))
            throw new ArgumentException("Enter a valid Windows file or folder name.");
        var target = Path.Combine(Path.GetDirectoryName(path)!, name);
        if (string.Equals(path, target, StringComparison.Ordinal)) return path;
        Move(path, target);
        return target;
    }

    private static void Move(string source, string target)
    {
        if (Path.Exists(target) && !string.Equals(source, target, StringComparison.OrdinalIgnoreCase))
            throw new IOException("An item with that name already exists.");
        if (Directory.Exists(source)) Directory.Move(source, target);
        else File.Move(source, target, false);
    }
}
