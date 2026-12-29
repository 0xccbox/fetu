# Сборка релизного установщика Fetu для Windows (.exe через Inno Setup 6)
# с предложением сразу установить или обновить приложение на текущем ПК.
param(
    [switch]$NoPrompt,
    [switch]$SkipService,
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $ProjectRoot

function Get-PubspecVersionInfo {
    $line = Get-Content -LiteralPath 'pubspec.yaml' | Where-Object { $_ -match '^version:\s*' } | Select-Object -First 1
    if (-not $line) { throw 'Не найдена строка version в pubspec.yaml.' }
    $raw = ($line -replace '^version:\s*', '').Trim()
    $parts = $raw.Split('+')
    $ver = $parts[0].Trim()
    $build = if ($parts.Length -gt 1 -and $parts[1].Trim()) { $parts[1].Trim() } else { '1' }
    return [pscustomobject]@{
        Version     = $ver
        BuildNumber = $build
    }
}

function Find-InnoSetupCompiler {
    $cmd = Get-Command iscc -ErrorAction SilentlyContinue
    if ($cmd -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
        return $cmd.Source
    }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
        (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
    )
    foreach ($path in $candidates) {
        if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) {
            return $path
        }
    }
    return $null
}

function Ensure-InnoSetupCompiler {
    $iscc = Find-InnoSetupCompiler
    if ($iscc) { return [string]$iscc }

    Write-Host '  ℹ️  Inno Setup 6 (ISCC.exe) не найден. Пытаюсь установить автоматически...' -ForegroundColor Yellow
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if ($winget) {
        & $winget.Source install --id JRSoftware.InnoSetup --exact --accept-package-agreements --accept-source-agreements | Out-Host
        $iscc = Find-InnoSetupCompiler
        if ($iscc) { return [string]$iscc }
    }

    $choco = Get-Command choco -ErrorAction SilentlyContinue
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
    if ($choco -and $isAdmin) {
        & $choco.Source install innosetup -y --no-progress | Out-Host
        $iscc = Find-InnoSetupCompiler
        if ($iscc) { return [string]$iscc }
    }

    throw 'Не удалось автоматически найти или установить Inno Setup 6 (ISCC.exe). Установите: winget install JRSoftware.InnoSetup'
}

function Find-InstalledFetu {
    $roots = @(
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    return Get-ItemProperty $roots -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match '^Fetu(\s|$)' } |
        Select-Object -First 1 DisplayName, DisplayVersion, InstallLocation
}

function Stop-RunningInstalledFetu([string]$InstallDir) {
    if (-not $InstallDir) { return }
    $normalized = $InstallDir.TrimEnd('\').ToLowerInvariant()
    $procs = Get-Process -Name 'fetu', 'sing-box', 'olcrtc', 'stormdns' -ErrorAction SilentlyContinue
    foreach ($proc in $procs) {
        try {
            $exePath = $proc.MainModule.FileName
            if (-not $exePath) { continue }
            if ($exePath.ToLowerInvariant().StartsWith($normalized)) {
                Write-Host "  ⏳ Закрываю запущенный процесс $($proc.ProcessName) (PID $($proc.Id)) для обновления..." -ForegroundColor Yellow
                if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
                    $null = $proc.CloseMainWindow()
                    $null = $proc.WaitForExit(2000)
                }
                if (-not $proc.HasExited) {
                    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
                    $null = $proc.WaitForExit(2000)
                }
            }
        } catch { }
    }
}

function Read-YesNoAnswer([string]$PromptText) {
    Write-Host "  $PromptText " -ForegroundColor Cyan -NoNewline
    if ([Console]::IsInputRedirected) {
        $line = [Console]::ReadLine()
        if ($null -eq $line -or $line.Trim() -eq '') { return $true }
        return $line.Trim() -match '^(y|yes|д|да|1)$'
    }
    while ([Console]::KeyAvailable) { $null = [Console]::ReadKey($true) }
    while ($true) {
        $key = [Console]::ReadKey($true)
        if ($key.Key -eq [ConsoleKey]::Enter -or $key.Key -eq [ConsoleKey]::Spacebar) {
            Write-Host 'Да' -ForegroundColor Green
            return $true
        }
        if ($key.Key -eq [ConsoleKey]::Escape) {
            Write-Host 'Нет' -ForegroundColor DarkGray
            return $false
        }
        $ch = [string]$key.KeyChar
        if ($ch -match '^[yYдД]$') {
            Write-Host 'Да' -ForegroundColor Green
            return $true
        }
        if ($ch -match '^[nNтТнН]$') {
            Write-Host 'Нет' -ForegroundColor DarkGray
            return $false
        }
    }
}

try {
    $serviceDist = 'service\dist\windows-amd64'
    $serviceExe = Join-Path $serviceDist 'fetu-service.exe'

    $verInfo = Get-PubspecVersionInfo
    $appVersion = $verInfo.Version
    $buildNumber = $verInfo.BuildNumber

    Write-Host ''
    Write-Host "  📦 Сборка установщика Fetu v$appVersion (сборка $buildNumber)..." -ForegroundColor Cyan
    Write-Host ''

    Write-Host '  [1/5] 🔍 Проверка ядра sing-box и Inno Setup 6...' -ForegroundColor Gray
    & (Join-Path $PSScriptRoot 'fetch_singbox_windows.ps1')
    $iscc = Ensure-InnoSetupCompiler
    Write-Host "        ISCC: $iscc" -ForegroundColor DarkGray

    Write-Host '  [2/5] ⚙️  Подготовка службы Windows (fetu-service.exe)...' -ForegroundColor Gray
    $go = Get-Command go -ErrorAction SilentlyContinue
    if (!$SkipService -and $null -ne $go -and (Test-Path -LiteralPath 'service\go.mod' -PathType Leaf)) {
        $withService = $true
        & (Join-Path $PSScriptRoot 'build_service.ps1') -Os windows -Arch amd64 -SkipCore
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать fetu-service.exe.' }
    } else {
        $withService = $false
        Write-Host '        Go не найден или сборка службы пропущена — продолжится standalone-режим.' -ForegroundColor DarkGray
    }

    if ($Clean) {
        Write-Host '  [2.5/5] 🧹 Очистка кэша перед релизной сборкой...' -ForegroundColor Gray
        & flutter clean
        if ($LASTEXITCODE -ne 0) { throw 'Ошибка flutter clean.' }
    }

    Write-Host '  [3/5] 🔨 Сборка Flutter Windows Release (с обфускацией и split-debug-info)...' -ForegroundColor Gray
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Ошибка flutter pub get.' }

    $symbolsDir = 'build\symbols\windows'
    New-Item -ItemType Directory -Force -Path $symbolsDir | Out-Null
    & flutter build windows --release --no-pub --obfuscate "--split-debug-info=$symbolsDir" "--build-name=$appVersion" "--build-number=$buildNumber"
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать Windows Release.' }

    $bundleDir = 'build\windows\x64\runner\Release'
    if ($null -ne $go) {
        $modulesDir = 'build\transport-modules\windows-amd64'
        & (Join-Path $PSScriptRoot 'build_transport_modules.ps1') -Os windows -Arch amd64 -OutDir $modulesDir
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать модули OlcRTC/StormDNS.' }
        $bundleModules = Join-Path $bundleDir 'modules'
        New-Item -ItemType Directory -Force -Path $bundleModules | Out-Null
        Copy-Item -LiteralPath (Join-Path $modulesDir 'olcrtc.exe'), (Join-Path $modulesDir 'stormdns.exe') -Destination $bundleModules -Force
        Copy-Item -LiteralPath 'NOTICE' -Destination $bundleDir -Force
        $licensesDir = Join-Path $bundleDir 'licenses'
        New-Item -ItemType Directory -Force -Path $licensesDir | Out-Null
        Copy-Item -Path 'assets\licenses\*' -Destination $licensesDir -Force
    } else {
        Write-Host '  ⚠️  Go не найден — модули OlcRTC/StormDNS не будут включены в установщик.' -ForegroundColor Yellow
    }
    if ($withService) {
        $svcOut = Join-Path $bundleDir 'service'
        $serviceCore = Join-Path $svcOut 'core'
        New-Item -ItemType Directory -Force -Path $serviceCore | Out-Null
        Copy-Item -LiteralPath $serviceExe -Destination $svcOut -Force
        Copy-Item -LiteralPath 'windows\core\sing-box.exe', 'windows\core\libcronet.dll' -Destination $serviceCore -Force
    }

    Write-Host '  [4/5] 📦 Компиляция установщика (.exe)...' -ForegroundColor Gray
    New-Item -ItemType Directory -Force -Path 'release-assets' | Out-Null
    $setupBase = "Fetu-v$appVersion-windows-x64-setup"
    $innoArgs = @("/DAppVersion=$appVersion", "/DOutputBase=$setupBase")
    if (!$withService) { $innoArgs += '/DSkipVpnService=1' }
    & $iscc @innoArgs 'windows\packaging\fetu_setup.iss'
    if ($LASTEXITCODE -ne 0) { throw "ISCC завершился с кодом $LASTEXITCODE." }

    $setupPath = (Resolve-Path -LiteralPath "release-assets\$setupBase.exe").Path
    $setupHash = (Get-FileHash -LiteralPath $setupPath -Algorithm SHA256).Hash.ToLowerInvariant()
    "$setupHash  $(Split-Path -Leaf $setupPath)" | Out-File -FilePath "$setupPath.sha256" -Encoding ascii
    $sizeMb = [math]::Round((Get-Item -LiteralPath $setupPath).Length / 1MB, 1)

    Write-Host ''
    Write-Host '  [5/5] ✅ Установщик готов!' -ForegroundColor Green
    Write-Host "        Файл    : $setupPath ($sizeMb МБ)" -ForegroundColor White
    Write-Host "        SHA-256 : $setupHash" -ForegroundColor DarkGray
    Write-Host ''

    if ($NoPrompt) { return }

    $installed = Find-InstalledFetu
    if ($installed) {
        Write-Host "  🔄 Обнаружена установленная версия: $($installed.DisplayName) ($($installed.InstallLocation))" -ForegroundColor Yellow
        $prompt = "Обновить до Fetu v$appVersion сейчас? [Enter/Д — да, N — нет]:"
    } else {
        $prompt = "Установить Fetu v$appVersion на этот компьютер сейчас? [Enter/Д — да, N — нет]:"
    }

    if (Read-YesNoAnswer $prompt) {
        $isLowIl = & whoami /groups 2>$null | Select-String 'S-1-16-4096'
        if ($isLowIl) {
            throw 'Терминал запущен с низким уровнем целостности (Low IL, песочница IDE). Откройте run_app.bat обычным двойным кликом в Проводнике.'
        }
        if ($installed -and $installed.InstallLocation) {
            Stop-RunningInstalledFetu $installed.InstallLocation
        }
        # Папка репозитория может иметь метку Low Mandatory Level (от IDE-песочницы),
        # из-за чего запуск .exe прямо из release-assets блокирует запись в %TEMP% (Error 5).
        # Копия в %TEMP%\FetuSetup наследует стандартный Medium IL для корректной работы мастера.
        $stageDir = Join-Path $env:TEMP 'FetuSetup'
        New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
        $launchPath = Join-Path $stageDir (Split-Path -Leaf $setupPath)
        # Потоковое копирование создаёт новый файл в %TEMP% без переноса NTFS SACL (Low Mandatory Level).
        $srcStream = [System.IO.File]::OpenRead($setupPath)
        try {
            $dstStream = [System.IO.File]::Create($launchPath)
            try {
                $srcStream.CopyTo($dstStream)
            } finally {
                $dstStream.Dispose()
            }
        } finally {
            $srcStream.Dispose()
        }
        Write-Host '  🚀 Запускаю мастер установки...' -ForegroundColor Cyan
        try {
            $proc = Start-Process -FilePath $launchPath -PassThru
            if ($proc) {
                $proc.WaitForExit()
                if ($proc.ExitCode -eq 0) {
                    Write-Host '  ✅ Установка / обновление успешно завершено!' -ForegroundColor Green
                } elseif ($proc.ExitCode -eq 2) {
                    Write-Host '  ℹ️  Установка отменена пользователем.' -ForegroundColor Yellow
                } else {
                    Write-Host "  ⚠️  Установщик завершился с кодом $($proc.ExitCode)." -ForegroundColor Yellow
                }
            }
        } finally {
            Remove-Item -LiteralPath $launchPath -Force -ErrorAction SilentlyContinue
        }
    } else {
        & explorer.exe "/select,`"$setupPath`""
        Write-Host '  📁 Открыта папка с готовым установщиком.' -ForegroundColor Cyan
    }
} finally {
    Pop-Location
}
