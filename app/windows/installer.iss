; Inno Setup script for the Windows installer.
; Build the app first: flutter build windows --release
#define AppName "Burj Project Manager"
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{6C1E2C59-6B6E-4B53-9E58-2F1E0C9A7B21}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Burj Sydney
DefaultDirName={autopf}\BurjProjectManager
DefaultGroupName={#AppName}
OutputDir=..\build\installer
OutputBaseFilename=BurjProjectManager-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
ArchitecturesAllowed=x64compatible
UninstallDisplayIcon={app}\burj_pm.exe
SetupIconFile=runner\resources\app_icon.ico
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\burj_pm.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\burj_pm.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\burj_pm.exe"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
