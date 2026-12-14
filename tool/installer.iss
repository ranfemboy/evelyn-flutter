[Setup]
AppName=EVELYN
AppVersion=1.0.0
AppPublisher=EVELYN
DefaultDirName={autopf}\EVELYN
DefaultGroupName=EVELYN
UninstallDisplayName=EVELYN
OutputBaseFilename=Evelyn_Setup
OutputDir=..\installer
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=yes
SetupIconFile=..\windows\runner\resources\app_icon.ico
WizardStyle=modern

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\EVELYN"; Filename: "{app}\evelyn.exe"
Name: "{autodesktop}\EVELYN"; Filename: "{app}\evelyn.exe"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "Add shortcut to Desktop"; GroupDescription: "Shortcuts:"

[Run]
Filename: "{app}\evelyn.exe"; Description: "Launch EVELYN"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{app}\data"
