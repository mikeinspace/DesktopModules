[Setup]
AppId=DesktopModules
AppName=Desktop Modules
AppVersion={#AppVersion}
DefaultDirName={localappdata}\Programs\Desktop Modules
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
DisableDirPage=auto
WizardStyle=modern
UninstallDisplayIcon={app}\DesktopModules.exe
SetupIconFile=DesktopModules\DesktopModules.ico
OutputDir=..\dist\setup
OutputBaseFilename=Desktop-Modules-{#Runtime}-Setup
Compression=lzma2/fast
SolidCompression=yes
#if Runtime == "win-arm64"
ArchitecturesAllowed=arm64
#else
ArchitecturesAllowed=x64compatible
#endif

[Files]
Source: "..\dist\{#Runtime}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\Desktop Modules"; Filename: "{app}\DesktopModules.exe"

[Registry]
; The app adds this value when Open at Sign-In is on. Setup only removes it on uninstall.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "Desktop Modules"; Flags: dontcreatekey uninsdeletevalue

[Run]
Filename: "{app}\DesktopModules.exe"; Description: "Launch Desktop Modules"; Flags: nowait postinstall skipifsilent
