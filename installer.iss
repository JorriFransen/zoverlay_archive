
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
OutputDir="zig-out\bin"
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "zig-out/bin/zoverlay.exe"; DestDir: "{app}"
Source: "res/zoverlay.ini"; DestDir: "{app}"; Permissions: users-modify

[Icons]
Name: "{autoprograms}\zoverlay"; Filename: "{app}\zoverlay.exe"
Name: "{autodesktop}\zoverlay"; Filename: "{app}\zoverlay.exe"
