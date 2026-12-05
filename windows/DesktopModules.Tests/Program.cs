using DesktopModules.Core;

string fixture = Directory.CreateTempSubdirectory("desktop-modules-").FullName;
try
{
    string desktop = Directory.CreateDirectory(Path.Combine(fixture, "Desktop")).FullName;
    string folder = Directory.CreateDirectory(Path.Combine(desktop, "Projects")).FullName;
    string first = Path.Combine(desktop, "One.txt");
    string second = Path.Combine(desktop, "Two.txt");
    File.WriteAllText(first, "one");
    File.WriteAllText(second, "two");
    var service = new FileMoves(path => !Path.Exists(path) ? null
        : Directory.Exists(path) ? path : File.ReadAllText(path));
    Check(service.MoveInto([first, second], folder).Count == 0 && service.CanUndo);
    Check(!File.Exists(first) && File.Exists(Path.Combine(folder, "One.txt")));
    File.WriteAllText(first, "collision");
    Check(service.Undo().Count == 1 && service.CanUndo);
    Check(File.ReadAllText(first) == "collision" && File.ReadAllText(second) == "two");
    File.Delete(first);
    Check(service.Undo().Count == 0 && !service.CanUndo && File.ReadAllText(first) == "one");
    try { FileMoves.Rename(first, "Two.txt"); throw new InvalidOperationException("Rename replaced a file"); }
    catch (IOException) { }
    var layout = new Module { Folder = folder, NotesOpen = true, NoteWidth = 232,
        Notes = [new NoteLine([new NoteRun("☐ Review "), new NoteRun("One.txt", first)])] };
    layout.FreePlacement = true;
    layout.BackgroundStyle = BackgroundStyle.Image;
    layout.BackgroundImage = [0x01, 0x02, 0x03];
    layout.GradientStrength = 78;
    layout.NoteColor = "#42617A";
    layout.IconPositions[first] = new IconPosition(72.5, 138);
    var store = new LayoutStore(Path.Combine(fixture, "config", "layout.json"));
    Check(store.Load() is null);
    store.Save([layout]);
    Module restored = store.Load()!.Single();
    Check(restored.NotesOpen && restored.NoteWidth == 232 && restored.Notes[0].Runs[1].Path == first);
    Check(restored.FreePlacement && restored.IconPositions[first] == new IconPosition(72.5, 138));
    Check(restored.BackgroundStyle == BackgroundStyle.Image && restored.BackgroundImage!.SequenceEqual(layout.BackgroundImage));
    Check(restored.GradientStrength == 78 && restored.NoteColor == "#42617A");
    var legacy = System.Text.Json.JsonSerializer.Deserialize<Module>("{}")!;
    Check(legacy.BackgroundStyle == BackgroundStyle.Solid && legacy.GradientStrength == 24 && legacy.NoteColor is null);
    restored.Transparency = 37;
    foreach (ModuleTheme theme in ModuleTheme.All)
    {
        theme.ApplyTo(restored);
        store.Save([restored]);
        Module selected = store.Load()!.Single();
        Check(ModuleTheme.Find(selected.Theme) == theme && selected.Color == theme.Color && selected.BackgroundStyle == theme.Style);
        Check(selected.NoteColor == layout.NoteColor && selected.Transparency == 37 && selected.BackgroundImage!.SequenceEqual(layout.BackgroundImage));
    }
    restored.Folder = null;
    restored.AddShortcuts([first, second, first]);
    restored.Reorder(restored.Items(), first, second, true);
    Check(restored.Items().SequenceEqual([second, first]));
    Console.WriteLine("Passed layout, checklist and link persistence, file ordering, and move/undo conflict checks.");
}
finally { Directory.Delete(fixture, true); }

static void Check(bool condition)
{
    if (!condition) throw new InvalidOperationException("Desktop Modules regression check failed.");
}
