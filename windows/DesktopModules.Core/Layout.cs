using System.Text.Json;

namespace DesktopModules.Core;

public sealed class Module
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Name { get; set; } = "Module";
    public double Left { get; set; } = 30;
    public double Top { get; set; } = 40;
    public double Width { get; set; } = 334;
    public double Height { get; set; } = 248;
    public string Color { get; set; } = "#F5F3EE";
    public string? Theme { get; set; }
    public BackgroundStyle BackgroundStyle { get; set; }
    public int GradientStrength { get; set; } = 24;
    public byte[]? BackgroundImage { get; set; }
    public int Transparency { get; set; }
    public int IconSize { get; set; } = 100;
    public bool ListView { get; set; }
    public string? Folder { get; set; }
    public bool LinkOnFirstDrop { get; set; }
    public List<string> Shortcuts { get; set; } = [];
    public List<string> FolderOrder { get; set; } = [];
    public Dictionary<string, List<string>>? SubfolderOrders { get; set; }
    public bool NotesOpen { get; set; }
    public bool CardOnly { get; set; }
    public bool ShowsCards { get; set; }
    public List<string> Cards { get; set; } = [];
    public string CardNote { get; set; } = "";
    public string? NoteColor { get; set; }
    public double NoteWidth { get; set; } = 218;
    public double NoteHeight { get; set; } = 121;
    public List<NoteLine> Notes { get; set; } = [];
    public bool FreePlacement { get; set; }
    public bool PositionLocked { get; set; }
    public ModuleStackMembership? Stack { get; set; }
    public Dictionary<string, IconPosition> IconPositions { get; set; } = new(StringComparer.OrdinalIgnoreCase);
    internal Module Copy() => (Module)MemberwiseClone();

    public static string? BrowsingChild(string parent, string name)
    {
        if (string.IsNullOrEmpty(name) || name is "." or ".." || name.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
            return null;
        string path = Path.Combine(parent, name);
        try
        {
            return Directory.Exists(path) && new DirectoryInfo(path).LinkTarget is null ? path : null;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { return null; }
    }

    public List<string> OrderFor(string? folder, bool create = false)
    {
        if (Folder is null || folder is null || string.Equals(folder, Folder, StringComparison.OrdinalIgnoreCase)) return FolderOrder;
        string relative = Path.GetRelativePath(Folder, folder);
        if (SubfolderOrders?.TryGetValue(relative, out List<string>? order) == true && order is not null) return order;
        order = [];
        if (create) (SubfolderOrders ??= new(StringComparer.OrdinalIgnoreCase))[relative] = order;
        return order;
    }

    /// <summary>Keeps an item's place when it is renamed, and the order and icon places inside a renamed folder.</summary>
    public void ItemRenamed(string path, string renamed, string? currentFolder = null)
    {
        int shortcut = Shortcuts.IndexOf(path);
        if (shortcut >= 0) Shortcuts[shortcut] = renamed;
        List<string> names = OrderFor(currentFolder);
        int place = names.IndexOf(Path.GetFileName(path));
        if (place >= 0) names[place] = Path.GetFileName(renamed);

        static string? Moved(string key, string from, string to) =>
            string.Equals(key, from, StringComparison.OrdinalIgnoreCase) ? to :
            key.StartsWith(from + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) ? to + key[from.Length..] : null;
        static void Rekey<T>(Dictionary<string, T> entries, string from, string to)
        {
            var moved = entries.Select(entry => (entry.Key, entry.Value, Next: Moved(entry.Key, from, to))).Where(entry => entry.Next is not null).ToList();
            foreach (var entry in moved) entries.Remove(entry.Key);
            foreach (var entry in moved) entries[entry.Next!] = entry.Value;
        }
        Rekey(IconPositions, path, renamed);
        if (Folder is not null && SubfolderOrders is not null)
            Rekey(SubfolderOrders, Path.GetRelativePath(Folder, path), Path.GetRelativePath(Folder, renamed));
    }

    public string[] Items(string? currentFolder = null)
    {
        if (CardOnly) return [];
        if (Folder is null) return Shortcuts.ToArray();
        return Arrange(FolderEntry.List(currentFolder ?? Folder), currentFolder);
    }

    /// <summary>Puts a folder's listing in the order saved for it.</summary>
    public string[] Arrange(IEnumerable<FolderEntry> listing, string? currentFolder = null)
    {
        string[] actual = listing.Select(entry => entry.Path).ToArray();
        var remaining = actual.ToDictionary(path => Path.GetFileName(path)!, path => path, StringComparer.Ordinal);
        var ordered = OrderFor(currentFolder).Where(remaining.ContainsKey).Select(name => remaining[name]).ToList();
        // A case-sensitive folder can hold two names that differ only by case.
        var listed = ordered.ToHashSet(StringComparer.Ordinal);
        ordered.AddRange(actual.Where(path => !listed.Contains(path)));
        return ordered.ToArray();
    }

    public void SetFolder(string? folder)
    {
        Folder = folder;
        LinkOnFirstDrop = false;
        FolderOrder.Clear();
        SubfolderOrders = null;
    }

    public static string FolderForDrop(IEnumerable<string> paths)
    {
        string? destination = null;
        foreach (string path in paths)
        {
            string source = Path.TrimEndingDirectorySeparator(Path.GetFullPath(path));
            string folder = Directory.Exists(source) ? source :
                File.Exists(source) && Path.GetDirectoryName(source) is string parent ? parent :
                throw new FileNotFoundException("The dropped item is unavailable.", path);
            if (destination is not null && !string.Equals(destination, folder, StringComparison.OrdinalIgnoreCase))
                throw new ArgumentException("Drop one folder, or drop files from the same folder.");
            destination = folder;
        }
        return destination ?? throw new ArgumentException("Drop a file or folder to link its location.");
    }

    /// <summary>Drops the shortcuts to originals that have moved elsewhere. A linked folder has none.</summary>
    public void RemoveShortcuts(IEnumerable<string> paths)
    {
        if (Folder is not null) return;
        var removed = paths.ToHashSet(StringComparer.OrdinalIgnoreCase);
        Shortcuts.RemoveAll(removed.Contains);
        foreach (string path in removed) IconPositions.Remove(path);
    }

    public void AddShortcuts(IEnumerable<string> paths)
    {
        LinkOnFirstDrop = false;
        var known = Shortcuts.ToHashSet(StringComparer.OrdinalIgnoreCase);
        Shortcuts.AddRange(paths.Select(Path.GetFullPath).Where(known.Add));
    }

    public void Reorder(IReadOnlyList<string> items, string source, string target, bool after, string? currentFolder = null)
    {
        var order = items.ToList();
        if (string.Equals(source, target, StringComparison.OrdinalIgnoreCase)
            || !order.Remove(source)) return;
        int index = order.IndexOf(target);
        if (index < 0) return;
        order.Insert(index + (after ? 1 : 0), source);
        if (Folder is null) Shortcuts = order;
        else
        {
            var stored = OrderFor(currentFolder, create: true);
            stored.Clear();
            stored.AddRange(order.Select(path => Path.GetFileName(path)!));
        }
    }
}

public enum BackgroundStyle { Solid, VerticalGradient, DiagonalGradient, Pinstripes, Dots, Image }

public sealed record ScratchpadColors(string Paper, string Header, string Text);

public sealed record ModuleTheme(string Name, string Color, BackgroundStyle Style, ScratchpadColors Scratchpad,
    string? GradientEnd = null, string? GradientMidpoint = null, string? PatternColor = null, string? TextColor = null, string Accent = "#CBD5E1")
{
    public static IReadOnlyList<ModuleTheme> All { get; } = Array.AsReadOnly<ModuleTheme>(
    [
        new("Vaporwave", "#263882", BackgroundStyle.DiagonalGradient, new("#261641", "#382057", "#C0FF60"),
            "#903568", "#4E277F", TextColor: "#C0FF60", Accent: "#C0FF60"),
        new("Deep Ocean", "#132A49", BackgroundStyle.DiagonalGradient, new("#D9F1F4", "#BEE4EB", "#163941"), "#126270", Accent: "#63E4DA"),
        new("Matcha", "#DCE8BE", BackgroundStyle.Pinstripes, new("#F2F5D8", "#E6EDBD", "#2B3A22"), PatternColor: "#4898AD7B", Accent: "#42662D"),
        new("Terracotta", "#F5DFC7", BackgroundStyle.DiagonalGradient, new("#FFEADC", "#F7CBB4", "#482720"), "#E79D82", Accent: "#913A24"),
        new("Pine", "#0C302F", BackgroundStyle.DiagonalGradient, new("#244B44", "#1C413A", "#E6FFF2"), "#28614E", Accent: "#78E5B1"),
        new("Wisteria", "#E8E4FF", BackgroundStyle.DiagonalGradient, new("#F2F0FF", "#DCD7FF", "#322858"), "#BBBFF1", Accent: "#5B419E"),
        new("Merlot", "#32172D", BackgroundStyle.DiagonalGradient, new("#50253D", "#42192F", "#FFEDF2"), "#792D48", Accent: "#FFA5BC"),
        new("Honey", "#FFEDBC", BackgroundStyle.DiagonalGradient, new("#FFF7DA", "#FCE9B0", "#493719"), "#EAC373", Accent: "#895006"),
        new("Graphite", "#292C35", BackgroundStyle.Dots, new("#373B47", "#454B59", "#F3F5FB"), PatternColor: "#40AFB9C4")
    ]);

    public static ModuleTheme? Find(string? name) => All.FirstOrDefault(theme => theme.Name == name);

    public void ApplyTo(Module module)
    {
        module.Theme = Name;
        module.Color = Color;
        module.BackgroundStyle = Style;
        if (GradientEnd is not null) module.GradientStrength = 100;
    }
}

public sealed record IconPosition(double X, double Y);

public sealed record NoteRun(string Text, string? Path = null);
public sealed record NoteLine(List<NoteRun> Runs);

public sealed record SavedModuleTheme(string Name, string Color, string? Theme, BackgroundStyle Style,
    int Strength, int Transparency, byte[]? Image, string? NoteColor)
{
    public static SavedModuleTheme Capture(string name, Module module) => new(name, module.Color, module.Theme,
        module.BackgroundStyle, module.GradientStrength, module.Transparency, module.BackgroundImage, module.NoteColor);

    public void ApplyTo(Module module)
    {
        module.Color = Color;
        module.Theme = Theme;
        module.BackgroundStyle = Style;
        module.GradientStrength = Strength;
        module.Transparency = Transparency;
        module.BackgroundImage = Image;
        module.NoteColor = NoteColor;
    }
}

/// <summary>The dashboard's saved choices, note and tray.</summary>
public sealed class IslandSettings
{
    public static readonly string[] Themes = ["Default", .. ModuleTheme.All.Select(theme => theme.Name)];
    public string AtRest { get; set; } = "Clock";
    public string Theme { get; set; } = "Default";
    public string City { get; set; } = "";
    public DateTimeOffset? Reminder { get; set; }
    public string ReminderText { get; set; } = "";
    public bool SearchShortcut { get; set; }
    public bool Enabled { get; set; }
    public string Note { get; set; } = "";
    public string[] Tray { get; set; } = [];

    /// <summary>Fills in what a damaged or older file leaves out.</summary>
    public IslandSettings Normalize()
    {
        AtRest ??= "Clock";
        Theme ??= "Default";
        City ??= "";
        ReminderText ??= "";
        Note ??= "";
        Tray = (Tray ?? []).Where(path => !string.IsNullOrWhiteSpace(path) && Path.IsPathFullyQualified(path))
            .Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
        return this;
    }
}

// Island and Themes are null in backups from 0.12.1 and earlier, which hold modules only.
public sealed record LayoutBackup(int Version, string Platform, string Home, string Desktop, List<Module> Modules,
    IslandSettings? Island = null, List<SavedModuleTheme>? Themes = null)
{
    public IslandSettings? RestoreIsland(string home, string desktop)
    {
        if (Island is null) return null;
        var restored = JsonSerializer.Deserialize<IslandSettings>(JsonSerializer.Serialize(Island))!.Normalize();
        restored.Tray = restored.Tray.Select(path => Rebase(path, home, desktop)).ToArray();
        return restored;
    }

    public List<SavedModuleTheme>? RestoreThemes()
    {
        if (Themes is null) return null;
        if (Themes.Exists(theme => theme is null || string.IsNullOrWhiteSpace(theme.Name) || string.IsNullOrWhiteSpace(theme.Color)))
            throw new InvalidDataException("The backup contains an invalid saved theme.");
        return [.. Themes];
    }

    private string Rebase(string path, string home, string desktop)
    {
        if (!Path.IsPathFullyQualified(path)) throw new InvalidDataException("The backup contains an invalid file path.");
        foreach (var (source, target) in new[] { (Desktop, desktop), (Home, home) })
        {
            string relative = Path.GetRelativePath(source, path);
            if (!Path.IsPathRooted(relative) && relative != ".." &&
                !relative.StartsWith(".." + Path.DirectorySeparatorChar, StringComparison.Ordinal))
                return Path.GetFullPath(Path.Combine(target, relative));
        }
        return Path.GetFullPath(path);
    }

    private const string Invalid = "Choose a valid Desktop Modules backup exported on Windows.";

    public static LayoutBackup Read(string file)
    {
        try { return JsonSerializer.Deserialize<LayoutBackup>(File.ReadAllText(file)) ?? throw new InvalidDataException(Invalid); }
        catch (JsonException error) { throw new InvalidDataException(Invalid, error); }
    }

    /// <summary>Whether every module has the values a panel needs to open.</summary>
    internal static bool IsUsable(List<Module>? modules) => modules is not null && !modules.Exists(module =>
            module is null || string.IsNullOrWhiteSpace(module.Name) || string.IsNullOrWhiteSpace(module.Color) || module.Shortcuts is null ||
            module.Shortcuts.Contains(null!) || module.FolderOrder is null || module.Notes is null || module.IconPositions is null ||
            module.Width <= 0 || module.Height <= 0 || !double.IsFinite(module.Top) ||
            !double.IsFinite(module.Left) || !double.IsFinite(module.Width) || !double.IsFinite(module.Height) ||
            !double.IsFinite(module.NoteHeight) || !double.IsFinite(module.NoteWidth) ||
            (module.Stack is not null && !module.Stack.HasValidFrame()) ||
            module.Notes.Exists(line => line?.Runs is null || line.Runs.Exists(run => run?.Text is null))) &&
        modules.Select(module => module.Id).Distinct().Count() == modules.Count;

    public List<Module> Restore(string home, string desktop)
    {
        if (Version != 1 || Platform != "Windows" || Home is null || Desktop is null || !Path.IsPathFullyQualified(Home) ||
            !Path.IsPathFullyQualified(Desktop) || !IsUsable(Modules))
            throw new InvalidDataException(Invalid);

        string Rebase(string path) => this.Rebase(path, home, desktop);
        var restored = Modules.Select(module => module.Copy()).ToList();
        foreach (Module module in restored)
        {
            module.Cards = ModuleCards.Normalize(module.Cards);
            module.CardNote ??= "";
            if (module.Folder is not null) module.Folder = Rebase(module.Folder);
            module.Shortcuts = module.Shortcuts.Select(Rebase).Distinct(StringComparer.OrdinalIgnoreCase).ToList();
            module.FolderOrder = [..module.FolderOrder];
            module.SubfolderOrders = module.SubfolderOrders?
                .Where(entry => entry.Value is not null)
                .ToDictionary(entry => entry.Key, entry => entry.Value.ToList(), StringComparer.Ordinal);
            module.Notes = module.Notes.Select(line => new NoteLine(line.Runs
                .Select(run => run.Path is null ? run : run with { Path = Rebase(run.Path) }).ToList())).ToList();
            var positions = new Dictionary<string, IconPosition>(StringComparer.OrdinalIgnoreCase);
            foreach (var (path, position) in module.IconPositions)
                if (position is not null && double.IsFinite(position.X) && double.IsFinite(position.Y))
                    positions[Rebase(path)] = position;
            module.IconPositions = positions;
        }
        return restored;
    }
}

public sealed class LayoutStore(string file)
{
    private static readonly JsonSerializerOptions Options = new() { WriteIndented = true };

    public List<Module>? Load()
    {
        if (!File.Exists(file)) return null;
        try
        {
            var modules = JsonSerializer.Deserialize<List<Module>>(File.ReadAllText(file), Options);
            return LayoutBackup.IsUsable(modules) ? modules : throw new InvalidDataException("The saved layout is damaged.");
        }
        catch (JsonException error) { throw new InvalidDataException("The saved layout is damaged.", error); }
    }

    public void Save(List<Module> modules) => Write(file, modules);

    /// <summary>Replaces a damaged layout, keeping a copy of it beside the new one.</summary>
    public void ReplaceDamaged(List<Module> modules)
    {
        File.Copy(file, Path.Combine(Path.GetDirectoryName(file)!, $"Damaged layout {Guid.NewGuid()}.json"));
        Save(modules);
    }

    public static void Write<T>(string file, T value)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        string temp = file + ".writing";
        try
        {
            File.WriteAllText(temp, JsonSerializer.Serialize(value, Options));
            File.Move(temp, file, true);
        }
        finally
        {
            if (File.Exists(temp)) File.Delete(temp);
        }
    }
}
