using System.Text.Json;

namespace DesktopModules.Core;

public sealed record PreviewUpdate(Version Version, Uri ReleasePage)
{
    private static Version? ParseVersion(string text)
    {
        var parts = text.Split('.');
        if (parts.Length != 3 || parts.Any(part => part.Length == 0 || !part.All(c => c is >= '0' and <= '9'))) return null;
        return System.Version.TryParse(text, out var version) && version.ToString(3) == text &&
            version.Major <= 999999 && version.Minor <= 999999 && version.Build <= 999999 ? version : null;
    }

    /// <summary>At most once a day. A last check in the future was saved while the clock was wrong, so it doesn't count.</summary>
    public static bool IsDue(DateTimeOffset last, DateTimeOffset now) => now < last || now - last >= TimeSpan.FromDays(1);

    public static PreviewUpdate? Newest(string json, Version installed, string architecture)
    {
        if (architecture is not ("x64" or "arm64")) return null;
        using var doc = JsonDocument.Parse(json);
        PreviewUpdate? best = null;
        foreach (var item in doc.RootElement.EnumerateArray())
        {
            if (item.GetProperty("draft").GetBoolean() || !item.GetProperty("prerelease").GetBoolean()) continue;
            string? tag = item.GetProperty("tag_name").GetString();
            if (tag is null || !tag.StartsWith("preview-", StringComparison.Ordinal)) continue;
            var pieces = tag["preview-".Length..].Split("-win-");
            if (pieces.Length != 2 || ParseVersion(pieces[0]) is null || ParseVersion(pieces[1]) is not Version version ||
                version <= installed || (best is not null && best.Version >= version)) continue;
            if (!item.GetProperty("assets").EnumerateArray().Any(asset =>
                asset.GetProperty("name").GetString() == $"Desktop-Modules-win-{architecture}-Setup.exe" &&
                asset.GetProperty("state").GetString() == "uploaded" && asset.GetProperty("size").GetInt64() > 0)) continue;
            // Ignore server-provided URLs; the strictly validated tag is added to the official repo only.
            best = new(version, new Uri($"https://github.com/mikeinspace/DesktopModules/releases/tag/{tag}"));
        }
        return best;
    }
}
