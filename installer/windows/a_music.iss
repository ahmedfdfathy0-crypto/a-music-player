; Inno Setup script for A Music Player (Windows x64 setup EXE).
; Built in CI: ISCC.exe /DAppVersion=3.2.1 installer\windows\a_music.iss

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{9F3B6F1E-4C2A-4B8E-9D7A-2E5C8A1B0F34}
AppName=A Music Player
AppVersion={#AppVersion}
AppVerName=A Music Player {#AppVersion}
AppPublisher=A Music Player
DefaultDirName={localappdata}\A Music Player
DisableProgramGroupPage=yes
; Per-user install: no administrator rights, no UAC prompt.
PrivilegesRequired=lowest
OutputDir=..\..\dist
OutputBaseFilename=A-Music-{#AppVersion}-windows-x64-setup
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\a_music_player.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\A Music Player"; Filename: "{app}\a_music_player.exe"
Name: "{autodesktop}\A Music Player"; Filename: "{app}\a_music_player.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\a_music_player.exe"; Description: "{cm:LaunchProgram,A Music Player}"; Flags: nowait postinstall skipifsilent
