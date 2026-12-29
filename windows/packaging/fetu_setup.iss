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
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=no
AlwaysShowDirOnReadyPage=yes
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBase}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\fetu.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern dark windows11 hidebevels
WizardBackColor=#0B0E14
WizardImageBackColor=#0B0E14
; В Inno Setup 6 стартовая страница скрыта по умолчанию — без неё не видно левую панель.
DisableWelcomePage=no
; Изображения мастера: левая панель 202×386 / 430×824, верхний значок 55×55 / 110×110,
; мягкий тёмно-изумрудный фон для всех страниц мастера.
; Перерисовка: tools/render_installer_art.ps1
WizardImageFile=art\wizard-left-100.png,art\wizard-left-200.png
WizardSmallImageFile=art\wizard-small-100.png,art\wizard-small-200.png
WizardBackImageFile=art\wizard-back-100.png,art\wizard-back-200.png
WizardBackImageOpacity=235
VersionInfoDescription=Fetu VPN
VersionInfoProductName=Fetu
VersionInfoCompany=Fetu
VersionInfoVersion={#AppVersion}
VersionInfoTextVersion={#AppVersion}
VersionInfoProductVersion={#AppVersion}
VersionInfoProductTextVersion={#AppVersion}
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog
UsePreviousPrivileges=no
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

[Messages]
english.PrivilegesRequiredOverrideText1=We recommend "Install for all users": it installs the Fetu VPN system service, enables Kill Switch (blocks traffic if VPN fails), and avoids repeated administrator prompts.%n%nIn "Install for me only" mode, the system service and Kill Switch do NOT work.
english.PrivilegesRequiredOverrideText2=We recommend "Install for all users": it installs the Fetu VPN system service, enables Kill Switch (blocks traffic if VPN fails), and avoids repeated administrator prompts.%n%nIn "Install for me only" mode, the system service and Kill Switch do NOT work.
english.PrivilegesRequiredOverrideAllUsers=Install for &all users (recommended)
english.PrivilegesRequiredOverrideCurrentUser=Install for &me only (no service / Kill Switch)
english.PrivilegesRequiredOverrideCurrentUserRecommended=Install for &me only (no service / Kill Switch)
russian.PrivilegesRequiredOverrideText1=Рекомендуем выбрать «Установить для всех пользователей»: установится системная служба Fetu, с ней работает Kill Switch (блокировка сети при сбое VPN) и не придётся каждый раз вводить права администратора.%n%nВ режиме «Только для меня» системная служба и Kill Switch НЕ работают.
russian.PrivilegesRequiredOverrideText2=Рекомендуем выбрать «Установить для всех пользователей»: установится системная служба Fetu, с ней работает Kill Switch (блокировка сети при сбое VPN) и не придётся каждый раз вводить права администратора.%n%nВ режиме «Только для меня» системная служба и Kill Switch НЕ работают.
russian.PrivilegesRequiredOverrideAllUsers=Установить для &всех пользователей (рекомендуется)
russian.PrivilegesRequiredOverrideCurrentUser=Установить только для &меня (без службы и Kill Switch)
russian.PrivilegesRequiredOverrideCurrentUserRecommended=Установить только для &меня (без службы и Kill Switch)

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
#ifndef SkipVpnService
; Извлекается в PrepareToInstall до распаковки, поэтому идёт первым (solid compression).
Source: "..\..\tools\prepare_service_windows.ps1"; Flags: dontcopy noencryption
#endif
Source: "{#SourceDir}\*"; DestDir: "{app}"; Excludes: "\service\*"; Flags: ignoreversion recursesubdirs createallsubdirs
#ifndef SkipVpnService
Source: "{#SourceDir}\service\fetu-service.exe"; DestDir: "{tmp}\fetu-service"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#SourceDir}\service\core\sing-box.exe"; DestDir: "{tmp}\fetu-service\core"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "{#SourceDir}\service\core\libcronet.dll"; DestDir: "{tmp}\fetu-service\core"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "..\..\tools\install_service_windows.ps1"; DestDir: "{tmp}\fetu-service"; Flags: deleteafterinstall; Check: IsAdminInstallMode
Source: "..\..\tools\uninstall_service_windows.ps1"; DestDir: "{tmp}\fetu-service"; Flags: deleteafterinstall; Check: IsAdminInstallMode
#endif

[CustomMessages]
english.WelcomeText=Clean, resilient VPN client with automatic protocol recovery.%n%nInstalling for all users adds the Fetu VPN system service:%n- Kill Switch works reliably even if the app window closes%n- Connects without repeated administrator prompts%n%nAn active VPN connection will pause briefly during an update.
russian.WelcomeText=Надёжный VPN-клиент с защитой от блокировок и сбоев.%n%nРежим «Для всех пользователей» ставит системную службу Fetu:%n- Kill Switch мгновенно перекроет сеть при обрыве VPN%n- Подключение работает без постоянных запросов прав администратора%n%nПри обновлении активный VPN прервётся на пару секунд.
english.WelcomeTextPerUser=WARNING: Per-user installation mode selected (no administrator rights).%n%nWhy "For all users" is better:%n- Without administrator rights, Windows does not allow installing the Fetu system service.%n- Kill Switch (automatic internet block if VPN fails) will NOT work.%n- Windows may ask for administrator rights when connecting.%n%nTo install with full protection, cancel setup, run it again, and choose "Install for all users".
russian.WelcomeTextPerUser=ВНИМАНИЕ: выбран режим установки только для текущего пользователя (без прав администратора).%n%nПочему установка «Для всех пользователей» лучше:%n- Обычный пользователь в Windows не может установить системную службу VPN.%n- Без службы НЕ работает Kill Switch (блокировка интернета при сбое VPN).%n- При подключении Windows может каждый раз запрашивать права администратора.%n%nЧтобы получить полную защиту, нажмите «Отмена», запустите установщик снова и выберите «Установить для всех пользователей».
english.PerUserConfirm=You are installing Fetu without the system VPN service (per-user mode).%n%nIn this mode Kill Switch will be disabled and Windows may ask for administrator rights when connecting.%n%nContinue without the system service? (Choose No to cancel and restart setup "For all users".)
russian.PerUserConfirm=Вы устанавливаете Fetu без системной службы VPN (только для текущего пользователя).%n%nВ этом режиме Kill Switch не будет работать, а Windows может запрашивать права администратора при подключении.%n%nПродолжить установку без системной службы? (Нажмите «Нет», чтобы отменить и заново выбрать «Для всех пользователей».)
english.ReadyServiceEnabled=VPN system service & Kill Switch: will be installed (recommended)
russian.ReadyServiceEnabled=Системная служба VPN и Kill Switch: будут установлены (рекомендуется)
english.ReadyServiceDisabled=VPN system service & Kill Switch: NOT installed (per-user mode)
russian.ReadyServiceDisabled=Системная служба VPN и Kill Switch: НЕ будут установлены (режим только для себя)
english.FinishedText=Fetu is installed and the VPN service is running.%n%nKill Switch and protection without repeated UAC prompts are ready. Launch Fetu and pick a server to start.
russian.FinishedText=Fetu установлен, системная служба VPN запущена.%n%nKill Switch и подключение без лишних запросов прав администратора готовы к работе. Запустите Fetu и выберите сервер.
english.FinishedTextNoService=Fetu is installed in per-user mode (without the VPN service).%n%nKill Switch is unavailable. To enable it later, uninstall this copy or re-run setup and choose "Install for all users".
russian.FinishedTextNoService=Fetu установлен только для текущего пользователя (без службы VPN).%n%nKill Switch в этом режиме недоступен. Чтобы включить его позже, перезапустите установщик и выберите «Установить для всех пользователей».
english.PrepareFailed=Fetu files could not be released for the update. Restart Windows and run the installer again.
russian.PrepareFailed=Не удалось освободить файлы Fetu для обновления. Перезагрузите Windows и запустите установщик снова.
english.ServiceInstallFailed=The VPN service could not be installed. Check the Windows event log and run the Fetu installer again as administrator.
russian.ServiceInstallFailed=Не удалось установить службу VPN. Проверьте журнал событий Windows и повторите установку Fetu от имени администратора.
english.ServiceUninstallFailed=The VPN service could not be removed. Check the Windows event log.
russian.ServiceUninstallFailed=Не удалось удалить службу VPN. Проверьте журнал событий Windows.
english.UninstallPurgePrompt=Also delete your saved Fetu subscriptions, keys, and settings?%n%n- Yes: complete clean wipe (subscriptions, settings, cache, autostart, and all registry entries).%n- No: remove the app, service, cache, and registry entries, but keep subscriptions and settings for reinstall.
russian.UninstallPurgePrompt=Удалить также ваши сохранённые подписки, ключи и настройки Fetu?%n%n- «Да» — полный сброс без следов (подписки, настройки, кэш, автозапуск и все ключи реестра).%n- «Нет» — удалить только программу, службу, кэш и реестр, сохранив подписки и настройки для переустановки.

[UninstallDelete]
Type: filesandordirs; Name: "{app}"
Type: filesandordirs; Name: "{localappdata}\com.fetu"
Type: filesandordirs; Name: "{userappdata}\com.fetu\Fetu\rulesets"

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
Filename: "{app}\fetu.exe"; Description: "{cm:LaunchProgram,Fetu}"; Flags: nowait postinstall skipifsilent runasoriginaluser shellexec

[Code]
var
  UninstallPurgeUserData: Boolean;

function ServicePowerShell(): String;
begin
  Result := ExpandConstant('{sysnative}\WindowsPowerShell\v1.0\powershell.exe');
end;

function HasPurgeSwitch(): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
  begin
    if Uppercase(ParamStr(I)) = '/PURGE' then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

procedure StopFetuProcessesInAppDir();
var
  AppDir, Script, Options: String;
  ExitCode: Integer;
begin
  AppDir := ExpandConstant('{app}');
  StringChangeEx(AppDir, '''', '''''', True);
  Script :=
    '$r = ''' + AppDir + '\''; ' +
    'Get-CimInstance Win32_Process | Where-Object { ' +
    '($_.Name -eq ''fetu.exe'' -or $_.Name -eq ''sing-box.exe'' -or $_.Name -eq ''olcrtc.exe'' -or $_.Name -eq ''stormdns.exe'') -and ' +
    '$_.ExecutablePath -and $_.ExecutablePath.StartsWith($r, ''OrdinalIgnoreCase'') ' +
    '} | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }';
  Options := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "' + Script + '"';
  Exec(ServicePowerShell(), Options, '', SW_HIDE, ewWaitUntilTerminated, ExitCode);
end;

procedure ClearLegacyRunAsAdminFlag();
var
  LayersKey, AppExe, Value: String;
begin
  LayersKey := 'Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers';
  AppExe := ExpandConstant('{app}\fetu.exe');
  if RegQueryStringValue(HKCU, LayersKey, AppExe, Value) and
    ((Trim(Value) = '~ RUNASADMIN') or (Trim(Value) = 'RUNASADMIN')) then
    RegDeleteValue(HKCU, LayersKey, AppExe);
  if RegQueryStringValue(HKLM, LayersKey, AppExe, Value) and
    ((Trim(Value) = '~ RUNASADMIN') or (Trim(Value) = 'RUNASADMIN')) then
    RegDeleteValue(HKLM, LayersKey, AppExe);
end;

procedure ClearStaleUserProtocolKey();
begin
  { HKCU\Software\Classes\fetu перекрывает HKLM; при установке для всех удаляем
    прежнюю пользовательскую запись, чтобы fetu:// всегда открывал {app}\fetu.exe. }
  if IsAdminInstallMode then
    RegDeleteKeyIncludingSubkeys(HKCU, 'Software\Classes\fetu');
end;

procedure CleanupAllFetuRegistry();
var
  LayersKey, AppExe: String;
begin
  LayersKey := 'Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers';
  AppExe := ExpandConstant('{app}\fetu.exe');
  RegDeleteKeyIncludingSubkeys(HKCU, 'Software\Classes\fetu');
  RegDeleteKeyIncludingSubkeys(HKCU, 'Software\Fetu');
  RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'Fetu');
  RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', 'Fetu');
  RegDeleteValue(HKCU, LayersKey, AppExe);
  if IsAdminInstallMode then
  begin
    RegDeleteKeyIncludingSubkeys(HKLM, 'Software\Classes\fetu');
    RegDeleteKeyIncludingSubkeys(HKLM, 'Software\Fetu');
    RegDeleteValue(HKLM, LayersKey, AppExe);
    RegDeleteKeyIncludingSubkeys(HKLM, 'SYSTEM\CurrentControlSet\Services\EventLog\Application\FetuVpnService');
  end;
end;

procedure CleanupFetuUserData();
var
  AppDataRoot, LocalDataRoot, HiveFile, HiveLock: String;
begin
  LocalDataRoot := ExpandConstant('{localappdata}\com.fetu');
  AppDataRoot := ExpandConstant('{userappdata}\com.fetu');
  DelTree(LocalDataRoot, True, True, True);
  DelTree(AppDataRoot + '\Fetu\rulesets', True, True, True);
  if UninstallPurgeUserData then
  begin
    DelTree(AppDataRoot, True, True, True);
    HiveFile := ExpandConstant('{userdocs}\app_storage.hive');
    HiveLock := ExpandConstant('{userdocs}\app_storage.lock');
    if FileExists(HiveFile) then DeleteFile(HiveFile);
    if FileExists(HiveLock) then DeleteFile(HiveLock);
  end
  else
  begin
    RemoveDir(AppDataRoot + '\Fetu');
    RemoveDir(AppDataRoot);
  end;
end;

procedure InitializeWizard;
begin
  if IsAdminInstallMode then
    WizardForm.WelcomeLabel2.Caption := CustomMessage('WelcomeText')
  else
    WizardForm.WelcomeLabel2.Caption := CustomMessage('WelcomeTextPerUser');
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpWelcome) and (not IsAdminInstallMode) and (not WizardSilent) then
  begin
    if MsgBox(CustomMessage('PerUserConfirm'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) <> IDYES then
      Result := False;
  end;
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
var
  S: String;
begin
  S := '';
  if MemoDirInfo <> '' then S := S + MemoDirInfo + NewLine + NewLine;
  if MemoTasksInfo <> '' then S := S + MemoTasksInfo + NewLine + NewLine;
  if IsAdminInstallMode then
    S := S + CustomMessage('ReadyServiceEnabled')
  else
    S := S + CustomMessage('ReadyServiceDisabled');
  Result := S;
end;

{ Inno переписывает текст завершения при показе страницы, поэтому задаём его там. }
procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpFinished then
    if IsAdminInstallMode then
      WizardForm.FinishedLabel.Caption := CustomMessage('FinishedText')
    else
      WizardForm.FinishedLabel.Caption := CustomMessage('FinishedTextNoService');
end;

function InitializeUninstall(): Boolean;
var
  Choice: Integer;
begin
  UninstallPurgeUserData := False;
  if UninstallSilent() then
  begin
    UninstallPurgeUserData := HasPurgeSwitch();
    Result := True;
    Exit;
  end;
  Choice := MsgBox(CustomMessage('UninstallPurgePrompt'), mbConfirmation, MB_YESNOCANCEL or MB_DEFBUTTON2);
  if Choice = IDCANCEL then
  begin
    Result := False;
    Exit;
  end;
  UninstallPurgeUserData := (Choice = IDYES);
  Result := True;
end;

#ifndef SkipVpnService
{ Служба держит файлы ядра открытыми, поэтому останавливаем её до распаковки.
  Регистрацию не удаляем: при прерванной установке прежняя служба восстановима. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ScriptPath, Options: String;
  ExitCode: Integer;
begin
  Result := '';
  NeedsRestart := False;
  if not IsAdminInstallMode then
    Exit;
  ExtractTemporaryFile('prepare_service_windows.ps1');
  ScriptPath := ExpandConstant('{tmp}\prepare_service_windows.ps1');
  Options := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ScriptPath +
    '" -AppDir "' + ExpandConstant('{app}') + '"';
  if not ExecAndLogOutput(ServicePowerShell(), Options, '', SW_HIDE, ewWaitUntilTerminated, ExitCode, nil) or
    (ExitCode <> 0) then
    Result := CustomMessage('PrepareFailed');
end;
#endif

procedure CurStepChanged(CurStep: TSetupStep);
#ifndef SkipVpnService
var
  ScriptPath, SourcePath, Options: String;
  ExitCode: Integer;
#endif
begin
  if CurStep <> ssPostInstall then
    Exit;
  if not IsAdminInstallMode then
    Exit;
  ClearLegacyRunAsAdminFlag();
  ClearStaleUserProtocolKey();
#ifndef SkipVpnService
  SourcePath := ExpandConstant('{tmp}\fetu-service');
  ScriptPath := SourcePath + '\install_service_windows.ps1';
  Options := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ScriptPath +
    '" -Source "' + SourcePath + '" -FromInnoSetup';
  if not ExecAndLogOutput(ServicePowerShell(), Options, SourcePath, SW_HIDE,
    ewWaitUntilTerminated, ExitCode, nil) or (ExitCode <> 0) then
    RaiseException(CustomMessage('ServiceInstallFailed'));
#endif
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  ScriptPath: String;
  ExitCode: Integer;
begin
  if CurUninstallStep = usUninstall then
  begin
    StopFetuProcessesInAppDir();
    #ifndef SkipVpnService
    if IsAdminInstallMode then
    begin
      ScriptPath := ExpandConstant('{commonpf64}\FetuVpnService\uninstall_service_windows.ps1');
      if FileExists(ScriptPath) then
        if not Exec(ServicePowerShell(), '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' +
          ScriptPath + '"', '', SW_HIDE, ewWaitUntilTerminated, ExitCode) or (ExitCode <> 0) then
          RaiseException(CustomMessage('ServiceUninstallFailed'));
    end;
    #endif
  end
  else if CurUninstallStep = usPostUninstall then
  begin
    CleanupAllFetuRegistry();
    CleanupFetuUserData();
    DelTree(ExpandConstant('{app}'), True, True, True);
  end;
end;
