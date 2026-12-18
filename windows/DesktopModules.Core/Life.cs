namespace DesktopModules.Core;

public static class Life
{
    public static bool[] Step(bool[] cells, int width)
    {
        if (width < 1 || cells.Length % width != 0) throw new ArgumentException(nameof(width));
        var result = new bool[cells.Length];
        for (int i = 0; i < cells.Length; i++)
        {
            int count = 0;
            for (int y = i / width - 1; y <= i / width + 1; y++)
            for (int x = i % width - 1; x <= i % width + 1; x++)
            {
                if (x < 0 || x >= width || y < 0 || y >= cells.Length / width) continue;
                int j = y * width + x;
                if (j != i && cells[j]) count++;
            }
            result[i] = count == 3 || cells[i] && count == 2;
        }
        return result;
    }
}
