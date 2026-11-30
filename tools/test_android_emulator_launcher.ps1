# Самопроверка Windows-лаунчера без запуска AVD, установки APK или изменения данных.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\run_android_emulator.ps1"

function Assert-Equal($Actual, $Expected) {
    if ($Actual -cne $Expected) { throw "Ожидалось '$Expected', получено '$Actual'." }
}

# Настоящий таймаут дочернего процесса, остальные ответы подставлены.
$timer = [Diagnostics.Stopwatch]::StartNew()
$sleepCommand = @('-NoProfile', '-NonInteractive', '-Command', '"Start-Sleep -Seconds 60"')
$processResult = Invoke-AndroidCommand "$PSHOME\powershell.exe" $sleepCommand 300
Assert-Equal ($null -eq $processResult) $true
Assert-Equal ($timer.Elapsed.TotalSeconds -lt 5) $true

function New-Step([string]$ArgsText, [string[]]$Lines) {
    return @{ ArgsText = $ArgsText; Result = @{ ExitCode = 0; Lines = $Lines } }
}

function Set-Scenario([hashtable[]]$Commands, [string]$AvdSerial = '', [bool]$Starting = $false) {
    $script:steps = New-Object 'System.Collections.Generic.Queue[hashtable]'
    foreach ($command in $Commands) { $script:steps.Enqueue($command) }
    $script:fakeAvdSerial = $AvdSerial
    $script:alreadyStarting = $Starting
    $script:starts = 0
}

function Test-AndroidEmulatorRunning { return $script:alreadyStarting }

function Invoke-AndroidCommand($Executable, $Arguments, $TimeoutMs) {
    Assert-Equal $Executable 'fake-adb'
    Assert-Equal ($TimeoutMs -gt 0 -and $TimeoutMs -le 5000) $true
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

Write-Host 'Все проверки запуска Android-эмулятора прошли.'
