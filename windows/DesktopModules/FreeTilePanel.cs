using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;

namespace DesktopModules.Windows;

internal sealed class FreeTilePanel : Panel
{
    private readonly List<Rect> _frames = [];

    protected override Size MeasureOverride(Size available)
    {
        double width = double.IsInfinity(available.Width) ? ItemsControl.GetItemsOwner(this)?.ActualWidth ?? 250 : available.Width;
        width = Math.Max(8, width);
        foreach (UIElement child in InternalChildren)
            child.Measure(new Size(width, double.PositiveInfinity));
        _frames.Clear();
        if (InternalChildren.Count == 0) return new Size(width, 0);

        double cellWidth = InternalChildren.Cast<UIElement>().Max(child => child.DesiredSize.Width) + 4;
        double cellHeight = InternalChildren.Cast<UIElement>().Max(child => child.DesiredSize.Height) + 4;
        int columns = Math.Max(1, (int)((width - 4) / cellWidth));
        foreach (UIElement child in InternalChildren)
        {
            double x = Canvas.GetLeft(child), y = Canvas.GetTop(child);
            if (!double.IsFinite(x) || !double.IsFinite(y)) { _frames.Add(Rect.Empty); continue; }
            double maxX = Math.Max(4, width - child.DesiredSize.Width - 4);
            _frames.Add(new Rect(new Point(Math.Clamp(x, 4, maxX), Math.Max(4, y)), child.DesiredSize));
        }

        Rect[] placed = _frames.Where(rect => !rect.IsEmpty).ToArray();
        int slot = 0;
        for (int i = 0; i < _frames.Count; i++)
        {
            if (!_frames[i].IsEmpty) continue;
            Rect frame;
            do
            {
                frame = new Rect(new Point(4 + (slot % columns) * cellWidth, 4 + (slot / columns) * cellHeight),
                    InternalChildren[i].DesiredSize);
                slot++;
            } while (placed.Any(rect => rect.IntersectsWith(frame)));
            _frames[i] = frame;
        }
        return new Size(width, _frames.Max(frame => frame.Bottom) + 4);
    }

    protected override Size ArrangeOverride(Size available)
    {
        for (int index = 0; index < InternalChildren.Count; index++)
            InternalChildren[index].Arrange(_frames[index]);
        return available;
    }
}
