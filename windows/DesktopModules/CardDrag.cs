using System;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using DesktopModules.Core;

namespace DesktopModules.Windows;

internal static class CardDrag
{
    private const string Format = "DesktopModules.Windows.Card";
    // Accept only a known card name, never file paths or executable content.
    internal static string? Read(IDataObject data) =>
        data.GetDataPresent(Format, false) && data.GetData(Format, false) is string name && ModuleCards.Available.Contains(name)
            ? name : null;

    internal static void Attach(TextBlock grip, string card)
    {
        Point? start = null;
        grip.Cursor = Cursors.SizeAll;
        grip.ToolTip = $"Drag to a desktop module to copy {card}";
        AutomationProperties.SetHelpText(grip, $"Drag to a desktop module to copy {card}");
        grip.PreviewMouseLeftButtonDown += (_, e) => { start = e.GetPosition(grip); };
        grip.PreviewMouseLeftButtonUp += (_, _) => { start = null; };
        grip.MouseLeave += (_, e) => { if (e.LeftButton != MouseButtonState.Pressed) start = null; };
        grip.PreviewMouseMove += (_, e) =>
        {
            if (start is not Point origin || e.LeftButton != MouseButtonState.Pressed) { start = null; return; }
            Point now = e.GetPosition(grip);
            if (Math.Abs(now.X - origin.X) <= SystemParameters.MinimumHorizontalDragDistance &&
                Math.Abs(now.Y - origin.Y) <= SystemParameters.MinimumVerticalDragDistance) return;
            start = null;
            var data = new DataObject(Format, card);
            DragDrop.DoDragDrop(grip, data, DragDropEffects.Copy);
        };
    }
}
