; Скрипт сборки установщика Fetu для Windows (Inno Setup 6).
; Передавайте из CI: /DAppVersion=1.0.1 /DOutputBase=Fetu-v1.0.1-windows-x64-setup

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef OutputBase
  #define OutputBase "Fetu-windows-x64-setup"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\release-assets"
#endif

[Setup]
AppId={{D9C3B4E2-8A17-4F29-B562-73D1E4F9A012}
AppName=Fetu
AppVersion={#AppVersion}
AppVerName=Fetu {#AppVersion}
AppPublisher=Fetu
AppPublisherURL=https://github.com/0xccbox/fetu
AppSupportURL=https://github.com/0xccbox/fetu/releases
DefaultDirName={autopf}\Fetu
DefaultGroupName=Fetu
DisableProgramGroupPage=yes
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBase}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\fetu.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes
CloseApplicationsFilter=*.exe,*.dll
RestartApplications=no

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

; Ссылки fetu://… (кнопка "Открыть в Fetu" на сайте) открывают установленное приложение.
[Registry]
Root: HKA; Subkey: "Software\Classes\fetu"; ValueType: string; ValueName: ""; ValueData: "URL:Fetu"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\fetu"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\fetu\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\fetu.exe"" ""%1"""

[Icons]
Name: "{group}\Fetu"; Filename: "{app}\fetu.exe"
Name: "{group}\{cm:UninstallProgram,Fetu}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Fetu"; Filename: "{app}\fetu.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\fetu.exe"; Description: "{cm:LaunchProgram,Fetu}"; Flags: nowait postinstall skipifsilent
