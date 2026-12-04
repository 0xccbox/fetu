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
}

function Test-AndroidEmulatorRunning { return $script:alreadyStarting }

function Stop-FetuEmulatorProcesses { $script:stopCalls++ }

function Invoke-AndroidCommand($Executable, $Arguments, $TimeoutMs) {
    Assert-Equal $Executable 'fake-adb'
    Assert-Equal ($TimeoutMs -gt 0 -and $TimeoutMs -le 15000) $true
    if ($script:steps.Count -eq 0) { throw "Лишняя команда ADB: $Arguments" }
    $step = $script:steps.Dequeue()
    Assert-Equal ($Arguments -join ' ') $step.ArgsText
    return $step.Result
}

function Start-FetuAvd($TimeoutMs) {
    $script:starts++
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
    param([string]$AdbPath, [string]$Serial = '', [int]$TimeoutSeconds = 180)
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
    param([string]$AdbPath, [string]$Serial = '', [int]$TimeoutSeconds = 180)
    $script:ensureCalls++
    throw 'Не дождались загрузки emulator-5554'
}
Assert-Equal (Invoke-FetuLaunchWithRetry -AdbPath 'fake-adb' -FlutterPath 'fake-flutter' -Serial 'emulator-5554') 1
Assert-Equal $script:launchSerials.Count 0

Write-Host 'Все проверки запуска Android-эмулятора прошли.'
