namespace DesktopModules.Core;

public static class ModuleCards
{
    public static IReadOnlyList<string> Available { get; } = Array.AsReadOnly<string>(
        ["World Clock", "Calculator", "Notepad", "Battery", "System Monitor", "Game of Life"]);

    public static List<string> Normalize(IEnumerable<string>? cards) =>
        (cards ?? []).Where(name => Available.Contains(name)).Distinct(StringComparer.Ordinal).ToList();

    public static bool Add(Module module, string card)
    {
        module.Cards = Normalize(module.Cards);
        if (!Available.Contains(card) || module.Cards.Contains(card)) return false;
        module.Cards.Add(card);
        module.ShowsCards = true;
        return true;
    }

    public static bool Move(Module module, string card, int offset)
    {
        int index = module.Cards.IndexOf(card);
        int target = index + offset;
        if (index < 0 || target < 0 || target >= module.Cards.Count) return false;
        (module.Cards[index], module.Cards[target]) = (module.Cards[target], module.Cards[index]);
        return true;
    }
}
