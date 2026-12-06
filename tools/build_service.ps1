# Собирает fetu-service и кладёт его вместе с sing-box в service/dist/<os>-<arch>/.
# Примеры:  tools/build_service.ps1                       (Windows amd64)
#           tools/build_service.ps1 -Os linux -Arch amd64
#           tools/build_service.ps1 -Os darwin -Arch arm64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [switch]$SkipCore
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root "service\dist\$Os-$Arch"
$outCore = Join-Path $out 'core'
New-Item -ItemType Directory -Force $outCore | Out-Null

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

if (-not $SkipCore) {
    $fetchParams = @{
        Os   = $Os
        Arch = $Arch
    }
    if ($Os -ne 'windows' -or $Arch -ne 'amd64') {
        $fetchParams['OutDir'] = $outCore
    }
    & (Join-Path $PSScriptRoot 'fetch_singbox_desktop.ps1') @fetchParams
    if ($LASTEXITCODE -ne 0) { throw 'fetch_singbox_desktop.ps1 завершился с ошибкой.' }
    if ($Os -eq 'windows' -and $Arch -eq 'amd64') {
        Copy-Item (Join-Path $root 'windows\core\*') $outCore -Force
    }
}
Write-Host "Готово: $out"
