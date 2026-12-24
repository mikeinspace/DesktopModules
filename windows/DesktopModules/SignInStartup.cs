using System;
using System.IO;
using System.Security;
using Microsoft.Win32;

namespace DesktopModules.Windows;

/// <summary>Opens the app at sign-in through the current user's Run key, which needs no administrator rights.</summary>
internal sealed class SignInStartup(string root = @"Software\Microsoft\Windows\CurrentVersion")
{
    // Installer.iss removes this value on uninstall, so keep the names the same.
    private const string Name = "Desktop Modules";
    private readonly string _run = root + @"\Run";
    private readonly string _approved = root + @"\Explorer\StartupApproved\Run";
    private static string Command => $"\"{Environment.ProcessPath}\"";

    /// <summary>Whether this copy of the app opens at sign-in. Another copy's entry doesn't count.</summary>
    internal bool Enabled => string.Equals(Read(_run) as string, Command, StringComparison.OrdinalIgnoreCase) && !Blocked;

    /// <summary>Windows Settings and Task Manager switch an entry off here, with an odd first byte.</summary>
    internal bool Blocked => Read(_approved) is byte[] { Length: > 0 } state && (state[0] & 1) == 1;

    internal void Set(bool enabled)
    {
        try
        {
            using var key = Registry.CurrentUser.CreateSubKey(_run);
            if (enabled) key.SetValue(Name, Command);
            else key.DeleteValue(Name, false);
        }
        catch (SecurityException error) { throw new UnauthorizedAccessException(error.Message, error); }
    }

    private static object? Read(string path)
    {
        try
        {
            using var key = Registry.CurrentUser.OpenSubKey(path);
            return key?.GetValue(Name);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or SecurityException) { return null; }
    }

    /// <summary>Uses a throwaway key, so the test never changes a real sign-in setting.</summary>
    internal static void Test()
    {
        string root = $@"Software\Desktop Modules Test {Guid.NewGuid()}";
        try
        {
            var startup = new SignInStartup(root);
            Check(!startup.Enabled);
            startup.Set(true);
            Check(startup.Enabled);
            using (var approved = Registry.CurrentUser.CreateSubKey(startup._approved))
            {
                approved.SetValue(Name, new byte[] { 3, 0, 0, 0 });
                Check(startup.Blocked && !startup.Enabled);
                approved.SetValue(Name, new byte[] { 2, 0, 0, 0 });
                Check(startup.Enabled);
            }
            using (var run = Registry.CurrentUser.CreateSubKey(startup._run)) run.SetValue(Name, "\"C:\\Other\\DesktopModules.exe\"");
            Check(!startup.Enabled);
            startup.Set(false);
            startup.Set(false);
            Check(Read(startup._run) is null);
        }
        finally { Registry.CurrentUser.DeleteSubKeyTree(root, false); }

        static void Check(bool condition)
        {
            if (!condition) throw new InvalidOperationException("Sign-in setting check failed.");
        }
    }
}
