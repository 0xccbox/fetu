# Самопроверка Windows-лаунчера без запуска AVD, установки APK или изменения данных.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\run_android_emulator.ps1"

function Assert-Equal($Actual, $Expected) {
    if ($Actual -cne $Expected) {
        $caller = (Get-PSCallStack)[1]
        throw "Ожидалось '$Expected', получено '$Actual' (строка $($caller.ScriptLineNumber))."
    }
}

# Настоящий таймаут дочернего процесса, остальные ответы подставлены.
$legacyShell = Get-Command powershell.exe -CommandType Application -ErrorAction SilentlyContinue
if ($legacyShell) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $sleepCommand = @('-NoProfile', '-NonInteractive', '-Command', '"Start-Sleep -Seconds 60"')
    $processResult = Invoke-AndroidCommand $legacyShell.Source $sleepCommand 300
    Assert-Equal ($null -eq $processResult) $true
    Assert-Equal ($timer.Elapsed.TotalSeconds -lt 5) $true
} else {
    Write-Host 'Пропуск проверки таймаута: powershell.exe недоступен.'
}

function New-Step([string]$ArgsText, [string[]]$Lines) {
    return @{ ArgsText = $ArgsText; Result = @{ ExitCode = 0; Lines = $Lines } }
}

function Set-Scenario([hashtable[]]$Commands, [string]$AvdSerial = '', [bool]$Starting = $false) {
    $script:steps = New-Object 'System.Collections.Generic.Queue[hashtable]'
    foreach ($command in $Commands) { $script:steps.Enqueue($command) }
    $script:fakeAvdSerial = $AvdSerial
    $script:alreadyStarting = $Starting
    $script:starts = 0
    $script:stopCalls = 0
    $script:lastNoSnapshot = $false
}

function Test-AndroidEmulatorRunning { return $script:alreadyStarting }

function Stop-FetuEmulatorProcesses {
    $script:stopCalls++
    $script:alreadyStarting = $false
}

function Invoke-AndroidCommand($Executable, $Arguments, $TimeoutMs) {
    Assert-Equal $Executable 'fake-adb'
    Assert-Equal ($TimeoutMs -gt 0 -and $TimeoutMs -le 15000) $true
    if ($script:steps.Count -eq 0) { throw "Лишняя команда ADB: $Arguments" }
    $step = $script:steps.Dequeue()
    Assert-Equal ($Arguments -join ' ') $step.ArgsText
    return $step.Result
}

function Start-FetuAvd {
    param([int]$TimeoutMs, [switch]$NoSnapshot)
    $script:starts++
    $script:lastNoSnapshot = [bool]$NoSnapshot
    if (-not $script:fakeAvdSerial) { throw 'Неожиданный запуск нового AVD.' }
    return [pscustomobject]@{ Serial = $script:fakeAvdSerial; Name = 'Test_AVD' }
}

function Assert-WaitError([string]$Pattern, [int]$TimeoutSeconds = 8) {
    try {
        $serial = Wait-FetuEmulator -AdbPath 'fake-adb' -TimeoutSeconds $TimeoutSeconds
        throw "Неожиданно дождались устройства: $serial"
    } catch {
        if ($_.Exception.Message -notmatch $Pattern) { throw }
    }
    Assert-Equal $script:steps.Count 0
}

Set-Scenario @(
    (New-Step 'devices' @('phone-42 device', 'emulator-5558 offline')),
    (New-Step 'devices' @('phone-42 device', 'emulator-5558 device')),
    (New-Step '-s emulator-5558 shell getprop sys.boot_completed' @('0')),
    (New-Step 'devices' @('phone-42 device', 'emulator-5558 device')),
    (New-Step '-s emulator-5558 shell getprop sys.boot_completed' @('1'))
)
Assert-Equal (Wait-FetuEmulator -AdbPath 'fake-adb' -TimeoutSeconds 8) 'emulator-5558'
Assert-Equal $script:starts 0
Assert-Equal $script:steps.Count 0

Set-Scenario @(
    (New-Step 'devices' @('phone-42 device')),
    (New-Step 'devices' @('emulator-5558 device', 'emulator-5560 device')),
    (New-Step '-s emulator-5560 shell getprop sys.boot_completed' @('1')),
    (New-Step '-s emulator-5560 emu avd name' @('Test_AVD', 'OK'))
) 'emulator-5560'
Assert-Equal (Wait-FetuEmulator -AdbPath 'fake-adb' -TimeoutSeconds 8) 'emulator-5560'
Assert-Equal $script:starts 1
Assert-Equal $script:steps.Count 0
Assert-Equal $script:FetuEmulatorStartedByLauncher $true

Set-Scenario -Starting $true -Commands @(
    (New-Step 'devices' @('phone-42 device')),
    (New-Step 'devices' @('emulator-5558 device')),
    (New-Step '-s emulator-5558 shell getprop sys.boot_completed' @('1'))
)
Assert-Equal (Wait-FetuEmulator -AdbPath 'fake-adb' -TimeoutSeconds 8) 'emulator-5558'
Assert-Equal $script:starts 0
Assert-Equal $script:steps.Count 0

Set-Scenario @(
    (New-Step 'devices' @('emulator-5554 device', 'emulator-5556 offline'))
)
Assert-WaitError 'несколько эмуляторов'
Assert-Equal $script:starts 0

Set-Scenario @(
    (New-Step 'devices' @()),
    (New-Step 'devices' @('emulator-5560 device')),
    (New-Step '-s emulator-5560 shell getprop sys.boot_completed' @('1')),
    (New-Step '-s emulator-5560 emu avd name' @('Other_AVD', 'OK'))
) 'emulator-5560'
Assert-WaitError 'другой AVD'

Set-Scenario @((New-Step 'devices' @('emulator-5558 offline')))
Assert-WaitError 'Последний статус: ADB: offline' 1

Set-Scenario @(@{ ArgsText = 'devices'; Result = $null })
Assert-WaitError 'ADB не ответил'

# --- Проверка готовности устройства перед установкой APK ---
Set-Scenario @(
    (New-Step '-s emulator-5554 get-state' @('device')),
    (New-Step '-s emulator-5554 shell getprop sys.boot_completed' @('1'))
)
Assert-Equal (Test-FetuDeviceReady -AdbPath 'fake-adb' -Serial 'emulator-5554') $true
Assert-Equal $script:steps.Count 0

Set-Scenario @((New-Step '-s emulator-5554 get-state' @('offline')))
Assert-Equal (Test-FetuDeviceReady -AdbPath 'fake-adb' -Serial 'emulator-5554') $false
Assert-Equal $script:steps.Count 0

Set-Scenario @(
    (New-Step '-s emulator-5554 get-state' @('device')),
    (New-Step '-s emulator-5554 shell getprop sys.boot_completed' @('0'))
)
Assert-Equal (Test-FetuDeviceReady -AdbPath 'fake-adb' -Serial 'emulator-5554') $false
Assert-Equal $script:steps.Count 0

# --- ADB жив, а нужного устройства не видно: переподключение и перезапуск сервера ---
Set-Scenario -Starting $true -Commands @(
    (New-Step 'devices' @('phone-42 device')),
    (New-Step 'reconnect offline' @()),
    (New-Step 'devices' @('phone-42 device')),
    (New-Step 'kill-server' @()),
    (New-Step 'start-server' @()),
    (New-Step 'devices' @('emulator-5554 device')),
    (New-Step '-s emulator-5554 shell getprop sys.boot_completed' @('1'))
)
Assert-Equal (Ensure-FetuEmulator -AdbPath 'fake-adb' -Serial 'emulator-5554' -TimeoutSeconds 8) 'emulator-5554'
Assert-Equal $script:starts 0
Assert-Equal $script:steps.Count 0

# --- Холодный старт (-NoSnapshot) останавливает зависший процесс и запускает заново ---
Set-Scenario -Starting $true -AvdSerial 'emulator-5562' -Commands @(
    (New-Step 'devices' @()),
    (New-Step 'devices' @('emulator-5562 device')),
    (New-Step '-s emulator-5562 shell getprop sys.boot_completed' @('1')),
    (New-Step '-s emulator-5562 emu avd name' @('Test_AVD', 'OK'))
)
Assert-Equal (Ensure-FetuEmulator -AdbPath 'fake-adb' -TimeoutSeconds 8 -NoSnapshot) 'emulator-5562'
Assert-Equal $script:stopCalls 1
Assert-Equal $script:starts 1
Assert-Equal $script:lastNoSnapshot $true
Assert-Equal $script:steps.Count 0

# --- Авто-восстановление: при зависании переходит на холодный старт ---
Set-Scenario -Starting $false -AvdSerial 'emulator-5564' -Commands @(
    (New-Step 'devices' @('emulator-5558 offline')),
    (New-Step 'devices' @('emulator-5558 offline')),
    (New-Step 'devices' @()),
    (New-Step 'devices' @('emulator-5564 device')),
    (New-Step '-s emulator-5564 shell getprop sys.boot_completed' @('1')),
    (New-Step '-s emulator-5564 emu avd name' @('Test_AVD', 'OK'))
)
Assert-Equal (Ensure-FetuEmulator -AdbPath 'fake-adb' -TimeoutSeconds 2) 'emulator-5564'
Assert-Equal $script:stopCalls 1
Assert-Equal $script:starts 1
Assert-Equal $script:lastNoSnapshot $true

# --- Очистка .lock и битого default_boot снапшота в папке AVD ---
$tempAvdRoot = Join-Path ([IO.Path]::GetTempPath()) ("fetu-avd-test-" + [Guid]::NewGuid().ToString('N'))
$tempAvdDir = Join-Path $tempAvdRoot 'Custom_Folder.avd'
$oldAvdHome = $env:ANDROID_AVD_HOME
try {
    New-Item -ItemType Directory -Force -Path (Join-Path $tempAvdDir 'snapshots\default_boot') | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $tempAvdDir 'hardware-qemu.ini.lock') | Out-Null
    Set-Content -Path (Join-Path $tempAvdRoot 'My_Test_AVD.ini') -Value "path=$tempAvdDir" -Encoding ASCII
    Set-Content -Path (Join-Path $tempAvdDir 'hardware-qemu.ini.lock\pid') -Value '12345' -Encoding ASCII
    Set-Content -Path (Join-Path $tempAvdDir 'multiinstance.lock') -Value '' -Encoding ASCII
    Set-Content -Path (Join-Path $tempAvdDir 'config.ini') -Value 'hw.ramSize=4096' -Encoding ASCII
    Set-Content -Path (Join-Path $tempAvdDir 'snapshots\default_boot\snapshot.pb') -Value 'data' -Encoding ASCII
    $env:ANDROID_AVD_HOME = $tempAvdRoot

    Assert-Equal (Resolve-FetuAvdDirectory -AvdName 'My_Test_AVD') $tempAvdDir
    Clear-StaleAvdLocks -AvdDirectory $tempAvdDir
    Assert-Equal (Test-Path (Join-Path $tempAvdDir 'hardware-qemu.ini.lock')) $false
    Assert-Equal (Test-Path (Join-Path $tempAvdDir 'multiinstance.lock')) $false
    Assert-Equal (Test-Path (Join-Path $tempAvdDir 'config.ini')) $true

    Clear-AvdDefaultSnapshot -AvdDirectory $tempAvdDir
    Assert-Equal (Test-Path (Join-Path $tempAvdDir 'snapshots\default_boot')) $false
} finally {
    $env:ANDROID_AVD_HOME = $oldAvdHome
    if (Test-Path $tempAvdRoot) { Remove-Item -LiteralPath $tempAvdRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

# --- Повтор запуска, если эмулятор пропал во время установки/старта ---
$script:deviceReadyQueue = New-Object 'System.Collections.Generic.Queue[bool]'
$script:launchExitCodes = New-Object 'System.Collections.Generic.Queue[int]'
$script:launchSerials = New-Object 'System.Collections.Generic.Queue[string]'
$script:ensureCalls = 0

function Test-FetuDeviceReady {
    param([string]$AdbPath, [string]$Serial)
    Assert-Equal $AdbPath 'fake-adb'
    return $script:deviceReadyQueue.Dequeue()
}

function Invoke-FetuLaunch {
    param([string]$FlutterPath, [string]$Serial)
    Assert-Equal $FlutterPath 'fake-flutter'
    $script:launchSerials.Enqueue($Serial)
    return $script:launchExitCodes.Dequeue()
}

function Ensure-FetuEmulator {
    param([string]$AdbPath, [string]$Serial = '', [int]$TimeoutSeconds = 180, [switch]$NoSnapshot)
    Assert-Equal $AdbPath 'fake-adb'
    $script:ensureCalls++
    return 'emulator-5560'
}

function Set-LaunchScenario([bool[]]$Ready, [int[]]$ExitCodes) {
    $script:deviceReadyQueue.Clear()
    $script:launchExitCodes.Clear()
    $script:launchSerials.Clear()
    $script:ensureCalls = 0
    foreach ($value in $Ready) { $script:deviceReadyQueue.Enqueue($value) }
    foreach ($value in $ExitCodes) { $script:launchExitCodes.Enqueue($value) }
}

# Устройство пропало после установки; на второй попытке его ещё нет — поднимаем эмулятор заново.
Set-LaunchScenario @($true, $false, $false, $true) @(1, 0)
Assert-Equal (Invoke-FetuLaunchWithRetry -AdbPath 'fake-adb' -FlutterPath 'fake-flutter' -Serial 'emulator-5554') 0
Assert-Equal $script:ensureCalls 1
Assert-Equal $script:launchSerials.Count 2
Assert-Equal $script:launchSerials.ToArray()[1] 'emulator-5560'

# Упал не эмулятор (устройство на месте) — повтор не нужен, код ошибки пробрасывается.
Set-LaunchScenario @($true, $true) @(2)
Assert-Equal (Invoke-FetuLaunchWithRetry -AdbPath 'fake-adb' -FlutterPath 'fake-flutter' -Serial 'emulator-5554') 2
Assert-Equal $script:ensureCalls 0
Assert-Equal $script:launchSerials.Count 1

# Обе попытки потеряли устройство — возвращаем последний код ошибки.
Set-LaunchScenario @($true, $false, $true, $false) @(1, 1)
Assert-Equal (Invoke-FetuLaunchWithRetry -AdbPath 'fake-adb' -FlutterPath 'fake-flutter' -Serial 'emulator-5554') 1
Assert-Equal $script:ensureCalls 0
Assert-Equal $script:launchSerials.Count 2

# Эмулятор не отвечает ещё до запуска — сначала поднимаем его, потом запускаем.
Set-LaunchScenario @($false, $true) @(0)
Assert-Equal (Invoke-FetuLaunchWithRetry -AdbPath 'fake-adb' -FlutterPath 'fake-flutter' -Serial 'emulator-5554') 0
Assert-Equal $script:ensureCalls 1
Assert-Equal $script:launchSerials.ToArray()[0] 'emulator-5560'

# Если поднять эмулятор не удалось — возвращаем код ошибки, а не падаем с исключением.
Set-LaunchScenario @($false) @()
function Ensure-FetuEmulator {
    param([string]$AdbPath, [string]$Serial = '', [int]$TimeoutSeconds = 180, [switch]$NoSnapshot)
    $script:ensureCalls++
    throw 'Не дождались загрузки emulator-5554'
}
Assert-Equal (Invoke-FetuLaunchWithRetry -AdbPath 'fake-adb' -FlutterPath 'fake-flutter' -Serial 'emulator-5554') 1
Assert-Equal $script:launchSerials.Count 0

# --- Проверка нативного ядра Android (sing-box-lx / libbox.aar) ---
. "$PSScriptRoot\android_cores.ps1"

function New-CoresRoot {
    return (Join-Path ([IO.Path]::GetTempPath()) ("fetu-cores-test-" + [Guid]::NewGuid().ToString('N')))
}

function New-CoresFile([string]$Root, [string]$RelativePath) {
    $path = Join-Path $Root $RelativePath
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
    Set-Content -LiteralPath $path -Value 'stub' -Encoding ASCII
}

$oldLibboxEnv = $env:FETU_ANDROID_LIBBOX
try {
    $env:FETU_ANDROID_LIBBOX = $null

    # Ядро на месте — сборка разрешена.
    $root = New-CoresRoot
    try {
        New-CoresFile $root 'android/app/libs/libbox.aar'
        $status = Get-FetuAndroidCoresStatus -ProjectRoot $root
        Assert-Equal $status.HasLibbox $true
        Assert-Equal (Test-FetuAndroidCores -ProjectRoot $root) $true
    } finally {
        if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
    }

    # Нет libbox.aar — сборка не запускается.
    $root = New-CoresRoot
    try {
        Assert-Equal (Test-FetuAndroidCores -ProjectRoot $root) $false
    } finally {
        if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
    }

    # Кандидат AAR по FETU_ANDROID_LIBBOX работает и отклоняется при опечатке в пути.
    $root = New-CoresRoot
    try {
        New-CoresFile $root 'local-artifacts/android/candidate.aar'
        $env:FETU_ANDROID_LIBBOX = 'local-artifacts/android/candidate.aar'
        Assert-Equal (Get-FetuAndroidCoresStatus -ProjectRoot $root).HasLibbox $true
        Assert-Equal (Test-FetuAndroidCores -ProjectRoot $root) $true

        $env:FETU_ANDROID_LIBBOX = 'android/app/libs/missing.aar'
        Assert-Equal (Get-FetuAndroidCoresStatus -ProjectRoot $root).HasLibbox $false
        Assert-Equal (Test-FetuAndroidCores -ProjectRoot $root) $false
    } finally {
        $env:FETU_ANDROID_LIBBOX = $null
        if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue }
    }
} finally {
    $env:FETU_ANDROID_LIBBOX = $oldLibboxEnv
}

# --- Выбор предпочтительного AVD (RootLab_API36 по умолчанию) ---
Assert-Equal (Select-PreferredAvdName @('Medium_Phone_API_37.0', 'RootLab_API36')) 'RootLab_API36'
Assert-Equal (Select-PreferredAvdName @('Alpha_AVD', 'Beta_AVD')) 'Alpha_AVD'

# --- Регрессия: несколько adb.exe в PATH (например SDK + scrcpy) не склеиваются в одну строку ---
$dupPathRoot = Join-Path ([IO.Path]::GetTempPath()) ("fetu-path-test-" + [Guid]::NewGuid().ToString('N'))
$dirA = Join-Path $dupPathRoot 'a'
$dirB = Join-Path $dupPathRoot 'b'
$oldPath = $env:PATH
try {
    New-Item -ItemType Directory -Force -Path $dirA, $dirB | Out-Null
    $exeA = Join-Path $dirA 'fetu_dup_probe.exe'
    $exeB = Join-Path $dirB 'fetu_dup_probe.exe'
    Set-Content -LiteralPath $exeA -Value '' -Encoding ASCII
    Set-Content -LiteralPath $exeB -Value '' -Encoding ASCII
    $env:PATH = "$dirA;$dirB;$oldPath"
    Assert-Equal (Get-FirstExecutablePath 'fetu_dup_probe.exe') $exeA
} finally {
    $env:PATH = $oldPath
    if (Test-Path $dupPathRoot) { Remove-Item -LiteralPath $dupPathRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host 'Все проверки запуска Android-эмулятора прошли.'
