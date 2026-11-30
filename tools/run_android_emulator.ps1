# Запуск Fetu только на выбранном Android-эмуляторе (Windows PowerShell 5.1+).

function Invoke-AndroidCommand {
    param([string]$Executable, [string[]]$Arguments, [int]$TimeoutMs)

    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = New-Object Diagnostics.Process
    $process.StartInfo.FileName = $Executable
    # Аргументы здесь — команды SDK и проверенный serial, а не ввод из меню.
    $process.StartInfo.Arguments = $Arguments -join ' '
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.CreateNoWindow = $true
    $process.StartInfo.RedirectStandardOutput = $true
    $process.StartInfo.RedirectStandardError = $true
    $started = $false
    try {
        $started = $process.Start()
        if (-not $started) { throw 'Не удалось запустить инструмент Android SDK.' }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $left = [int][Math]::Max(0, $TimeoutMs - $timer.ElapsedMilliseconds)
        if (-not $process.WaitForExit($left)) { return $null }
        $left = [int][Math]::Max(0, $TimeoutMs - $timer.ElapsedMilliseconds)
        if (-not [Threading.Tasks.Task]::WaitAll(@($stdout, $stderr), $left)) {
            return $null
        }
        return @{ ExitCode = $process.ExitCode; Lines = $stdout.Result -split '\r?\n' }
    } finally {
        if ($started -and -not $process.HasExited) {
            try { $process.Kill() } catch [InvalidOperationException] { }
        }
        $process.Dispose()
    }
}

function Get-EmulatorDevices($result) {
    if ($null -eq $result -or $result.ExitCode -ne 0) { return }
    foreach ($line in $result.Lines) {
        if ($line -match '^(emulator-\d+)[ \t]+(\S+)') {
            [pscustomobject]@{ Serial = $Matches[1]; State = $Matches[2] }
        }
    }
}

function Test-AndroidEmulatorRunning {
    $emulator = Get-Command emulator.exe -CommandType Application -ErrorAction SilentlyContinue
    if (-not $emulator) { return $false }
    $sdkDirectory = [IO.Path]::GetDirectoryName($emulator.Source) + [IO.Path]::DirectorySeparatorChar
    $names = @('emulator', 'qemu-system-x86_64', 'qemu-system-aarch64')
    $running = Get-Process -Name $names -ErrorAction SilentlyContinue | Where-Object {
        $_.Path -and $_.Path.StartsWith($sdkDirectory, [StringComparison]::OrdinalIgnoreCase)
    } | Select-Object -First 1
    return [bool]$running
}

function Start-FetuAvd([int]$TimeoutMs) {
    $emulator = (Get-Command emulator.exe -CommandType Application -ErrorAction Stop).Source
    $avds = Invoke-AndroidCommand $emulator @('-list-avds') $TimeoutMs
    if ($null -eq $avds -or $avds.ExitCode -ne 0) {
        throw 'Не удалось получить список AVD. Проверьте Android SDK.'
    }
    $name = $avds.Lines | ForEach-Object { $_.Trim() } |
        Where-Object { $_ -match '^[a-zA-Z0-9_.-]+$' } | Select-Object -First 1
    if (-not $name) { throw 'Не найден Android-эмулятор. Создайте AVD в Android Studio → Device Manager.' }

    # Фиксируем serial нового экземпляра: adb может увидеть другое устройство раньше него.
    $used = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port
    $port = 5554..5584 | Where-Object {
        ($_ % 2 -eq 0) -and ($used -notcontains $_) -and ($used -notcontains ($_ + 1))
    } | Select-Object -First 1
    if (-not $port) { throw 'Нет свободной пары портов для Android-эмулятора.' }
    Write-Host "Запускаю эмулятор: $name (emulator-$port)"
    $process = Start-Process -FilePath $emulator -ArgumentList @('-avd', $name, '-port', $port) -WindowStyle Hidden -PassThru -ErrorAction Stop
    try {
        # AVD ещё не виден в ADB, но SDK уже может сообщить об отказе запуска.
        if ($process.HasExited -and $process.ExitCode -ne 0) {
            throw "Эмулятор $name завершился при запуске (код $($process.ExitCode)). Проверьте Device Manager."
        }
    } finally {
        $process.Dispose()
    }
    return [pscustomobject]@{ Serial = "emulator-$port"; Name = $name }
}

function Wait-FetuEmulator {
    param([string]$AdbPath, [int]$TimeoutSeconds = 180)

    $timer = [Diagnostics.Stopwatch]::StartNew()
    $remaining = { [int][Math]::Max(0, $TimeoutSeconds * 1000 - $timer.ElapsedMilliseconds) }
    $runAdb = {
        param([string[]]$Arguments)
        $limit = [Math]::Min(5000, (& $remaining))
        if ($limit -gt 0) { Invoke-AndroidCommand $AdbPath $Arguments $limit }
    }
    $initial = & $runAdb @('devices')
    if ($null -eq $initial -or $initial.ExitCode -ne 0) {
        throw 'ADB не ответил на команду devices. Проверьте Android SDK и подключение эмулятора.'
    }
    $devices = @(Get-EmulatorDevices $initial)
    if ($devices.Count -eq 0 -and (Test-AndroidEmulatorRunning)) {
        Write-Host 'Окно эмулятора уже открыто. Жду регистрации в ADB...'
        while ($devices.Count -eq 0 -and (& $remaining) -gt 0 -and (Test-AndroidEmulatorRunning)) {
            Start-Sleep -Milliseconds ([Math]::Min(1000, (& $remaining)))
            $initial = & $runAdb @('devices')
            $devices = @(Get-EmulatorDevices $initial)
        }
        if ($devices.Count -eq 0 -and (Test-AndroidEmulatorRunning)) {
            throw 'Эмулятор запущен, но не зарегистрировался в ADB. Проверьте окно Android Studio и повторите запуск.'
        }
    }
    if ($devices.Count -gt 1) {
        $serials = $devices.Serial -join ', '
        throw "Открыто несколько эмуляторов: $serials. Оставьте один или запустите flutter run -d <ID>."
    }
    $expectedAvd = $null
    if ($devices.Count -eq 1) {
        $serial = $devices[0].Serial
    } else {
        $limit = [Math]::Min(5000, (& $remaining))
        if ($limit -le 0) { throw 'Истекло время ожидания списка эмуляторов.' }
        $avd = Start-FetuAvd $limit
        $serial = $avd.Serial
        $expectedAvd = $avd.Name
    }

    Write-Host "Жду загрузки Android на $serial (до $TimeoutSeconds с)..."
    $stage = 'устройство не появилось в ADB'
    $result = $initial
    while ((& $remaining) -gt 0) {
        $device = Get-EmulatorDevices $result | Where-Object { $_.Serial -eq $serial }
        if ($null -eq $result -or $result.ExitCode -ne 0) {
            $stage = 'ADB не ответил'
        } elseif (-not $device) {
            $stage = 'устройство не появилось в ADB'
        } elseif ($device.State -ne 'device') {
            $stage = "ADB: $($device.State)"
        } else {
            $boot = & $runAdb @('-s', $serial, 'shell', 'getprop', 'sys.boot_completed')
            if ($null -eq $boot -or $boot.ExitCode -ne 0) {
                $stage = 'не удалось получить состояние загрузки Android'
            } elseif (($boot.Lines -join '').Trim() -ne '1') {
                $stage = 'Android ещё загружается'
            } elseif (-not $expectedAvd) {
                return $serial
            } else {
                $avdName = & $runAdb @('-s', $serial, 'emu', 'avd', 'name')
                if ($null -ne $avdName -and $avdName.ExitCode -eq 0 -and $avdName.Lines[0].Trim()) {
                    if ($avdName.Lines[0].Trim() -ne $expectedAvd) {
                        throw "На $serial открылся другой AVD. Fetu не запущен."
                    }
                    return $serial
                }
                $stage = 'не удалось подтвердить имя AVD'
            }
        }
        $pauseMs = [Math]::Min(1000, (& $remaining))
        if ($pauseMs -gt 0) { Start-Sleep -Milliseconds $pauseMs }
        $result = & $runAdb @('devices')
    }
    throw "Не дождались загрузки $serial. Последний статус: $stage. Проверьте окно эмулятора и повторите запуск."
}

if ($MyInvocation.InvocationName -ne '.') {
    $ErrorActionPreference = 'Stop'
    try {
        Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
        $adb = (Get-Command adb.exe -CommandType Application -ErrorAction Stop).Source
        $flutter = (Get-Command flutter.bat -CommandType Application -ErrorAction Stop).Source
        $serial = Wait-FetuEmulator -AdbPath $adb
        Write-Host "Собираю и запускаю Fetu на $serial..."
        & $flutter run -d $serial -t lib/main.dart
        exit $LASTEXITCODE
    } catch {
        [Console]::Error.WriteLine("[ОШИБКА] $($_.Exception.Message)")
        exit 1
    }
}
