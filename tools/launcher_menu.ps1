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

# Проверка нативного ядра Android (libbox.aar) перед запуском и сборкой.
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

function Show-FetuWindow {
    param([int[]]$ProcessIds)
    if (-not ('FetuWindowActivator' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class FetuWindowActivator
{
    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);
    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowTextLength(IntPtr hWnd);
    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")]
    private static extern bool ShowWindowAsync(IntPtr hWnd, int command);
    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")]
    private static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")]
    private static extern bool AllowSetForegroundWindow(uint processId);
    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool attach);
    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    private static IntPtr FindWindowForProcesses(HashSet<uint> processIds)
    {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam)
        {
            uint processId;
            GetWindowThreadProcessId(hWnd, out processId);
            if (!processIds.Contains(processId) || GetWindowTextLength(hWnd) == 0)
            {
                return true;
            }
            if (found == IntPtr.Zero)
            {
                found = hWnd;
            }
            if (IsWindowVisible(hWnd) && !IsIconic(hWnd))
            {
                found = hWnd;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static bool Activate(int[] processIds)
    {
        HashSet<uint> ids = new HashSet<uint>();
        foreach (int processId in processIds)
        {
            if (processId > 0)
            {
                ids.Add((uint)processId);
            }
        }
        IntPtr hWnd = FindWindowForProcesses(ids);
        if (hWnd == IntPtr.Zero)
        {
            return false;
        }
        uint ownerProcessId;
        GetWindowThreadProcessId(hWnd, out ownerProcessId);
        if (IsIconic(hWnd))
        {
            ShowWindowAsync(hWnd, 9);
        }
        else
        {
            ShowWindowAsync(hWnd, 5);
        }
        AllowSetForegroundWindow(ownerProcessId);
        BringWindowToTop(hWnd);
        if (SetForegroundWindow(hWnd))
        {
            return true;
        }
        IntPtr foreground = GetForegroundWindow();
        uint foregroundProcessId;
        uint foregroundThread = GetWindowThreadProcessId(foreground, out foregroundProcessId);
        uint currentThread = GetCurrentThreadId();
        if (foregroundThread != 0 && foregroundThread != currentThread &&
            AttachThreadInput(foregroundThread, currentThread, true))
        {
            BringWindowToTop(hWnd);
            bool activated = SetForegroundWindow(hWnd);
            AttachThreadInput(foregroundThread, currentThread, false);
            return activated;
        }
        return false;
    }
}
'@
    }
    return [FetuWindowActivator]::Activate($ProcessIds)
}

function Show-RunningFetu {
    $running = @(Get-Process -Name fetu -ErrorAction SilentlyContinue)
    if ($running.Count -eq 0) { return $false }

    Write-Host ''
    Write-Host '  ℹ️  Fetu уже запущен — открываю существующее окно.' -ForegroundColor DarkCyan
    $paths = @($running | Where-Object { $_.Path } | Select-Object -ExpandProperty Path -Unique)
    if ($paths.Count -gt 0) {
        Write-Host ("     " + ($paths -join '; ')) -ForegroundColor DarkGray
    }
    $ids = [int[]]@($running | ForEach-Object { $_.Id })
    if (Show-FetuWindow -ProcessIds $ids) {
        Write-Host '  ✅ Окно Fetu открыто.' -ForegroundColor DarkGreen
    } else {
        Write-Host '  ⚠️  Окно не удалось показать автоматически — откройте Fetu из трея.' -ForegroundColor DarkYellow
    }
    Write-Host '  Чтобы запустить сборку из этой папки, завершите Fetu через трей → «Выход» и повторите.' -ForegroundColor DarkGray
    return $true
}

function Show-Menu {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    Write-Host '  ========================================================' -ForegroundColor DarkCyan
    Write-Host '    🚀  FETU — БЫСТРЫЙ ЗАПУСК И СБОРКА' -ForegroundColor DarkCyan
    Write-Host '  ========================================================' -ForegroundColor DarkCyan
    Write-Host ''
    Write-Host '    📱 Android' -ForegroundColor DarkGreen
    Write-Host '      [1] 🚀 Запустить на эмуляторе'
    Write-Host '      [2] ❄️  Холодный старт эмулятора (с нуля)'
    Write-Host '      [3] 🔌 Установить и запустить на телефоне (USB)'
    Write-Host ''
    Write-Host '    💻 Windows' -ForegroundColor DarkMagenta
    Write-Host '      [4] 🖥️  Запустить на Windows (Desktop)'
    Write-Host '      [5] ✨ Очистить и запустить на Windows'
    Write-Host '      [6] 📦 Собрать установщик (.exe) и установить / обновить'
    Write-Host ''
    Write-Host '    🛠️  Обслуживание' -ForegroundColor DarkYellow
    Write-Host '      [7] 🧹 Очистить кэш (flutter clean + pub get)'
    Write-Host '      [8] 🔍 Показать устройства и статус эмулятора'
    Write-Host '      [0] 👋 Выход' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  ========================================================' -ForegroundColor DarkCyan
    Write-Host ''
    if ([Console]::IsInputRedirected) {
        Write-Host '  👉 Нажмите цифру (0-8): ' -ForegroundColor DarkCyan -NoNewline
    } else {
        Write-Host '  👉 Нажмите клавишу (0-8): ' -ForegroundColor DarkCyan -NoNewline
    }
}

function Invoke-EmulatorLaunch([switch]$ColdBoot) {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    if ($ColdBoot) {
        Write-Host '  ❄️  Холодный старт Fetu на Android-эмуляторе...' -ForegroundColor DarkCyan
    } else {
        Write-Host '  🚀 Запуск Fetu на Android-эмуляторе...' -ForegroundColor DarkCyan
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
    Write-Host '  🔌 Поиск подключённого телефона (USB)...' -ForegroundColor DarkCyan
    Write-Host ''

    if (-not (Test-FetuAndroidCores)) {
        Wait-KeyToContinue
        return
    }

    $phone = Find-UsbPhoneSerial
    if (-not $phone) {
        Write-Host '  ⚠️  Телефон не найден. Проверьте:' -ForegroundColor DarkYellow
        Write-Host '      1. USB-кабель подключён.'
        Write-Host '      2. Включена «Отладка по USB» в настройках разработчика.'
        Write-Host '      3. На экране телефона подтверждена отладка.'
        Write-Host ''
        & adb devices
        Wait-KeyToContinue
        return
    }

    Write-Host "  ✅ Найден телефон: $phone" -ForegroundColor DarkGreen
    Write-Host '  📦 Собираю и запускаю приложение...' -ForegroundColor DarkCyan
    Write-Host ''
    & flutter run -d $phone -t lib/main.dart
    if ($LASTEXITCODE -ne 0) {
        Wait-KeyOnError 'Не удалось запустить приложение на телефоне.'
    }
}

function Invoke-WindowsLaunch([switch]$Clean) {
    if (Show-RunningFetu) { return }
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    if ($Clean) {
        Write-Host '  ✨ Очистка и запуск Fetu на Windows...' -ForegroundColor DarkCyan
        Write-Host ''
        & flutter clean
        if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter clean.'; return }
        & flutter pub get
        if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter pub get.'; return }
    } else {
        Write-Host '  🖥️  Запуск Fetu на Windows...' -ForegroundColor DarkCyan
    }
    Write-Host ''
    & flutter run -d windows
    $runCode = $LASTEXITCODE
    if ($runCode -ne 0) {
        $runningFetu = @(Get-Process -Name fetu -ErrorAction SilentlyContinue)
        if ($runningFetu.Count -gt 0) {
            Write-Host ''
            Write-Host '  ⚠️  Отладчик не подключился, но Fetu уже запущен.' -ForegroundColor DarkYellow
            $ids = [int[]]@($runningFetu | ForEach-Object { $_.Id })
            if (Show-FetuWindow -ProcessIds $ids) {
                Write-Host '  ✅ Окно Fetu открыто.' -ForegroundColor DarkGreen
            }
            return
        }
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
    Write-Host '  🧹 Очистка кэша (flutter clean + pub get)...' -ForegroundColor DarkCyan
    Write-Host ''
    & flutter clean
    if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter clean.'; return }
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { Wait-KeyOnError 'Ошибка flutter pub get.'; return }
    Write-Host ''
    Write-Host '  ✅ Кэш очищен, зависимости обновлены!' -ForegroundColor DarkGreen
    Start-Sleep -Seconds 2
}

function Show-DeviceDiagnostics {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Write-Host ''
    Write-Host '  🔍 Подключённые устройства и эмуляторы' -ForegroundColor DarkCyan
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
            Write-Host '  ⚠️  Введите цифру от 0 до 8.' -ForegroundColor DarkYellow
            Start-Sleep -Milliseconds 900
        }
    }
}
