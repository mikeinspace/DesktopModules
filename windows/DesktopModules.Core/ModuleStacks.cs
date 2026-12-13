namespace DesktopModules.Core;

public sealed record ModuleStackMembership(Guid Id, int Order, bool Selected, double Left, double Top,
    double Width, double Height, bool Locked)
{
    public bool HasValidFrame() => double.IsFinite(Left) && double.IsFinite(Top) &&
        double.IsFinite(Width) && double.IsFinite(Height) && Width > 0 && Height > 0;
}

public static class ModuleStacks
{
    public const double TabHeight = 40;
    public static Module[] Members(IEnumerable<Module> modules, Guid id) =>
        modules.Where(module => module.Stack?.Id == id).OrderBy(module => module.Stack!.Order).ToArray();

    public static void Normalize(List<Module> modules)
    {
        foreach (Guid id in modules.Where(module => module.Stack is not null).Select(module => module.Stack!.Id).Distinct().ToArray())
        {
            Module[] group = Members(modules, id);
            if (group.Length == 1)
            {
                var member = group[0];
                var placement = member.Stack!;
                member.Left = placement.Left;
                member.Top = placement.Top + TabHeight;
                member.Width = placement.Width;
                member.Height = Math.Max(172, placement.Height - TabHeight);
                member.Stack = null;
                continue;
            }
            Module selected = group.FirstOrDefault(member => member.Stack!.Selected) ?? group[0];
            ModuleStackMembership canonical = selected.Stack!;
            for (int index = 0; index < group.Length; index++)
                group[index].Stack = canonical with { Order = index, Selected = group[index] == selected };
        }
    }

    public static bool Attach(List<Module> modules, Module host, Module guest)
    {
        if (host == guest || guest.Stack is not null || !modules.Contains(host) || !modules.Contains(guest)) return false;
        var stack = host.Stack ?? new ModuleStackMembership(Guid.NewGuid(), 0, true,
            host.Left, host.Top - TabHeight, host.Width, host.Height + TabHeight, host.PositionLocked);
        host.Stack = stack;
        Module[] group = Members(modules, stack.Id);
        foreach (Module member in group) member.Stack = member.Stack! with { Selected = false };
        guest.Stack = stack with { Order = group.Length, Selected = true };
        return true;
    }

    public static bool Move(List<Module> modules, Module module, int destination)
    {
        if (module.Stack is not { } stack) return false;
        var group = Members(modules, stack.Id).ToList();
        int source = group.IndexOf(module);
        if (source < 0 || destination < 0 || destination >= group.Count || source == destination) return false;
        group.RemoveAt(source);
        group.Insert(destination, module);
        for (int i = 0; i < group.Count; i++) group[i].Stack = group[i].Stack! with { Order = i };
        return true;
    }

    public static bool Select(List<Module> modules, Module module)
    {
        if (module.Stack is not { Selected: false } stack || !modules.Contains(module)) return false;
        foreach (Module member in Members(modules, stack.Id))
            member.Stack = member.Stack! with { Selected = member == module };
        return true;
    }

    public static bool Detach(List<Module> modules, Module module)
    {
        if (module.Stack is not { } stack || !modules.Contains(module)) return false;
        module.Stack = null;
        if (Math.Abs(module.Left - stack.Left) < 24 && Math.Abs(module.Top - (stack.Top + TabHeight)) < 24)
        {
            module.Left += 32;
            module.Top += 32;
        }
        Normalize(modules);
        return true;
    }

    public static Module? Adjacent(List<Module> modules, Module module, int offset)
    {
        if (module.Stack is not { } stack) return null;
        Module[] group = Members(modules, stack.Id);
        int index = Array.IndexOf(group, module);
        return index >= 0 && group.Length > 1 ? group[(index + offset + group.Length) % group.Length] : null;
    }
}
