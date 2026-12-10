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
#ifdef IncludeShoes
  #ifndef ShoesSourceDir
    #define ShoesSourceDir SourceDir + "\service\core\shoes"
  #endif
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
#ifdef RequireSignedUninstaller
SignedUninstaller=yes
SignedUninstallerDir={#SignedUninstallerCache}
#endif

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Excludes: "\service\*"; Flags: ignoreversion recursesubdirs createallsubdirs
#ifndef SkipVpnService
Source: "{#SourceDir}\service\fetu-service.exe"; DestDir: "{tmp}\fetu-service"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#SourceDir}\service\core\sing-box.exe"; DestDir: "{tmp}\fetu-service\core"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#SourceDir}\service\core\libcronet.dll"; DestDir: "{tmp}\fetu-service\core"; Flags: deleteafterinstall; Check: IsAdminInstallMode
#ifdef IncludeShoes
Source: "{#ShoesSourceDir}\shoes.exe"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\wintun.dll"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\Wintun-LICENSE.txt"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\LICENSE"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\THIRD_PARTY_NOTICES.md"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\SOURCE.txt"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\0001-stdin.patch"; DestDir: "{tmp}\fetu-service\core\shoes"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\MPL-2.0.txt"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\dependencies.txt"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\gotatun-CLOUDFLARE.txt"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\musl-1.2.5.txt"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\rust-1.100.0-COPYRIGHT-library.html"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\rust-1.100.0-compiler-builtins.txt"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#ShoesSourceDir}\licenses\rust-1.100.0-sysroot-supplement.txt"; DestDir: "{tmp}\fetu-service\core\shoes\licenses"; Flags: deleteafterinstall; Check: IsAdminInstallMode
#endif
Source: "..\..\tools\install_service_windows.ps1"; DestDir: "{tmp}\fetu-service"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "..\..\tools\uninstall_service_windows.ps1"; DestDir: "{tmp}\fetu-service"; Flags: deleteafterinstall; Check: IsAdminInstallMode
#endif

[CustomMessages]
english.VpnReaderHeading=VPN service access
russian.VpnReaderHeading=Доступ к службе VPN
english.VpnReaderSubtitle=Choose which Windows account will use Fetu.
russian.VpnReaderSubtitle=Выберите учётную запись Windows, которая будет пользоваться Fetu.
english.VpnReaderDetails=Leave the field blank to use the account running Setup. If you entered a different administrator account at the Windows prompt, enter your usual account as COMPUTER\username or DOMAIN\username.
russian.VpnReaderDetails=Оставьте поле пустым, чтобы выбрать учётную запись установщика. Если при запросе Windows вы ввели данные другого администратора, укажите свою обычную учётную запись в виде КОМПЬЮТЕР\пользователь или ДОМЕН\пользователь.
english.VpnReaderAccount=Windows account (optional)
russian.VpnReaderAccount=Учётная запись Windows (необязательно)
english.VpnReaderInvalid=Enter a valid Windows account name without quotation marks.
russian.VpnReaderInvalid=Укажите допустимое имя учётной записи Windows без кавычек.
english.NoVpnService=The VPN service is available when Fetu is installed for all users. In this installation mode Windows may ask for administrator rights to connect.
russian.NoVpnService=Служба VPN доступна при установке Fetu для всех пользователей. В этом режиме Windows может запросить права администратора при подключении.
english.ServiceInstallFailed=The VPN service could not be installed. Check the Windows event log and run the Fetu installer again as administrator.
russian.ServiceInstallFailed=Не удалось установить службу VPN. Проверьте журнал событий Windows и повторите установку Fetu от имени администратора.
english.ServiceUninstallFailed=The VPN service could not be removed. Check the Windows event log.
russian.ServiceUninstallFailed=Не удалось удалить службу VPN. Проверьте журнал событий Windows.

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
Filename: "{app}\fetu.exe"; Description: "{cm:LaunchProgram,Fetu}"; Flags: nowait postinstall skipifsilent runasoriginaluser

#ifndef SkipVpnService
[Code]
var
  VpnReaderPage: TInputQueryWizardPage;

procedure InitializeWizard;
begin
  if IsAdminInstallMode then
  begin
    VpnReaderPage := CreateInputQueryPage(wpSelectDir, CustomMessage('VpnReaderHeading'),
      CustomMessage('VpnReaderSubtitle'), CustomMessage('VpnReaderDetails'));
    VpnReaderPage.Add(CustomMessage('VpnReaderAccount'), False);
  end;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  Account: String;
begin
  Result := True;
  if Assigned(VpnReaderPage) and (CurPageID = VpnReaderPage.ID) then
  begin
    Account := Trim(VpnReaderPage.Values[0]);
    if (Pos('"', Account) <> 0) or (Length(Account) > 256) then
    begin
      SuppressibleMsgBox(CustomMessage('VpnReaderInvalid'), mbError, MB_OK, IDOK);
      Result := False;
    end;
  end;
end;
function ServicePowerShell(): String;
begin
  Result := ExpandConstant('{sysnative}\WindowsPowerShell\v1.0\powershell.exe');
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ScriptPath, SourcePath, Options, Account: String;
  ExitCode: Integer;
begin
  if CurStep <> ssPostInstall then
    Exit;
  if not IsAdminInstallMode then
  begin
    if not WizardSilent then
      SuppressibleMsgBox(CustomMessage('NoVpnService'), mbInformation, MB_OK, IDOK);
    Exit;
  end;
  SourcePath := ExpandConstant('{tmp}\fetu-service');
  ScriptPath := SourcePath + '\install_service_windows.ps1';
  Options := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ScriptPath +
    '" -Source "' + SourcePath + '" -FromInnoSetup';
  if Assigned(VpnReaderPage) and not WizardSilent then
  begin
    Account := Trim(VpnReaderPage.Values[0]);
    if Account <> '' then
      Options := Options + ' -User "' + Account + '"';
  end;
  if not ExecAndLogOutput(ServicePowerShell(), Options, SourcePath, SW_HIDE,
    ewWaitUntilTerminated, ExitCode, nil) or (ExitCode <> 0) then
    RaiseException(CustomMessage('ServiceInstallFailed'));
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  ScriptPath: String;
  ExitCode: Integer;
begin
  if (CurUninstallStep <> usUninstall) or not IsAdminInstallMode then
    Exit;
  ScriptPath := ExpandConstant('{commonpf64}\FetuVpnService\uninstall_service_windows.ps1');
  if FileExists(ScriptPath) then
    if not Exec(ServicePowerShell(), '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
      ScriptPath + '"', '', SW_HIDE, ewWaitUntilTerminated, ExitCode) or (ExitCode <> 0) then
      RaiseException(CustomMessage('ServiceUninstallFailed'));
end;

#endif
