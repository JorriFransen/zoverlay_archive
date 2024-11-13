
[Setup]
AppName=zoverlay
AppVersion=0.0.2
WizardStyle=modern
DefaultDirName={autopf}\zoverlay
DefaultGroupName=zoverlay
SetupIconFile=res/tach.ico
UninstallDisplayIcon={app}\zoverlay.exe
Compression=lzma2
SolidCompression=yes
OutputBaseFilename=zoverlay-installer
OutputDir="zig-out\release\"
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "zig-out\release\zoverlay.exe"; DestDir: "{app}"

[Icons]
Name: "{autoprograms}\zoverlay"; Filename: "{app}\zoverlay.exe"
Name: "{autodesktop}\zoverlay"; Filename: "{app}\zoverlay.exe"
