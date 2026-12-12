# Бенчмарк: сравнение скорости shoes vs sing-box на реальных серверах.
# Usage: .\tools\benchmark_cores.ps1 [-TestUrl "https://proof.ovh.net/files/1Mb.dat"] [-SizeMB 1]
param(
    [string]$TestUrl = "https://proof.ovh.net/files/1Mb.dat",
    [int]$SizeMB = 1,
    [switch]$SkipShoes,
    [switch]$SkipSingBox
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$shoesExe = Join-Path $root "service\dist\windows-amd64\core\shoes\shoes.exe"
$singboxExe = Join-Path $root "windows\core\sing-box.exe"
$stage0 = Join-Path $PSScriptRoot "shoes_stage0"

# Проверка бинарников
if (-not (Test-Path $shoesExe)) { Write-Error "shoes.exe not found: $shoesExe"; exit 1 }
if (-not (Test-Path $singboxExe)) { Write-Error "sing-box.exe not found: $singboxExe"; exit 1 }

# Протоколы для тестирования: [имя, shoes_yaml, singbox_json, shoes_port, singbox_port]
$protocols = @(
    @{ Name="Reality"; ShoesYaml="01_reality_vision.yaml"; SingboxJson="singbox_reality.json"; ShoesPort=10801; SingboxPort=10810 },
    @{ Name="Hysteria2"; ShoesYaml="02_hysteria2.yaml"; SingboxJson="singbox_hysteria2.json"; ShoesPort=10802; SingboxPort=10811 },
    @{ Name="AnyTLS"; ShoesYaml="04_anytls.yaml"; SingboxJson="singbox_anytls.json"; ShoesPort=10804; SingboxPort=10812 }
)

function Wait-ForPort {
    param([int]$Port, [int]$TimeoutSec = 15)
    $start = Get-Date
    while (((Get-Date) - $start).TotalSeconds -lt $TimeoutSec) {
        try {
            $tcp = New-Object System.Net.Sockets.TcpClient
            $tcp.Connect("127.0.0.1", $Port)
            $tcp.Close()
            return $true
        } catch { Start-Sleep -Milliseconds 200 }
    }
    return $false
}

function Measure-Download {
    param([int]$Port, [string]$Url, [int]$SizeMB)
    try {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $bytes = curl.exe -s -o NUL -w "%{size_download}" --max-time 60 --socks5-hostname "127.0.0.1:$Port" $Url
        $sw.Stop()
        $bytesDownloaded = [long]$bytes
        $seconds = $sw.Elapsed.TotalSeconds
        $mbps = if ($seconds -gt 0) { [math]::Round(($bytesDownloaded / 1MB) / $seconds * 8, 2) } else { 0 }
        return @{ Success=$true; Mbps=$mbps; Seconds=[math]::Round($seconds, 2); Bytes=$bytesDownloaded }
    } catch {
        return @{ Success=$false; Mbps=0; Seconds=0; Bytes=0; Error=$_.Exception.Message }
    }
}

function Start-CoreProcess {
    param([string]$Exe, [string]$Config, [string]$Type)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    if ($Type -eq "shoes") {
        $psi.Arguments = $Config
    } else {
        $psi.Arguments = "run -c `"$Config`""
    }
    $proc = [System.Diagnostics.Process]::Start($psi)
    return $proc
}

Write-Host "`n=== Бенчмарк: shoes vs sing-box ===" -ForegroundColor Cyan
Write-Host "Тестовый URL: $TestUrl (${SizeMB} MB)"
Write-Host "shoes: $shoesExe"
Write-Host "sing-box: $singboxExe`n"

$results = @()

foreach ($proto in $protocols) {
    Write-Host "--- $($proto.Name) ---" -ForegroundColor Yellow
    
    $shoesCfg = Join-Path $stage0 "filled\$($proto.ShoesYaml)"
    $singboxCfg = Join-Path $stage0 $proto.SingboxJson
    
    if (-not (Test-Path $shoesCfg)) { Write-Host "  SKIP: $shoesCfg not found"; continue }
    if (-not (Test-Path $singboxCfg)) { Write-Host "  SKIP: $singboxCfg not found"; continue }
    
    $shoesProc = $null
    $singboxProc = $null
    $shoesResult = @{ Success=$false; Mbps=0; Seconds=0 }
    $singboxResult = @{ Success=$false; Mbps=0; Seconds=0 }
    
    try {
        # Запуск shoes
        if (-not $SkipShoes) {
            Write-Host "  Запуск shoes (port $($proto.ShoesPort))..."
            $shoesProc = Start-CoreProcess -Exe $shoesExe -Config $shoesCfg -Type "shoes"
            if (Wait-ForPort -Port $proto.ShoesPort) {
                Write-Host "  shoes готов, тестирование..."
                $shoesResult = Measure-Download -Port $proto.ShoesPort -Url $TestUrl -SizeMB $SizeMB
                if ($shoesResult.Success) {
                    Write-Host "  shoes: $($shoesResult.Mbps) Мбит/с ($($shoesResult.Seconds) с)" -ForegroundColor Green
                } else {
                    Write-Host "  shoes: ОШИБКА - $($shoesResult.Error)" -ForegroundColor Red
                }
            } else {
                Write-Host "  shoes: порт не открылся за 15 с" -ForegroundColor Red
            }
        }
        
        # Запуск sing-box
        if (-not $SkipSingBox) {
            Write-Host "  Запуск sing-box (port $($proto.SingboxPort))..."
            $singboxProc = Start-CoreProcess -Exe $singboxExe -Config $singboxCfg -Type "singbox"
            if (Wait-ForPort -Port $proto.SingboxPort) {
                Write-Host "  sing-box готов, тестирование..."
                $singboxResult = Measure-Download -Port $proto.SingboxPort -Url $TestUrl -SizeMB $SizeMB
                if ($singboxResult.Success) {
                    Write-Host "  sing-box: $($singboxResult.Mbps) Мбит/с ($($singboxResult.Seconds) с)" -ForegroundColor Green
                } else {
                    Write-Host "  sing-box: ОШИБКА - $($singboxResult.Error)" -ForegroundColor Red
                }
            } else {
                Write-Host "  sing-box: порт не открылся за 15 с" -ForegroundColor Red
            }
        }
        
        # Сравнение
        if ($shoesResult.Success -and $singboxResult.Success) {
            $diff = $shoesResult.Mbps - $singboxResult.Mbps
            $diffPct = if ($singboxResult.Mbps -gt 0) { [math]::Round($diff / $singboxResult.Mbps * 100, 1) } else { 0 }
            $winner = if ($diff -gt 0) { "shoes +$diffPct%" } elseif ($diff -lt 0) { "sing-box +$([math]::Abs($diffPct))%" } else { "равно" }
            Write-Host "  Разница: $winner" -ForegroundColor Cyan
        }
        
        $results += [PSCustomObject]@{
            Protocol = $proto.Name
            Shoes_Mbps = if ($shoesResult.Success) { $shoesResult.Mbps } else { "FAIL" }
            Shoes_Sec = if ($shoesResult.Success) { $shoesResult.Seconds } else { "-" }
            SingBox_Mbps = if ($singboxResult.Success) { $singboxResult.Mbps } else { "FAIL" }
            SingBox_Sec = if ($singboxResult.Success) { $singboxResult.Seconds } else { "-" }
        }
        
    } finally {
        # Завершение процессов
        if ($shoesProc) { try { $shoesProc.Kill(); $shoesProc.WaitForExit(3000) } catch {} }
        if ($singboxProc) { try { $singboxProc.Kill(); $singboxProc.WaitForExit(3000) } catch {} }
        Start-Sleep -Milliseconds 500
    }
}

Write-Host "`n=== Итоги ===" -ForegroundColor Cyan
$results | Format-Table -AutoSize

# Сохранение результатов
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$csvPath = Join-Path $PSScriptRoot "bench-results\core-benchmark-$timestamp.csv"
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $csvPath) | Out-Null
$results | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8
Write-Host "Результаты сохранены: $csvPath" -ForegroundColor Gray
