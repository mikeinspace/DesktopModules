using System.Text.Json;

namespace DesktopModules.Core;

/// <summary>A daily backup that can be restored, with the time it was saved.</summary>
public sealed record LayoutRecovery(DateTime Saved, List<Module> Modules, IslandSettings? Island = null, List<SavedModuleTheme>? Themes = null)
{
    /// <summary>Puts back saved themes and Island settings whose own files are missing or damaged. Readable ones are newer, so they stay.</summary>
    public void FillIn(string themeFile, string islandFile)
    {
        if (Themes is not null && !IsReadable<List<SavedModuleTheme>>(themeFile)) LayoutStore.Write(themeFile, Themes);
        if (Island is not null && !IsReadable<IslandSettings>(islandFile)) LayoutStore.Write(islandFile, Island);
    }

    private static bool IsReadable<T>(string file)
    {
        if (!File.Exists(file)) return false;
        try { return JsonSerializer.Deserialize<T>(File.ReadAllText(file)) is not null; }
        catch (JsonException) { return false; }
    }

    /// <summary>Finds the readable backups, newest first. Damaged ones are left out.</summary>
    public static List<LayoutRecovery> Find(string folder, string home, string desktop)
    {
        var found = new List<LayoutRecovery>();
        try
        {
            foreach (string file in Directory.GetFiles(folder, "*.json"))
            {
                try
                {
                    LayoutBackup backup = LayoutBackup.Read(file);
                    found.Add(new(File.GetLastWriteTime(file), backup.Restore(home, desktop), backup.RestoreIsland(home, desktop), backup.RestoreThemes()));
                }
                catch (Exception error) when (error is IOException or UnauthorizedAccessException or InvalidDataException or ArgumentException) { }
            }
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
        return [.. found.OrderByDescending(backup => backup.Saved)];
    }
}
