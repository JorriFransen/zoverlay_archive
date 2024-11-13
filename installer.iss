
#define AppName "zoverlay"
#define AppVersion "0.0.2"

[Setup]
AppName={#AppName}
AppVersion={#AppVersion}
WizardStyle=modern
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
SetupIconFile=res/tach.ico
UninstallDisplayIcon={app}\{#AppName}.exe
Compression=lzma2
SolidCompression=yes
OutputBaseFilename={#AppName}-installer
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
Source: "zig-out\release\{#AppName}.exe"; DestDir: "{app}"
Source: "res\{#AppName}.ini"; DestDir: "{localappdata}\{#AppName}"

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppName}.exe"; Tasks: startmenuicon
Name: "{group}\Uninstall {#AppName} "; Filename: "{uninstallexe}"; Tasks: startmenuicon
Name: "{userdesktop}\{#AppName}"; Filename: "{app}\{#AppName}.exe"; Tasks: desktopicon
