
#define name "zoverlay"
#define version "0.0.2"
#define res "res"
#define comptime_res "comptime_res"

[Setup]
AppName={#name}
AppVersion={#version}
WizardStyle=modern
DefaultDirName={autopf}\{#name}
DefaultGroupName={#name}
SetupIconFile="{#comptime_res}/tach.ico"
UninstallDisplayIcon={app}\{#name}.exe
Compression=lzma2
SolidCompression=yes
OutputBaseFilename={#name}-installer
OutputDir="zig-out\release\"
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[CustomMessages]
CreateDesktopIcon=Create a desktop icon
CreateStartMenuIcon=Create a start menu icon

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "startmenuicon"; Description: "{cm:CreateStartMenuIcon}"; GroupDescription: "{cm:AdditionalIcons}";

[Files]
Source: "zig-out\release\{#name}.exe"; DestDir: "{app}"
Source: "{#res}\*"; DestDir: "{app}\{#res}";
Source: "{#comptime_res}\{#name}.ini"; DestDir: "{localappdata}\{#name}"

[Icons]
Name: "{group}\{#name}"; Filename: "{app}\{#name}.exe"; Tasks: startmenuicon
Name: "{group}\Uninstall {#name} "; Filename: "{uninstallexe}"; Tasks: startmenuicon
Name: "{userdesktop}\{#name}"; Filename: "{app}\{#name}.exe"; Tasks: desktopicon
