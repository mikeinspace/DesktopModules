using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32.SafeHandles;

namespace DesktopModules.Windows;

internal static class WindowsShell
{
    internal static bool DesktopHasFocus()
    {
        IntPtr window = GetForegroundWindow();
        if (window == GetShellWindow()) return true;
        var name = new StringBuilder(64);
        GetClassName(window, name, name.Capacity);
        return name.ToString() is "Progman" or "WorkerW";
    }

    internal static void SendBehindApps(Window window, bool restore)
    {
        IntPtr handle = new WindowInteropHelper(window).Handle;
        if (handle == IntPtr.Zero) return;
        if (restore && IsIconic(handle)) ShowWindow(handle, 4); // SW_SHOWNOACTIVATE
        if (!IsIconic(handle)) SetWindowPos(handle, new IntPtr(1), 0, 0, 0, 0, 0x0013);
    }

    internal static string? Identity(string path)
    {
        using var handle = CreateFile(path, 0, 7, IntPtr.Zero, 3, 0x02200000, IntPtr.Zero);
        if (handle.IsInvalid || !GetFileInformationByHandle(handle, out var info)) return null;
        return $"{info.Volume:X8}:{info.IndexHigh:X8}{info.IndexLow:X8}:{info.Creation.High:X8}{info.Creation.Low:X8}";
    }

    internal static void Open(string path) =>
        Process.Start(new ProcessStartInfo(path) { UseShellExecute = true });

    internal static void Reveal(string path)
    {
        var target = new ProcessStartInfo("explorer.exe") { UseShellExecute = false };
        target.ArgumentList.Add("/select," + path);
        Process.Start(target);
    }

    internal static void Recycle(string path)
    {
        var operation = new ShellFileOperation
        {
            Operation = 3, // FO_DELETE
            From = path + "\0\0",
            Flags = 0x0040 | 0x0400 | 0x4000 // FOF_ALLOWUNDO | FOF_NOERRORUI | FOF_WANTNUKEWARNING
        };
        int result = SHFileOperation(ref operation);
        if (result != 0) throw new IOException("Windows couldn’t move the item to the Recycle Bin.");
        if (operation.Aborted) throw new OperationCanceledException();
    }

    internal static ImageSource? Thumbnail(string path, int pixels, bool iconOnly = false)
    {
        Guid id = typeof(IShellItemImageFactory).GUID;
        if (SHCreateItemFromParsingName(path, IntPtr.Zero, ref id, out var factory) != 0 || factory is null)
            return null;
        IntPtr bitmap = IntPtr.Zero;
        try
        {
            if (factory.GetImage(new ImageSize { Width = pixels, Height = pixels }, iconOnly ? 4u : 0u, out bitmap) != 0
                || bitmap == IntPtr.Zero) return null;
            var image = Imaging.CreateBitmapSourceFromHBitmap(bitmap, IntPtr.Zero, Int32Rect.Empty,
                BitmapSizeOptions.FromEmptyOptions());
            image.Freeze();
            return image;
        }
        catch (COMException) { return null; }
        finally
        {
            if (bitmap != IntPtr.Zero) DeleteObject(bitmap);
            Marshal.ReleaseComObject(factory);
        }
    }

    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] private static extern IntPtr GetShellWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr window, StringBuilder name, int capacity);
    [DllImport("user32.dll")] private static extern bool IsIconic(IntPtr handle);
    [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr handle, int command);
    [DllImport("user32.dll")] private static extern bool SetWindowPos(IntPtr handle, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern SafeFileHandle CreateFile(string name, uint access, uint sharing, IntPtr security, uint creation, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetFileInformationByHandle(SafeFileHandle file, out FileInformation information);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SHCreateItemFromParsingName(string path, IntPtr context, ref Guid id, out IShellItemImageFactory? factory);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SHFileOperation(ref ShellFileOperation operation);
    [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr bitmap);

    [StructLayout(LayoutKind.Sequential)]
    private struct ImageSize { public int Width, Height; }

    [StructLayout(LayoutKind.Sequential)]
    private struct FileTime { public uint Low, High; }

    [StructLayout(LayoutKind.Sequential)]
    private struct FileInformation
    {
        public uint Attributes;
        public FileTime Creation, Access, Write;
        public uint Volume, SizeHigh, SizeLow, LinkCount, IndexHigh, IndexLow;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct ShellFileOperation
    {
        public IntPtr Owner;
        public uint Operation;
        public string From;
        public string? To;
        public ushort Flags;
        [MarshalAs(UnmanagedType.Bool)] public bool Aborted;
        public IntPtr Mapping;
        public string? Progress;
    }

    [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IShellItemImageFactory
    {
        [PreserveSig] int GetImage(ImageSize size, uint flags, out IntPtr bitmap);
    }
}
