namespace DesktopModules.Core;

/// <summary>What a new user picks on the setup page. Nothing is created until they finish.</summary>
public sealed record FirstRunChoice(string Folder, string Theme = "Deep Ocean", bool Island = true, bool Cards = false)
{
    public static IReadOnlyList<string> CardNames { get; } = Array.AsReadOnly<string>(["World Clock", "Notepad"]);

    /// <summary>Someone with any saved settings has used the app before, even if they never changed the layout.</summary>
    public static bool IsNeeded(string settings) =>
        !new[] { "layout.json", "island.json", "themes.json", "updates.json" }.Any(name => File.Exists(Path.Combine(settings, name)));

    public static string NameFor(string folder)
    {
        string name = Path.GetFileName(Path.TrimEndingDirectorySeparator(folder));
        return name.Length > 0 ? name : folder;
    }

    public List<Module> Modules()
    {
        var files = new Module { Name = NameFor(Folder), Left = 30, Top = 60, Width = 424, Height = 262 };
        files.SetFolder(Folder);
        List<Module> made = [files];
        if (Cards)
        {
            var panel = new Module { Name = "Cards", Left = 30, Top = 346, Width = 480, Height = 260, CardOnly = true };
            foreach (string card in CardNames) ModuleCards.Add(panel, card);
            made.Add(panel);
        }
        if (ModuleTheme.Find(Theme) is ModuleTheme theme) made.ForEach(theme.ApplyTo);
        return made;
    }
}
