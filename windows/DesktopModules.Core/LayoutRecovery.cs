namespace DesktopModules.Core;

/// <summary>A daily backup that can be restored, with the time it was saved.</summary>
public sealed record LayoutRecovery(DateTime Saved, List<Module> Modules)
{
    /// <summary>Finds the readable backups, newest first. Damaged ones are left out.</summary>
    public static List<LayoutRecovery> Find(string folder, string home, string desktop)
    {
        var found = new List<LayoutRecovery>();
        try
        {
            foreach (string file in Directory.GetFiles(folder, "*.json"))
            {
                try { found.Add(new(File.GetLastWriteTime(file), LayoutBackup.Read(file).Restore(home, desktop))); }
                catch (Exception error) when (error is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException) { }
            }
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
        return [.. found.OrderByDescending(backup => backup.Saved)];
    }
}
