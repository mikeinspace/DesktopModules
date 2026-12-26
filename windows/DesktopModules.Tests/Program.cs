using DesktopModules.Core;

string fixture = Directory.CreateTempSubdirectory("desktop-modules-").FullName;
try
{
    const string updates = """
        [{"tag_name":"preview-0.99.0-win-0.12.0","draft":false,"prerelease":true,"assets":[]},
         {"tag_name":"preview-0.20.31-win-0.12.0","draft":false,"prerelease":true,"assets":[{"name":"Desktop-Modules-win-x64-Setup.exe","state":"uploaded","size":100}]},
         {"tag_name":"preview-0.20.32-win-0.13.0","draft":true,"prerelease":true,"assets":[{"name":"Desktop-Modules-win-x64-Setup.exe","state":"uploaded","size":100}]},
         {"tag_name":"preview-0.21.0-win-0.11.0","draft":false,"prerelease":true,"assets":[{"name":"Desktop-Modules-win-x64-Setup.exe","state":"uploaded","size":100}]}]
        """;
    var preview = PreviewUpdate.Newest(updates, new Version(0, 11, 0), "x64");
    Check(preview?.Version == new Version(0, 12, 0));
    Check(preview?.ReleasePage.AbsoluteUri == "https://github.com/mikeinspace/DesktopModules/releases/tag/preview-0.20.31-win-0.12.0");
    Check(PreviewUpdate.Newest(updates, new Version(0, 11, 0), "arm64") is null);
    Check(PreviewUpdate.Newest(updates, new Version(0, 12, 0), "x64") is null);
    // One automatic check a day, even after the clock was set ahead and back.
    var checkedAt = new DateTimeOffset(2026, 12, 26, 12, 0, 0, TimeSpan.Zero);
    Check(PreviewUpdate.IsDue(default, checkedAt) && PreviewUpdate.IsDue(checkedAt, checkedAt.AddDays(1)));
    Check(!PreviewUpdate.IsDue(checkedAt, checkedAt.AddHours(23)) && PreviewUpdate.IsDue(checkedAt.AddYears(1), checkedAt));
    var cardModule = new Module { CardOnly = true, Cards = ["World Clock", "Retired", "World Clock"], CardNote = "sample" };
    Check(ModuleCards.Normalize(cardModule.Cards).SequenceEqual(["World Clock"]));
    Check(ModuleCards.Add(cardModule, "Calculator"));
    Check(!ModuleCards.Add(cardModule, "Calculator") && !ModuleCards.Add(cardModule, "Unknown"));
    Check(ModuleCards.Move(cardModule, "Calculator", -1) && cardModule.Cards[0] == "Calculator");
    Check(!ModuleCards.Move(cardModule, "Calculator", -1));
    Check(cardModule.Items().Length == 0);
    var cardRoundTrip = System.Text.Json.JsonSerializer.Deserialize<Module>(System.Text.Json.JsonSerializer.Serialize(cardModule))!;
    Check(cardRoundTrip.CardOnly && cardRoundTrip.ShowsCards && cardRoundTrip.CardNote == "sample" &&
        cardRoundTrip.Cards.SequenceEqual(["Calculator", "World Clock"]));
    bool[] line = [false,false,false,true,true,true,false,false,false];
    Check(Life.Step(line,3).SequenceEqual(new[] {false,true,false,false,true,false,false,true,false}));
    Check(Life.Step(Life.Step(line,3),3).SequenceEqual(line));
    string desktop = Directory.CreateDirectory(Path.Combine(fixture, "Desktop")).FullName;
    string created = ModuleItems.Create(fixture, "Created", true);
    string note = ModuleItems.Create(created, "Note", false);
    File.WriteAllText(note, "keep");
    Check(note.EndsWith("Note.txt") && ModuleItems.Details(FolderEntry.For(note)).Size == "4 B");
    Check(ModuleItems.Details(FolderEntry.For(created)).Size == "—");
    Check(ModuleItems.Details(FolderEntry.For(Path.Combine(created, "Missing"))) == ("—", "—"));
    try { ModuleItems.Create(created, "Note.txt", false); Check(false); } catch (IOException) { }
    try { ModuleItems.Create(created, "../escape", true); Check(false); } catch (ArgumentException) { }
    Check(File.ReadAllText(note) == "keep");
    string folder = Directory.CreateDirectory(Path.Combine(desktop, "Projects")).FullName;
    string first = Path.Combine(desktop, "One.txt");
    string second = Path.Combine(desktop, "Two.txt");
    File.WriteAllText(first, "one");
    File.WriteAllText(second, "two");
    string assets = Directory.CreateDirectory(Path.Combine(folder, "Assets")).FullName;
    string cover = Path.Combine(assets, "Cover.txt");
    string logo = Path.Combine(assets, "Logo.txt");
    File.WriteAllText(cover, "cover");
    File.WriteAllText(logo, "logo");
    var browser = new Module { Folder = folder, FolderOrder = ["Assets"] };
    Check(Module.BrowsingChild(folder, "Assets") == assets);
    Check(Module.BrowsingChild(folder, "..") is null && Module.BrowsingChild(assets, "Cover.txt") is null);
    Check(browser.Items(assets).SequenceEqual([cover, logo]));
    browser.Reorder(browser.Items(assets), logo, cover, false, assets);
    Check(browser.Items(assets).SequenceEqual([logo, cover]));
    Check(browser.FolderOrder.SequenceEqual(["Assets"]));

    // A renamed folder keeps its place, and the order and icon places inside it. A name that only starts the same is another folder.
    string sketches = Path.Combine(assets, "Sketches");
    string similar = Path.Combine(folder, "Assets 2");
    var renaming = new Module
    {
        Folder = folder, FolderOrder = ["Assets", "Assets 2"],
        IconPositions = { [assets] = new(1, 2), [logo] = new(3, 4), [similar] = new(5, 6) },
    };
    renaming.OrderFor(assets, create: true).AddRange(["Logo.txt", "Cover.txt"]);
    renaming.OrderFor(sketches, create: true).Add("One.txt");
    renaming.OrderFor(similar, create: true).Add("Two.txt");
    string pictures = Path.Combine(folder, "Pictures");
    renaming.ItemRenamed(assets, pictures, folder);
    Check(renaming.FolderOrder.SequenceEqual(["Pictures", "Assets 2"]));
    Check(renaming.OrderFor(pictures).SequenceEqual(["Logo.txt", "Cover.txt"]) && renaming.OrderFor(assets).Count == 0);
    Check(renaming.OrderFor(Path.Combine(pictures, "Sketches")).SequenceEqual(["One.txt"]));
    Check(renaming.OrderFor(similar).SequenceEqual(["Two.txt"]));
    Check(renaming.IconPositions.Count == 3 && renaming.IconPositions[pictures] == new IconPosition(1, 2)
        && renaming.IconPositions[Path.Combine(pictures, "Logo.txt")] == new IconPosition(3, 4) && renaming.IconPositions.ContainsKey(similar));
    // Only the case can change too, even in an order saved by an earlier version.
    renaming.ItemRenamed(pictures, Path.Combine(folder, "pictures"), folder);
    Check(renaming.OrderFor(Path.Combine(folder, "pictures")).SequenceEqual(["Logo.txt", "Cover.txt"]) && renaming.SubfolderOrders!.Count == 3);

    // Names that differ only by case are separate files in a case-sensitive folder.
    var cased = new Module { Folder = folder, FolderOrder = ["B.txt", "a.txt"] };
    string[] casedNames = [.. new[] { "A.txt", "a.txt", "B.txt" }.Select(name => Path.Combine(folder, name))];
    Check(cased.Arrange(casedNames.Select(path => new FolderEntry(path, false, 0, null)))
        .SequenceEqual([casedNames[2], casedNames[1], casedNames[0]]));
    var origin = new Module { Shortcuts = [first, second], IconPositions = { [first] = new(1, 2) } };
    origin.RemoveShortcuts([first.ToUpperInvariant()]);
    Check(origin.Shortcuts.SequenceEqual([second]));
    var linkedOrigin = new Module { Folder = folder, Shortcuts = [first] };
    linkedOrigin.RemoveShortcuts([first]);
    Check(linkedOrigin.Shortcuts.Count == 1);

    // Folder readings: an old date stands in for a folder that hasn't changed lately.
    var now = DateTime.UtcNow;
    Directory.SetLastWriteTimeUtc(assets, now.AddMinutes(-10));
    FolderReading full = FolderReading.Read(folder, ["Assets"], [], null, now);
    Check(full.Folder == assets && full.Entries!.Select(entry => entry.Path).SequenceEqual([cover, logo]));
    Check(full.Entries![0] is { IsFolder: false, Bytes: 5 } && browser.Arrange(full.Entries, assets).SequenceEqual([logo, cover]));
    FolderReading quiet = FolderReading.Read(folder, ["Assets"], [cover], full.Stamp, now.AddSeconds(1));
    Check(quiet.Entries is null && quiet.Folder == assets && quiet.Details[cover].Bytes == 5);
    Check(FolderReading.Read(folder, [], [], full.Stamp, now.AddSeconds(1)).Entries!.Single() is { IsFolder: true, Bytes: null });
    Check(FolderReading.Read(folder, ["Assets"], [], full.Stamp, now.AddSeconds(60)).Entries is not null);
    Directory.SetLastWriteTimeUtc(assets, now.AddMinutes(-9));
    Check(FolderReading.Read(folder, ["Assets"], [], full.Stamp, now.AddSeconds(1)).Entries is not null);
    // A folder that changed moments ago is listed again, because its date may be too coarse to show a second change.
    Directory.SetLastWriteTimeUtc(assets, now);
    FolderReading fresh = FolderReading.Read(folder, ["Assets"], [], null, now);
    Check(FolderReading.Read(folder, ["Assets"], [], fresh.Stamp, now.AddSeconds(1)).Entries is not null);
    FolderReading fallback = FolderReading.Read(folder, ["Assets", "Missing"], []);
    Check(fallback.Trail.SequenceEqual(["Assets"]) && fallback.Problem is not null && fallback.Entries!.Length == 2);
    FolderReading missing = FolderReading.Read(Path.Combine(folder, "Missing"), [], []);
    Check(missing.Folder is null && missing.Entries!.Length == 0 && missing.Stamp is null);

    // The reader keeps one reading at a time, and a new trail replaces the old one.
    var deliveries = new System.Collections.Concurrent.BlockingCollection<Action>();
    void Deliver() { Check(deliveries.TryTake(out Action? next, 10_000)); next!(); }
    var shown = new List<string>();
    var finished = new List<string>();
    var reader = new FolderReader(() => folder, () => [], reading => shown.Add(string.Join("/", reading.Trail)), deliveries.Add);
    reader.Read(then: _ => finished.Add("first"));
    reader.Check();
    reader.Read(then: _ => finished.Add("second"));
    Deliver();
    Check(shown.Count == 1 && finished.Count == 0);
    Deliver();
    Check(shown.Count == 2 && finished.SequenceEqual(["first", "second"]) && deliveries.Count == 0);
    reader.Read(then: _ => finished.Add("replaced"));
    reader.Read(["Assets"], _ => finished.Add("assets"));
    Deliver();
    Deliver();
    Check(shown.SequenceEqual(["", "", "Assets"]) && finished.SequenceEqual(["first", "second", "assets"]));
    reader.Read();
    reader.Reset();
    Deliver();
    Check(shown.Count == 3);
    var searchResult = FolderSearch.Find(folder, "Logo").Single();
    Check(searchResult.Path == logo && searchResult.Trail.SequenceEqual(["Assets"]));
    Check(FolderSearch.Find(folder, "").All(result => result.Trail.Length == 0));
    using (var cancelled = new CancellationTokenSource())
    {
        cancelled.Cancel();
        try { FolderSearch.Find(folder, "Logo", cancelled.Token).ToArray(); throw new InvalidOperationException("Search ignored cancellation"); }
        catch (OperationCanceledException) { }
    }
    Check(Module.FolderForDrop([folder]) == folder);
    Check(Module.FolderForDrop([first, second]) == desktop);
    Check(File.Exists(first) && File.Exists(second));
    string outside = Directory.CreateDirectory(Path.Combine(fixture, "Outside Desktop")).FullName;
    string outsideFile = Path.Combine(outside, "Outside.txt");
    File.WriteAllText(outsideFile, "outside");
    Check(Module.FolderForDrop([outsideFile]) == outside);
    try { Module.FolderForDrop([first, outsideFile]); throw new InvalidOperationException("Mixed drop accepted"); }
    catch (ArgumentException) { }
    try { Module.FolderForDrop([Path.Combine(outside, "missing.txt")]); throw new InvalidOperationException("Missing item accepted"); }
    catch (FileNotFoundException) { }
    string newSettings = Directory.CreateDirectory(Path.Combine(fixture, "Fresh settings")).FullName;
    Check(FirstRunChoice.IsNeeded(newSettings));
    foreach (string saved in new[] { "layout.json", "island.json", "themes.json", "updates.json" })
    {
        string existing = Path.Combine(newSettings, saved);
        File.WriteAllText(existing, "{}");
        Check(!FirstRunChoice.IsNeeded(newSettings));
        File.Delete(existing);
    }
    Module firstPanel = new FirstRunChoice(folder).Modules().Single();
    Check(firstPanel.Folder == folder && firstPanel.Name == Path.GetFileName(folder));
    Check(!firstPanel.LinkOnFirstDrop && firstPanel.Theme == "Deep Ocean" && firstPanel.GradientStrength == 100);
    List<Module> chosen = new FirstRunChoice(folder, "Honey", Cards: true).Modules();
    Check(chosen.Count == 2 && chosen[1].CardOnly && chosen[1].Cards.SequenceEqual(FirstRunChoice.CardNames));
    Check(chosen.All(module => module.Theme == "Honey") && chosen[1].Top >= chosen[0].Top + chosen[0].Height);
    var pending = new Module { LinkOnFirstDrop = true };
    var pendingBackup = new LayoutBackup(1, "Windows", fixture, desktop, [pending]);
    Check(pendingBackup.Restore(fixture, desktop).Single().LinkOnFirstDrop);
    pending.SetFolder(outside);
    Check(!pending.LinkOnFirstDrop && pendingBackup.Restore(fixture, desktop).Single().Folder == outside);
    var service = new FileMoves(path => !Path.Exists(path) ? null
        : Directory.Exists(path) ? path : File.ReadAllText(path));
    Check(service.MoveInto([first, second], folder).Count == 0 && service.CanUndo);
    Guid batch = service.UndoBatch ?? throw new InvalidOperationException("Missing undo batch");
    Check(!File.Exists(first) && File.Exists(Path.Combine(folder, "One.txt")));
    File.WriteAllText(first, "collision");
    Check(service.Undo().Count == 1 && service.CanUndo && service.UndoBatch == batch);
    Check(File.ReadAllText(first) == "collision" && File.ReadAllText(second) == "two");
    File.Delete(first);
    Check(service.Undo().Count == 0 && !service.CanUndo && service.UndoBatch is null && File.ReadAllText(first) == "one");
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
    Check(!legacy.LinkOnFirstDrop && legacy.BackgroundStyle == BackgroundStyle.Solid && legacy.GradientStrength == 24 && legacy.NoteColor is null);
    restored.Transparency = 37;
    Check(ModuleTheme.All.Select(t => t.Name).Distinct().Count() == ModuleTheme.All.Count);
    foreach (string name in new[] { "Pine", "Wisteria", "Merlot", "Honey" })
    {
        var palette = ModuleTheme.Find(name)!;
        Check(palette.Style == BackgroundStyle.DiagonalGradient && palette.GradientEnd != null);
        Check(palette.Accent != palette.Color && palette.Accent != palette.Scratchpad.Paper);
        Check(Convert.FromHexString(palette.Accent[1..]).Length == 3);
    }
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
    layout.PositionLocked = true;
    string newDesktop = Path.Combine(fixture, "Other Desktop");
    var backup = new LayoutBackup(1, "Windows", fixture, desktop, [layout]);
    string file = Path.Combine(fixture, "backup.json");
    LayoutStore.Write(file, backup);
    var decoded = System.Text.Json.JsonSerializer.Deserialize<LayoutBackup>(File.ReadAllText(file))!;
    Module imported = decoded.Restore(fixture, newDesktop).Single();
    string recovery = Path.Combine(fixture, "Recovery");
    Check(LayoutRecovery.Find(recovery, fixture, newDesktop).Count == 0);
    LayoutStore.Write(Path.Combine(recovery, "Layout-Monday.json"), backup);
    LayoutStore.Write(Path.Combine(recovery, "Layout-Tuesday.json"), new LayoutBackup(1, "Windows", fixture, desktop, [layout, new Module()]));
    File.SetLastWriteTime(Path.Combine(recovery, "Layout-Monday.json"), DateTime.Now.AddDays(-1));
    // Text, a raw layout, another app's file, a Mac backup and one without its folders all get the app's own message.
    string[] unusable = ["", "hello", "null", "[]", "{}", """{"Version":1,"Platform":"macOS","Modules":[]}""",
        """{"Version":1,"Platform":"Windows","Modules":[]}""", """{"Version":"one"}"""];
    foreach (string text in unusable)
    {
        string wrong = Path.Combine(recovery, "Layout-Friday.json");
        File.WriteAllText(wrong, text);
        try { LayoutBackup.Read(wrong).Restore(fixture, desktop); Check(false); }
        catch (InvalidDataException error) { Check(error.Message == "Choose a valid Desktop Modules backup exported on Windows."); }
        Check(LayoutRecovery.Find(recovery, fixture, newDesktop).Select(found => found.Modules.Count).SequenceEqual([2, 1]));
    }
    // A recovery replaces only the theme and Island files that can't be read.
    string themeFile = Path.Combine(fixture, "fill", "themes.json"), islandFile = Path.Combine(fixture, "fill", "island.json");
    var fuller = new LayoutRecovery(DateTime.Now, [new Module()], new IslandSettings { Note = "Older note" },
        [SavedModuleTheme.Capture("Harbor", new Module())]);
    fuller.FillIn(themeFile, islandFile);
    Check(File.ReadAllText(themeFile).Contains("Harbor") && File.ReadAllText(islandFile).Contains("Older note"));
    LayoutStore.Write(islandFile, new IslandSettings { Note = "Newer note" });
    File.WriteAllText(themeFile, "[{");
    fuller.FillIn(themeFile, islandFile);
    Check(File.ReadAllText(themeFile).Contains("Harbor") && File.ReadAllText(islandFile).Contains("Newer note"));
    new LayoutRecovery(DateTime.Now, [new Module()]).FillIn(themeFile, islandFile);
    Check(File.ReadAllText(themeFile).Contains("Harbor"));
    LayoutStore.Write(Path.Combine(recovery, "Layout-Friday.json"), new LayoutBackup(1, "Windows", fixture, desktop, [layout],
        new IslandSettings { Note = "Kept" }, []));
    Check(LayoutRecovery.Find(recovery, fixture, newDesktop) is [{ Island.Note: "Kept", Themes.Count: 0 }, ..]);
    File.Delete(Path.Combine(recovery, "Layout-Friday.json"));
    string damaged = Path.Combine(fixture, "damaged", "layout.json");
    var damagedStore = new LayoutStore(damaged);
    Check(damagedStore.Load() is null);
    Directory.CreateDirectory(Path.GetDirectoryName(damaged)!);
    foreach (string text in new[] { "", "[{\"Name\":", "null", "[null]", """[{"Shortcuts":null}]""", """[{"Width":0}]""" })
    {
        File.WriteAllText(damaged, text);
        try { damagedStore.Load(); Check(false); }
        catch (InvalidDataException) { }
        damagedStore.ReplaceDamaged(LayoutRecovery.Find(recovery, fixture, newDesktop)[0].Modules);
        Check(damagedStore.Load()!.Count == 2);
        string[] kept = Directory.GetFiles(Path.GetDirectoryName(damaged)!, "Damaged layout *.json");
        Check(File.ReadAllText(kept.Single()) == text);
        File.Delete(kept[0]);
    }
    Check(imported.PositionLocked && imported.Folder == Path.Combine(newDesktop, "Projects"));
    Check(imported.Notes[0].Runs[1].Path == Path.Combine(newDesktop, "One.txt"));
    Check(imported.IconPositions.ContainsKey(Path.Combine(newDesktop, "One.txt")));
    // Backups from 0.12.1 and earlier hold modules only.
    Check(decoded.RestoreIsland(fixture, newDesktop) is null && decoded.RestoreThemes() is null);
    var preset = SavedModuleTheme.Capture("My theme", imported);
    var fullBackup = new LayoutBackup(1, "Windows", fixture, desktop, [layout],
        new IslandSettings { Theme = "Pine", City = "Toronto", Note = "Call the framer", Enabled = true, Tray = [Path.Combine(desktop, "One.txt")] },
        [preset]);
    LayoutStore.Write(file, fullBackup);
    var fullImport = System.Text.Json.JsonSerializer.Deserialize<LayoutBackup>(File.ReadAllText(file))!;
    var island = fullImport.RestoreIsland(fixture, newDesktop)!;
    Check(island.Theme == "Pine" && island.City == "Toronto" && island.Note == "Call the framer" && island.Enabled);
    Check(island.Tray.SequenceEqual([Path.Combine(newDesktop, "One.txt")]) && fullImport.Island!.Tray[0] == Path.Combine(desktop, "One.txt"));
    Check(fullImport.RestoreThemes()!.Single().Name == "My theme" && fullImport.Restore(fixture, newDesktop).Count == 1);
    var appearanceOnly = new Module { NoteWidth = 240, PositionLocked = true };
    preset.ApplyTo(appearanceOnly);
    Check(appearanceOnly.NoteColor == imported.NoteColor && appearanceOnly.BackgroundImage!.SequenceEqual(layout.BackgroundImage));
    Check(appearanceOnly.NoteWidth == 240 && appearanceOnly.PositionLocked && appearanceOnly.Notes.Count == 0);
    Check(service.MoveInto([first, second], folder, out List<string> moved).Count == 0 && moved.Count == 2);
    File.WriteAllText(first, "existing");
    var failures = service.MoveInto([Path.Combine(folder, "One.txt"), Path.Combine(folder, "Two.txt")], desktop, out moved);
    Check(failures.Count == 1 && moved.SequenceEqual([Path.Combine(folder, "Two.txt")]) && File.ReadAllText(first) == "existing");
    Check(service.Undo().Count == 0 && File.Exists(Path.Combine(folder, "Two.txt")));
    var studio = new Module { Name = "Studio", PositionLocked = true };
    var reference = new Module { Name = "Reference", Left = 420, NoteColor = "#FFEBAB" };
    var archive = new Module { Name = "Archive", Top = 340 };
    List<Module> stack = [studio, reference, archive];
    Check(ModuleStacks.Attach(stack, studio, reference) && ModuleStacks.Attach(stack, reference, archive));
    Check(!ModuleStacks.Attach(stack, archive, reference));
    Check(archive.Stack?.Selected == true && archive.Stack.Locked && archive.Stack.Height == studio.Height + ModuleStacks.TabHeight);
    Check(ModuleStacks.Adjacent(stack, archive, 1) == studio && ModuleStacks.Select(stack, reference));
    Check(ModuleStacks.Move(stack, archive, 0) && !ModuleStacks.Move(stack, studio, 3));
    var storedStack = System.Text.Json.JsonSerializer.Deserialize<LayoutBackup>(
        System.Text.Json.JsonSerializer.Serialize(new LayoutBackup(1, "Windows", fixture, desktop, stack)))!;
    List<Module> reopenedStack = storedStack.Restore(fixture, newDesktop);
    ModuleStacks.Normalize(reopenedStack);
    Check(ModuleStacks.Members(reopenedStack, archive.Stack!.Id).Select(m => m.Id).SequenceEqual([archive.Id, studio.Id, reference.Id]));
    Check(reopenedStack.Single(module => module.Stack?.Selected == true).Id == reference.Id);
    Check(ModuleStacks.Detach(reopenedStack, reopenedStack[1]) && reopenedStack[1].Left == reference.Left);
    Check(reopenedStack[1].NoteColor == reference.NoteColor && ModuleStacks.Detach(reopenedStack, reopenedStack[2]));
    Check(reopenedStack.All(module => module.Stack is null) && reopenedStack[0].Height == studio.Height);
    Console.WriteLine("Passed layout, checklist and link persistence, file ordering, and move/undo conflict checks.");
}
finally { Directory.Delete(fixture, true); }

static void Check(bool condition)
{
    if (!condition) throw new InvalidOperationException("Desktop Modules regression check failed.");
}
