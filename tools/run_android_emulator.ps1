# Запуск Fetu только на выбранном Android-эмуляторе (Windows PowerShell 5.1+).
#
# Порядок действий (это и есть исправление ошибки «device 'emulator-5554' not found»):
#   1. Сначала собираем debug-APK — во время сборки эмулятор не нужен вообще.
#   2. Только после сборки поднимаем/находим эмулятор и ждём загрузки Android.
#   3. Перед запуском проверяем, что устройство живо (get-state + sys.boot_completed).
#   4. Если устройство пропало или эмулятор завис — переподключаем ADB, при
#      необходимости перезапускаем процесс эмулятора и повторяем попытку,
#      а не падаем с «ADB exited with exit code 1».
#   5. Вывод эмулятора пишем в build\_diag\emulator-*.log: раньше лог терялся,
#      и причину пропажи устройства нельзя было разобрать постфактум.
#      Старые логи чистятся автоматически, каталог build\ в Git не попадает.

function Invoke-AndroidCommand {
    param([string]$Executable, [string[]]$Arguments, [int]$TimeoutMs)

    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = New-Object Diagnostics.Process
    $process.StartInfo.FileName = $Executable
    # Аргументы здесь — команды SDK и проверенный serial, а не ввод из меню.
    # Функция не предназначена для строк, пришедших от пользователя.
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

# Ищет emulator.exe не только в PATH, но и через ANDROID_HOME/ANDROID_SDK_ROOT и LOCALAPPDATA.
function Get-EmulatorExecutable {
    $candidates = New-Object 'System.Collections.Generic.List[string]'
    $command = Get-Command emulator.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($command) { $candidates.Add($command.Source) }
    foreach ($root in @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT)) {
        if ($root) { $candidates.Add((Join-Path $root 'emulator\emulator.exe')) }
    }
    if ($env:LOCALAPPDATA) {
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'Android\Sdk\emulator\emulator.exe'))
    }
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    return $null
}

# Останавливает только эмуляторы из нашего Android SDK, не трогая чужие процессы.
function Stop-FetuEmulatorProcesses {
    $emulatorPath = Get-EmulatorExecutable
    if (-not $emulatorPath) { return }
    $sdkDirectory = [IO.Path]::GetDirectoryName($emulatorPath) + [IO.Path]::DirectorySeparatorChar
    $names = @('emulator', 'qemu-system-x86_64', 'qemu-system-aarch64')
    Get-Process -Name $names -ErrorAction SilentlyContinue | Where-Object {
        $_.Path -and $_.Path.StartsWith($sdkDirectory, [StringComparison]::OrdinalIgnoreCase)
    } | ForEach-Object {
        # Процесс мог завершиться между выборкой и Kill — это не ошибка.
        try { $_.Kill() } catch [InvalidOperationException] { } catch [System.ComponentModel.Win32Exception] { }
    }
}

function Test-AndroidEmulatorRunning {
    $emulatorPath = Get-EmulatorExecutable
    if (-not $emulatorPath) { return $false }
    $sdkDirectory = [IO.Path]::GetDirectoryName($emulatorPath) + [IO.Path]::DirectorySeparatorChar
    $names = @('emulator', 'qemu-system-x86_64', 'qemu-system-aarch64')
    $running = Get-Process -Name $names -ErrorAction SilentlyContinue | Where-Object {
        $_.Path -and $_.Path.StartsWith($sdkDirectory, [StringComparison]::OrdinalIgnoreCase)
    } | Select-Object -First 1
    return [bool]$running
}

# Каталог для диагностических логов лаунчера (build/ исключён из Git).
function Get-FetuDiagnosticsDirectory {
    if ($script:FetuDiagnosticsDirectory) { return $script:FetuDiagnosticsDirectory }
    $root = Split-Path -Parent $PSScriptRoot
    if (-not $root) { $root = (Get-Location).Path }
    $directory = Join-Path $root 'build\_diag'
    if (-not (Test-Path -LiteralPath $directory)) {
        New-Item -ItemType Directory -Force -Path $directory | Out-Null
    }
    $script:FetuDiagnosticsDirectory = $directory
    return $directory
}

# Удаляет старые логи эмулятора, чтобы диагностика не забивала диск.
function Clear-OldEmulatorLogs {
    param([string]$Directory)

    $files = @(Get-ChildItem -LiteralPath $Directory -Filter 'emulator-*.log' -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending)
    $obsolete = @($files | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) })
    if ($files.Count -gt 5) { $obsolete += @($files | Select-Object -Skip 5) }
    foreach ($file in ($obsolete | Select-Object -Unique)) {
        Remove-Item -LiteralPath $file.FullName -Force -ErrorAction SilentlyContinue
    }
}

# Запускает первый AVD из списка на свободном порту и сразу проверяет,
# что процесс не умер на старте. Возвращает serial, имя AVD и путь к логу.
function Start-FetuAvd([int]$TimeoutMs) {
    $emulator = Get-EmulatorExecutable
    if (-not $emulator) {
        throw 'Не найден emulator.exe. Проверьте Android SDK (команда не видит emulator в PATH).'
    }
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

    $diagnostics = Get-FetuDiagnosticsDirectory
    Clear-OldEmulatorLogs -Directory $diagnostics
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $outputLog = Join-Path $diagnostics "emulator-$port-$stamp.out.log"
    $errorLog = Join-Path $diagnostics "emulator-$port-$stamp.err.log"
    Write-Host "Запускаю эмулятор: $name (emulator-$port)"
    Write-Host "Лог эмулятора: $outputLog"
    $process = Start-Process -FilePath $emulator -ArgumentList @('-avd', $name, '-port', $port) `
        -RedirectStandardOutput $outputLog -RedirectStandardError $errorLog `
        -WindowStyle Hidden -PassThru -ErrorAction Stop
    $script:FetuEmulatorLogPath = $outputLog
    try {
        # AVD ещё не виден в ADB, но SDK уже может сообщить об отказе запуска.
        Start-Sleep -Milliseconds 1500
        if ($process.HasExited -and $process.ExitCode -ne 0) {
            throw "Эмулятор $name завершился при запуске (код $($process.ExitCode)). Лог: $outputLog"
        }
    } finally {
        $process.Dispose()
    }
    return [pscustomobject]@{ Serial = "emulator-$port"; Name = $name; LogPath = $outputLog }
}

function Wait-FetuEmulator {
    param([string]$AdbPath, [int]$TimeoutSeconds = 180)

    $script:FetuEmulatorStartedByLauncher = $false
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
        $script:FetuEmulatorStartedByLauncher = $true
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

# Находит или поднимает эмулятор и возвращает serial загруженного устройства.
#
# Если процесс эмулятора живёт, а ADB не видит нужный serial (потеря transport
# после перезапуска ADB-сервера), переподключаем устройства и один раз
# перезапускаем ADB-сервер — это дешевле, чем запускать второй эмулятор.
# Если загрузка не удалась из-за зависшего процесса — перезапускаем его.
function Ensure-FetuEmulator {
    param([string]$AdbPath, [string]$Serial = '', [int]$TimeoutSeconds = 180)

    if (Test-AndroidEmulatorRunning) {
        $probe = Invoke-AndroidCommand $AdbPath @('devices') 5000
        if ($null -ne $probe -and $probe.ExitCode -eq 0) {
            $visible = @(Get-EmulatorDevices $probe | ForEach-Object { $_.Serial })
            $missing = ($visible.Count -eq 0) -or ($Serial -and ($visible -notcontains $Serial))
            if ($missing) {
                Write-Host 'Эмулятор запущен, но ADB не видит нужное устройство. Переподключаю ADB...'
                Invoke-AndroidCommand $AdbPath @('reconnect', 'offline') 5000 | Out-Null
                Start-Sleep -Milliseconds 1000
                $probe = Invoke-AndroidCommand $AdbPath @('devices') 5000
                $visible = @()
                if ($null -ne $probe -and $probe.ExitCode -eq 0) {
                    $visible = @(Get-EmulatorDevices $probe | ForEach-Object { $_.Serial })
                }
                if ($visible.Count -eq 0) {
                    Write-Host 'Перезапускаю ADB-сервер...'
                    Invoke-AndroidCommand $AdbPath @('kill-server') 5000 | Out-Null
                    Start-Sleep -Milliseconds 700
                    Invoke-AndroidCommand $AdbPath @('start-server') 15000 | Out-Null
                    Start-Sleep -Seconds 2
                }
            }
        }
    }

    try {
        $serial = Wait-FetuEmulator -AdbPath $AdbPath -TimeoutSeconds $TimeoutSeconds
    } catch {
        if ($_.Exception.Message -notmatch 'Не дождались|не зарегистрировался') { throw }
        # Зависший эмулятор сам не оживёт: перезапускаем процесс и ждём заново.
        Write-Host 'Эмулятор не догрузился. Перезапускаю процесс эмулятора...'
        Stop-FetuEmulatorProcesses
        Start-Sleep -Seconds 2
        $serial = Wait-FetuEmulator -AdbPath $AdbPath -TimeoutSeconds $TimeoutSeconds
    }
    if ($script:FetuEmulatorStartedByLauncher) {
        # Только что загруженный AVD ещё «оседает» после boot_completed.
        Write-Host 'Эмулятор только что загрузился — даю Android несколько секунд на стабилизацию...'
        Start-Sleep -Seconds 5
    }
    return $serial
}

# Устройство реально готово принимать APK: транспорт в состоянии device и Android загружен.
function Test-FetuDeviceReady {
    param([string]$AdbPath, [string]$Serial)

    $state = Invoke-AndroidCommand $AdbPath @('-s', $Serial, 'get-state') 5000
    if ($null -eq $state -or $state.ExitCode -ne 0) { return $false }
    if (($state.Lines -join '').Trim() -ne 'device') { return $false }

    $boot = Invoke-AndroidCommand $AdbPath @('-s', $Serial, 'shell', 'getprop', 'sys.boot_completed') 5000
    if ($null -eq $boot -or $boot.ExitCode -ne 0) { return $false }
    return (($boot.Lines -join '').Trim() -eq '1')
}

# Собирает debug-APK до запуска эмулятора: холодная сборка Gradle больше
# не совпадает по времени с жизнью эмулятора.
function Build-FetuApk {
    param([string]$FlutterPath)

    Write-Host 'Шаг 1/2: собираю debug-APK (эмулятор во время сборки не нужен)...'
    $global:LASTEXITCODE = $null
    & $FlutterPath build apk --debug | Out-Host
    $code = $LASTEXITCODE
    if ($null -eq $code -or $code -ne 0) {
        throw "Сборка debug-APK завершилась с ошибкой (код $code)."
    }
    $apk = Join-Path (Get-Location) 'build\app\outputs\flutter-apk\app-debug.apk'
    if (-not (Test-Path -LiteralPath $apk)) { throw "Не найден собранный APK: $apk" }
    Write-Host "APK готов: $apk"
    return $apk
}

# Запускаем обычный `flutter run` (а не --use-application-binary), чтобы
# сохранить hot reload и привычные клавиши r/R/q. После Build-FetuApk сборка
# Gradle инкрементальная и короткая.
function Invoke-FetuLaunch {
    param([string]$FlutterPath, [string]$Serial)

    $global:LASTEXITCODE = $null
    & $FlutterPath run -d $Serial -t lib/main.dart | Out-Host
    $code = $LASTEXITCODE
    if ($null -eq $code) { return 1 }
    return $code
}

# Запускает Fetu и повторяет попытку, если эмулятор пропал именно во время
# установки/запуска. Ошибки приложения и сборки не повторяются.
function Invoke-FetuLaunchWithRetry {
    param(
        [string]$AdbPath,
        [string]$FlutterPath,
        [string]$Serial,
        [int]$Attempts = 2
    )

    $currentSerial = $Serial
    $exitCode = 1
    for ($attempt = 1; $attempt -le $Attempts; $attempt++) {
        if (-not (Test-FetuDeviceReady -AdbPath $AdbPath -Serial $currentSerial)) {
            Write-Host "Эмулятор $currentSerial не отвечает. Поднимаю заново..."
            try {
                $currentSerial = Ensure-FetuEmulator -AdbPath $AdbPath -Serial $currentSerial
            } catch {
                Write-Host "Не удалось поднять эмулятор: $($_.Exception.Message)"
                return $exitCode
            }
        }
        Write-Host "Запускаю Fetu на $currentSerial (попытка $attempt из $Attempts)..."
        $exitCode = Invoke-FetuLaunch -FlutterPath $FlutterPath -Serial $currentSerial
        if ($exitCode -eq 0) { return 0 }
        if (Test-FetuDeviceReady -AdbPath $AdbPath -Serial $currentSerial) {
            # Устройство на месте — значит упал не эмулятор, повтор ничего не даст.
            return $exitCode
        }
        Write-Host "Устройство $currentSerial пропало во время установки/запуска Fetu."
        if ($script:FetuEmulatorLogPath) { Write-Host "Лог эмулятора: $($script:FetuEmulatorLogPath)" }
    }
    return $exitCode
}

if ($MyInvocation.InvocationName -ne '.') {
    $ErrorActionPreference = 'Stop'
    try {
        Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
        $adb = (Get-Command adb.exe -CommandType Application -ErrorAction Stop).Source
        $flutter = (Get-Command flutter.bat -CommandType Application -ErrorAction Stop).Source

        $apk = Build-FetuApk -FlutterPath $flutter
        $serial = Ensure-FetuEmulator -AdbPath $adb
        Write-Host "Шаг 2/2: запускаю Fetu на $serial..."
        Write-Host "APK: $apk"
        $exitCode = Invoke-FetuLaunchWithRetry -AdbPath $adb -FlutterPath $flutter -Serial $serial
        exit $exitCode
    } catch {
        [Console]::Error.WriteLine("[ОШИБКА] $($_.Exception.Message)")
        if ($script:FetuEmulatorLogPath) {
            [Console]::Error.WriteLine("Лог эмулятора: $($script:FetuEmulatorLogPath)")
        }
        exit 1
    }
}
