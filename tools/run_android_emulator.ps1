# Запуск Fetu на Android-эмуляторе (Windows PowerShell 5.1+).
#
# Порядок действий:
#   1. Поднимаем Android-эмулятор без лишнего консольного окна (`CreateNoWindow`),
#      при этом сам Qt GUI эмулятора (`qemu-system-*`) открывается видимым.
#      Перед стартом очищаем зависшие .lock-файлы и .lock-папки AVD.
#   2. Если эмулятор завис или не догрузился — перезапускаем его принудительно
#      в режиме Cold Boot (-no-snapshot-load), удаляя битый снапшот default_boot.
#   3. Перед запуском подтверждаем готовность (get-state + sys.boot_completed).
#   4. Запускаем `flutter run` одной сборкой с поддержкой hot reload (r/R/q)
#      и автоповтором, если эмулятор отвалился при установке (в APK единое ядро sing-box-lx).
#   5. Вывод эмулятора пишется в build\_diag\emulator-*.log; старые логи чистятся.

param(
    [switch]$ColdBoot
)

# Запрещаем любые интерактивные диалоги подтверждения PowerShell (например, при удалении папок .lock).
$ConfirmPreference = 'None'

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

# Возвращает ровно первый найденный путь команды (в PATH может быть несколько adb.exe, например от scrcpy).
function Get-FirstExecutablePath {
    param([string]$Name)

    $command = Get-Command $Name -CommandType Application -ErrorAction Stop | Select-Object -First 1
    return $command.Source
}

# Ищет emulator.exe не только в PATH, но и через ANDROID_HOME/ANDROID_SDK_ROOT и LOCALAPPDATA.
function Get-EmulatorExecutable {
    $candidates = New-Object 'System.Collections.Generic.List[string]'
    $command = Get-Command emulator.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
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

# Проверяет, работает ли реальный QEMU-процесс эмулятора (а не зависшая обёртка `emulator -kill`).
function Test-AndroidEmulatorRunning {
    $emulatorPath = Get-EmulatorExecutable
    if (-not $emulatorPath) { return $false }
    $sdkDirectory = [IO.Path]::GetDirectoryName($emulatorPath) + [IO.Path]::DirectorySeparatorChar
    $names = @('qemu-system-x86_64', 'qemu-system-aarch64')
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
        Remove-Item -LiteralPath $file.FullName -Force -Confirm:$false -ErrorAction SilentlyContinue
    }
}

# Находит папку AVD по имени (учитывает `path=...` в <name>.ini, например Medium_Phone.avd).
function Resolve-FetuAvdDirectory {
    param([string]$AvdName)

    $avdRoot = if ($env:ANDROID_AVD_HOME) {
        $env:ANDROID_AVD_HOME
    } elseif ($env:ANDROID_USER_HOME) {
        Join-Path $env:ANDROID_USER_HOME 'avd'
    } elseif ($env:USERPROFILE) {
        Join-Path $env:USERPROFILE '.android\avd'
    } else {
        return $null
    }
    $iniFile = Join-Path $avdRoot "$AvdName.ini"
    if (Test-Path -LiteralPath $iniFile) {
        $pathLine = Get-Content -LiteralPath $iniFile -ErrorAction SilentlyContinue |
            Where-Object { $_ -match '^\s*path\s*=\s*(.+)$' } | Select-Object -First 1
        if ($pathLine -match '^\s*path\s*=\s*(.+)$') {
            $resolved = $Matches[1].Trim()
            if (Test-Path -LiteralPath $resolved) { return $resolved }
        }
    }
    $direct = Join-Path $avdRoot "$AvdName.avd"
    if (Test-Path -LiteralPath $direct) { return $direct }
    return $null
}

# Удаляет зависшие .lock-файлы и .lock-папки AVD (например, hardware-qemu.ini.lock — это каталог).
function Clear-StaleAvdLocks {
    param([string]$AvdDirectory)

    if (-not $AvdDirectory -or -not (Test-Path -LiteralPath $AvdDirectory)) { return }
    Get-ChildItem -LiteralPath $AvdDirectory -Filter '*.lock' -Force -ErrorAction SilentlyContinue |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -Confirm:$false -ErrorAction SilentlyContinue }
}

# Удаляет битый снапшот default_boot при аварийном холодном старте.
function Clear-AvdDefaultSnapshot {
    param([string]$AvdDirectory)

    if (-not $AvdDirectory -or -not (Test-Path -LiteralPath $AvdDirectory)) { return }
    $snapshotDir = Join-Path $AvdDirectory 'snapshots\default_boot'
    if (Test-Path -LiteralPath $snapshotDir) {
        Remove-Item -LiteralPath $snapshotDir -Recurse -Force -Confirm:$false -ErrorAction SilentlyContinue
    }
}

# По умолчанию предпочитает рутированный стенд RootLab_API36, иначе первый доступный AVD.
function Select-PreferredAvdName([string[]]$Lines) {
    $valid = @($Lines | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^[a-zA-Z0-9_.-]+$' })
    if ($valid -contains 'RootLab_API36') { return 'RootLab_API36' }
    return ($valid | Select-Object -First 1)
}

# Запускает предпочтительный AVD (RootLab_API36 или первый из списка) на свободном порту
# и сразу проверяет, что процесс не умер на старте. Возвращает serial, имя AVD и путь к логу.
function Start-FetuAvd {
    param(
        [int]$TimeoutMs,
        [switch]$NoSnapshot
    )

    $emulator = Get-EmulatorExecutable
    if (-not $emulator) {
        throw 'Не найден emulator.exe. Проверьте Android SDK (команда не видит emulator в PATH).'
    }
    $avds = Invoke-AndroidCommand $emulator @('-list-avds') $TimeoutMs
    if ($null -eq $avds -or $avds.ExitCode -ne 0) {
        throw 'Не удалось получить список AVD. Проверьте Android SDK.'
    }
    $name = Select-PreferredAvdName $avds.Lines
    if (-not $name) { throw 'Не найден Android-эмулятор. Создайте AVD в Android Studio -> Device Manager.' }

    $avdDir = Resolve-FetuAvdDirectory -AvdName $name
    Clear-StaleAvdLocks -AvdDirectory $avdDir
    if ($NoSnapshot) {
        Clear-AvdDefaultSnapshot -AvdDirectory $avdDir
    }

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

    $argsList = @('-avd', $name, '-port', $port)
    if ($NoSnapshot) {
        $argsList += @('-no-snapshot-load', '-no-boot-anim')
        Write-Host "Запускаю эмулятор (холодный старт): $name (emulator-$port)" -ForegroundColor Cyan
    } else {
        Write-Host "Запускаю эмулятор: $name (emulator-$port)" -ForegroundColor Cyan
    }
    Write-Host "Лог эмулятора: $outputLog" -ForegroundColor DarkGray

    # Запускаем через cmd.exe /c с CreateNoWindow=true:
    # - Start-Process -WindowStyle Normal открывает пустое чёрное окно консоли emulator.exe;
    # - Start-Process -WindowStyle Hidden ставит SW_HIDE и прячет GUI самого эмулятора;
    # - CreateNoWindow=true скрывает только консоль emulator.exe, оставляя Qt-окно эмулятора видимым.
    $escapedArgs = $argsList -join ' '
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = 'cmd.exe'
    $psi.Arguments = "/c `"`"$emulator`" $escapedArgs > `"$outputLog`" 2> `"$errorLog`"`""
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $process = [Diagnostics.Process]::Start($psi)
    if ($null -eq $process) {
        throw "Не удалось запустить процесс эмулятора $name."
    }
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
    param(
        [string]$AdbPath,
        [int]$TimeoutSeconds = 180,
        [switch]$NoSnapshot
    )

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
        Write-Host 'Окно эмулятора уже открыто. Жду регистрации в ADB...' -ForegroundColor DarkGray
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
        $avd = Start-FetuAvd -TimeoutMs $limit -NoSnapshot:$NoSnapshot
        $serial = $avd.Serial
        $expectedAvd = $avd.Name
        $script:FetuEmulatorStartedByLauncher = $true
    }

    Write-Host "Жду загрузки Android на $serial (до $TimeoutSeconds с)..." -ForegroundColor DarkGray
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
# Если процесс эмулятора живёт, а ADB не видит нужный serial — переподключает ADB.
# При зависании сбрасывает процесс и поднимает заново в режиме Cold Boot (-no-snapshot-load).
function Ensure-FetuEmulator {
    param(
        [string]$AdbPath,
        [string]$Serial = '',
        [int]$TimeoutSeconds = 180,
        [switch]$NoSnapshot
    )

    if ($NoSnapshot -and (Test-AndroidEmulatorRunning)) {
        Write-Host 'Останавливаю текущий эмулятор для чистого холодного старта...' -ForegroundColor Yellow
        Stop-FetuEmulatorProcesses
        Start-Sleep -Seconds 2
    } elseif (Test-AndroidEmulatorRunning) {
        $probe = Invoke-AndroidCommand $AdbPath @('devices') 5000
        if ($null -ne $probe -and $probe.ExitCode -eq 0) {
            $visible = @(Get-EmulatorDevices $probe | ForEach-Object { $_.Serial })
            $missing = ($visible.Count -eq 0) -or ($Serial -and ($visible -notcontains $Serial))
            if ($missing) {
                Write-Host 'Эмулятор запущен, но ADB не видит нужное устройство. Переподключаю ADB...' -ForegroundColor Yellow
                Invoke-AndroidCommand $AdbPath @('reconnect', 'offline') 5000 | Out-Null
                Start-Sleep -Milliseconds 1000
                $probe = Invoke-AndroidCommand $AdbPath @('devices') 5000
                $visible = @()
                if ($null -ne $probe -and $probe.ExitCode -eq 0) {
                    $visible = @(Get-EmulatorDevices $probe | ForEach-Object { $_.Serial })
                }
                if ($visible.Count -eq 0) {
                    Write-Host 'Перезапускаю ADB-сервер...' -ForegroundColor Yellow
                    Invoke-AndroidCommand $AdbPath @('kill-server') 5000 | Out-Null
                    Start-Sleep -Milliseconds 700
                    Invoke-AndroidCommand $AdbPath @('start-server') 15000 | Out-Null
                    Start-Sleep -Seconds 2
                }
            }
        }
    }

    try {
        $serial = Wait-FetuEmulator -AdbPath $AdbPath -TimeoutSeconds $TimeoutSeconds -NoSnapshot:$NoSnapshot
    } catch {
        if ($_.Exception.Message -notmatch 'Не дождались|не зарегистрировался') { throw }
        # Зависший эмулятор сам не оживёт: перезапускаем в холодном режиме без битого снапшота.
        Write-Host 'Эмулятор не ответил. Перезапускаю в режиме холодного старта (без снапшота)...' -ForegroundColor Yellow
        Stop-FetuEmulatorProcesses
        Start-Sleep -Seconds 2
        $serial = Wait-FetuEmulator -AdbPath $AdbPath -TimeoutSeconds $TimeoutSeconds -NoSnapshot
    }
    if ($script:FetuEmulatorStartedByLauncher) {
        # Только что загруженный AVD ещё «оседает» после boot_completed.
        Write-Host 'Эмулятор загрузился. Даю системе 4 секунды на стабилизацию...' -ForegroundColor DarkGray
        Start-Sleep -Seconds 4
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

# Запускает `flutter run` напрямую (без буферизации stdin, чтобы работали r/R/q).
function Invoke-FetuLaunch {
    param([string]$FlutterPath, [string]$Serial)

    $global:LASTEXITCODE = $null
    & $FlutterPath run -d $Serial -t lib/main.dart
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
            Write-Host "Эмулятор $currentSerial не отвечает. Поднимаю заново..." -ForegroundColor Yellow
            try {
                $currentSerial = Ensure-FetuEmulator -AdbPath $AdbPath -Serial $currentSerial
            } catch {
                Write-Host "Не удалось поднять эмулятор: $($_.Exception.Message)" -ForegroundColor Red
                return $exitCode
            }
        }
        Write-Host "Запускаю Fetu на $currentSerial (попытка $attempt из $Attempts)..." -ForegroundColor Cyan
        $exitCode = Invoke-FetuLaunch -FlutterPath $FlutterPath -Serial $currentSerial
        if ($exitCode -eq 0) { return 0 }
        if (Test-FetuDeviceReady -AdbPath $AdbPath -Serial $currentSerial) {
            # Устройство на месте — значит упал не эмулятор, повтор ничего не даст.
            return $exitCode
        }
        Write-Host "Устройство $currentSerial пропало во время установки/запуска Fetu." -ForegroundColor Yellow
        if ($script:FetuEmulatorLogPath) { Write-Host "Лог эмулятора: $($script:FetuEmulatorLogPath)" -ForegroundColor DarkGray }
    }
    return $exitCode
}

if ($MyInvocation.InvocationName -ne '.') {
    $ErrorActionPreference = 'Stop'
    try {
        Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
        # Ядра проверяем до подъёма эмулятора: иначе вместо понятного сообщения
        # пользователь дождётся загрузки Android и увидит ошибку Gradle.
        . (Join-Path $PSScriptRoot 'android_cores.ps1')
        if (-not (Test-FetuAndroidCores)) {
            throw 'Не хватает нативных ядер Android (см. список выше).'
        }
        $adb = Get-FirstExecutablePath 'adb.exe'
        $flutter = Get-FirstExecutablePath 'flutter.bat'

        Write-Host '[1/2] Подготовка Android-эмулятора...' -ForegroundColor Cyan
        $serial = Ensure-FetuEmulator -AdbPath $adb -NoSnapshot:$ColdBoot
        Write-Host "[OK] Эмулятор готов: $serial" -ForegroundColor Green
        Write-Host ''
        Write-Host "[2/2] Сборка и запуск Fetu на $serial (hot reload: r / R / q)..." -ForegroundColor Cyan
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
