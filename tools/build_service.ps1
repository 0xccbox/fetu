# Собирает fetu-service и кладёт его вместе с sing-box в service/dist/<os>-<arch>/.
# Примеры:  tools/build_service.ps1            (Windows amd64)
#           tools/build_service.ps1 -Os linux -Arch arm64
param(
    [string]$Os = 'windows',
    [string]$Arch = 'amd64'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root "service\dist\$Os-$Arch"
New-Item -ItemType Directory -Force (Join-Path $out 'core') | Out-Null

$exeName = if ($Os -eq 'windows') { 'fetu-service.exe' } else { 'fetu-service' }
Push-Location (Join-Path $root 'service')
try {
    $env:GOOS = $Os
    $env:GOARCH = $Arch
    $env:CGO_ENABLED = '0'
    & go build -trimpath -ldflags '-s -w' -o (Join-Path $out $exeName) .
    if ($LASTEXITCODE -ne 0) { throw 'go build завершился с ошибкой.' }
} finally {
    Remove-Item Env:GOOS, Env:GOARCH, Env:CGO_ENABLED -ErrorAction SilentlyContinue
    Pop-Location
}

if ($Os -eq 'windows' -and $Arch -eq 'amd64') {
    $core = Join-Path $root 'windows\core'
    if (-not (Test-Path (Join-Path $core 'sing-box.exe'))) {
        & (Join-Path $PSScriptRoot 'fetch_singbox_windows.ps1')
    }
    Copy-Item (Join-Path $core '*') (Join-Path $out 'core') -Force
} else {
    Write-Host "Положите sing-box для $Os-$Arch в $out\core\ (скачивание только для Windows)."
}
Write-Host "Готово: $out"
