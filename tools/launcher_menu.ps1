# Интерактивное меню запуска и сборки Fetu (Windows PowerShell 5.1+, UTF-8 с BOM).
$ErrorActionPreference = 'Continue'
$ConfirmPreference = 'None'

# Включаем UTF-8 до любого вывода, чтобы смайлики и кириллица отображались корректно.
if (-not [Console]::IsOutputRedirected) {
    $null = cmd.exe /c chcp 65001
    try {
        [Console]::InputEncoding = [System.Text.UTF8Encoding]::new($false)
        [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
        [Console]::Title = 'Fetu - Быстрый запуск'
    } catch { }
}

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $ProjectRoot

# Проверка нативных ядер Android (sing-box + shoes) перед запуском и сборкой.
. (Join-Path $PSScriptRoot 'android_cores.ps1')

function Initialize-FetuEnvironment {
    $jdkPath = Join-Path $env:USERPROFILE 'jdk17\jdk17.0.21_1'
    if (Test-Path -LiteralPath $jdkPath) {
        $env:JAVA_HOME = $jdkPath
    }
    $sdkRoot = if ($env:LOCALAPPDATA) {
        Join-Path $env:LOCALAPPDATA 'Android\Sdk'
    } else {
        Join-Path $env:USERPROFILE 'AppData\Local\Android\Sdk'
    }
    $candidates = @(
        $(if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin' } else { $null }),
        'C:\flutter\bin',
        (Join-Path $sdkRoot 'platform-tools'),
        (Join-Path $sdkRoot 'emulator')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }

    $current = @($env:PATH -split ';' | Where-Object { $_ })
    $missing = @($candidates | Where-Object { $current -notcontains $_ })
    if ($missing.Count -gt 0) {
        $env:PATH = ($missing + $current) -join ';'
    }
}

function Clear-ConsoleBuffer {
    if ([Console]::IsInputRedirected) { return }
    while ([Console]::KeyAvailable) {
        $null = [Console]::ReadKey($true)
    }
}

function Wait-KeyOnError([string]$Message) {
    Write-Host ''
    Write-Host "  ❌ $Message" -ForegroundColor Red
    if ([Console]::IsInputRedirected) { return }
    Clear-ConsoleBuffer
    Write-Host '  Нажмите любую клавишу для возврата в меню...' -ForegroundColor DarkGray
    $null = [Console]::ReadKey($true)
}

function Wait-KeyToContinue {
    if ([Console]::IsInputRedirected) { return }
    Clear-ConsoleBuffer
    Write-Host ''
    Write-Host '  Нажмите любую клавишу для возврата в меню...' -ForegroundColor DarkGray
    $null = [Console]::ReadKey($true)
}

function Read-MenuChoice {
    Clear-ConsoleBuffer
    if ([Console]::IsInputRedirected) {
        $line = [Console]::ReadLine()
        if ($null -eq $line) { return '0' }
        return $line.Trim()
    }
    $key = [Console]::ReadKey($true)
    if ($key.Key -eq [ConsoleKey]::Escape) { return '0' }
    $ch = $key.KeyChar
    if ($ch -eq 'q' -or $ch -eq 'Q') { return '0' }
    return [string]$ch
}

function Find-UsbPhoneSerial {
    $output = & adb devices 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    foreach ($line in $output) {
        if ($line -match '^(\S+)\s+device$') {
            $serial = $Matches[1]
            if (-not $serial.StartsWith('emulator-')) {
                return $serial
            }
        }
    }
    return $null
}

function Show-Menu {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    Write-Host '  ========================================================' -ForegroundColor Cyan
    Write-Host '    🚀  FETU — БЫСТРЫЙ ЗАПУСК И СБОРКА' -ForegroundColor Cyan
    Write-Host '  ========================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '    📱 Android' -ForegroundColor Green
    Write-Host '      [1] 🚀 Запустить на эмуляторе' -ForegroundColor White
    Write-Host '      [2] ❄️  Холодный старт эмулятора (с нуля)' -ForegroundColor White
    Write-Host '      [3] 🔌 Установить и запустить на телефоне (USB)' -ForegroundColor White
    Write-Host ''
    Write-Host '    💻 Windows' -ForegroundColor Magenta
    Write-Host '      [4] 🖥️  Запустить на Windows (Desktop)' -ForegroundColor White
    Write-Host '      [5] ✨ Очистить и запустить на Windows' -ForegroundColor White
    Write-Host '      [6] 📦 Собрать установщик (.exe) и установить / обновить' -ForegroundColor White
    Write-Host ''
    Write-Host '    🛠️  Обслуживание' -ForegroundColor Yellow
    Write-Host '      [7] 🧹 Очистить кэш (flutter clean + pub get)' -ForegroundColor White
    Write-Host '      [8] 🔍 Показать устройства и статус эмулятора' -ForegroundColor White
    Write-Host '      [0] 👋 Выход' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  ========================================================' -ForegroundColor Cyan
    Write-Host ''
    if ([Console]::IsInputRedirected) {
        Write-Host '  👉 Нажмите цифру (0-8): ' -ForegroundColor Cyan -NoNewline
    } else {
        Write-Host '  👉 Нажмите клавишу (0-8): ' -ForegroundColor Cyan -NoNewline
    }
}

function Invoke-EmulatorLaunch([switch]$ColdBoot) {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    if ($ColdBoot) {
        Write-Host '  ❄️  Холодный старт Fetu на Android-эмуляторе...' -ForegroundColor Cyan
    } else {
        Write-Host '  🚀 Запуск Fetu на Android-эмуляторе...' -ForegroundColor Cyan
    }
    Write-Host ''

    # Ядра проверяет сам run_android_emulator.ps1 — до подъёма эмулятора.
    # Здесь повторять нельзя: получилось бы два одинаковых отчёта подряд.
    $scriptPath = Join-Path $PSScriptRoot 'run_android_emulator.ps1'
    if ($ColdBoot) {
        & $scriptPath -ColdBoot
    } else {
        & $scriptPath
    }
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        Wait-KeyOnError 'Не удалось запустить Fetu. Подробности выше и в build\_diag\emulator-*.out.log'
    }
}

function Invoke-PhoneLaunch {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    Write-Host '  🔌 Поиск подключённого телефона (USB)...' -ForegroundColor Cyan
    Write-Host ''

    if (-not (Test-FetuAndroidCores)) {
        Wait-KeyToContinue
        return
    }

    $phone = Find-UsbPhoneSerial
    if (-not $phone) {
        Write-Host '  ⚠️  Телефон не найден. Проверьте:' -ForegroundColor Yellow
        Write-Host '      1. USB-кабель подключён.'
        Write-Host '      2. Включена «Отладка по USB» в настройках разработчика.'
        Write-Host '      3. На экране телефона подтверждена отладка.'
        Write-Host ''
        & adb devices
        Wait-KeyToContinue
        return
    }

    Write-Host "  ✅ Найден телефон: $phone" -ForegroundColor Green
    Write-Host '  📦 Собираю и запускаю приложение...' -ForegroundColor Cyan
    Write-Host ''
    & flutter run -d $phone -t lib/main.dart
    if ($LASTEXITCODE -ne 0) {
        Wait-KeyOnError 'Не удалось запустить приложение на телефоне.'
    }
}

function Invoke-WindowsLaunch([switch]$Clean) {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    if ($Clean) {
        Write-Host '  ✨ Очистка и запуск Fetu на Windows...' -ForegroundColor Cyan
        Write-Host ''
        & flutter clean
        if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter clean.'; return }
        & flutter pub get
        if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter pub get.'; return }
    } else {
        Write-Host '  🖥️  Запуск Fetu на Windows...' -ForegroundColor Cyan
    }
    Write-Host ''
    & flutter run -d windows
    if ($LASTEXITCODE -ne 0) {
        Wait-KeyOnError 'Не удалось запустить Fetu на Windows.'
    }
}

function Invoke-WindowsInstallerBuild {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    $scriptPath = Join-Path $PSScriptRoot 'build_windows_installer.ps1'
    $global:LASTEXITCODE = 0
    try {
        & $scriptPath
        if ($LASTEXITCODE -ne 0) {
            Wait-KeyOnError 'Не удалось собрать установщик Fetu для Windows.'
            return
        }
    } catch {
        Wait-KeyOnError $_.Exception.Message
        return
    }
    Wait-KeyToContinue
}

function Invoke-CleanPubGet {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    Write-Host '  🧹 Очистка кэша (flutter clean + pub get)...' -ForegroundColor Cyan
    Write-Host ''
    & flutter clean
    if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter clean.'; return }
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter pub get.'; return }
    Write-Host ''
    Write-Host '  ✅ Кэш очищен, зависимости обновлены!' -ForegroundColor Green
    Start-Sleep -Seconds 2
}

function Show-DeviceDiagnostics {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    Write-Host '  🔍 Подключённые устройства и эмуляторы' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  --- flutter devices ---' -ForegroundColor DarkGray
    & flutter devices
    Write-Host ''
    Write-Host '  --- flutter emulators ---' -ForegroundColor DarkGray
    & flutter emulators
    Write-Host ''
    Write-Host '  --- adb devices ---' -ForegroundColor DarkGray
    & adb devices
    Wait-KeyToContinue
}

Initialize-FetuEnvironment

while ($true) {
    Show-Menu
    $choice = Read-MenuChoice
    Write-Host $choice

    switch ($choice) {
        '1' { Invoke-EmulatorLaunch }
        '2' { Invoke-EmulatorLaunch -ColdBoot }
        '3' { Invoke-PhoneLaunch }
        '4' { Invoke-WindowsLaunch }
        '5' { Invoke-WindowsLaunch -Clean }
        '6' { Invoke-WindowsInstallerBuild }
        '7' { Invoke-CleanPubGet }
        '8' { Show-DeviceDiagnostics }
        '0' { exit 0 }
        default {
            Write-Host ''
            Write-Host '  ⚠️  Введите цифру от 0 до 8.' -ForegroundColor Yellow
            Start-Sleep -Milliseconds 900
        }
    }
}
