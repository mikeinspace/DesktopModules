namespace DesktopModules.Core;

public static class ModuleItems
{
    public static string Create(string parent, string name, bool directory)
    {
        name = name.Trim();
        if (name.Length == 0 || name.EndsWith('.') || name.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 ||
            name.Contains('\\') || name.Contains('/') || name.Contains(':'))
            throw new ArgumentException("Enter a valid file or folder name.");
        if (!directory && !name.EndsWith(".txt", StringComparison.OrdinalIgnoreCase)) name += ".txt";
        string path = Path.Combine(parent, name);
        if (!Directory.Exists(parent)) throw new DirectoryNotFoundException("Folder unavailable.");
        if (directory)
        {
            if (Directory.Exists(path)) throw new IOException("That folder already exists.");
            Directory.CreateDirectory(path);
        }
        else File.Open(path, FileMode.CreateNew, FileAccess.Write).Dispose();
        return path;
    }

    public static (string Size, string Modified) Details(string path)
    {
        try
        {
            FileSystemInfo info = Directory.Exists(path) ? new DirectoryInfo(path) : new FileInfo(path);
            if (!info.Exists) return ("—", "—");
            string size = "—";
            if (info is FileInfo file)
            {
                double value = file.Length;
                string[] units = ["B", "KB", "MB", "GB", "TB", "PB", "EB"];
                int index = 0;
                while (value >= 1024 && index < units.Length - 1) { value /= 1024; index++; }
                size = $"{value:0.#} {units[index]}";
            }
            return (size, info.LastWriteTime.ToString("g"));
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or ArgumentException)
        {
            return ("—", "—");
        }
    }
}
