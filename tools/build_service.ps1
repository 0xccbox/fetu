# Builds fetu-service and its selected modules into service/dist/<os>-<arch>/.
# Examples: tools/build_service.ps1                         (Windows amd64)
#           tools/build_service.ps1 -Os linux -Arch amd64
#           tools/build_service.ps1 -Os windows -WithShoes
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [switch]$SkipCore,
    [switch]$WithShoes
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root "service\dist\$Os-$Arch"
$outCore = Join-Path $out 'core'
New-Item -ItemType Directory -Force $outCore | Out-Null

$exeName = if ($Os -eq 'windows') { 'fetu-service.exe' } else { 'fetu-service' }
$linkerFlags = '-s -w'
if ($WithShoes) {
    if ($Os -eq 'darwin') { throw 'The desktop shoes module currently targets Windows and Linux.' }
    $shoesDir = Join-Path $outCore 'shoes'
    & (Join-Path $PSScriptRoot 'build_shoes_desktop.ps1') -Os $Os -Arch $Arch -OutDir $shoesDir
    $shoesExe = if ($Os -eq 'windows') { 'shoes.exe' } else { 'shoes' }
    $shoesHash = (Get-FileHash -LiteralPath (Join-Path $shoesDir $shoesExe) -Algorithm SHA256).Hash.ToLowerInvariant()
    $linkerFlags += " -X main.shoesCoreSHA256=$shoesHash"
}

Push-Location (Join-Path $root 'service')
try {
    $env:GOOS = $Os
    $env:GOARCH = $Arch
    $env:CGO_ENABLED = '0'
    & go build -trimpath -ldflags $linkerFlags -o (Join-Path $out $exeName) .
    if ($LASTEXITCODE -ne 0) { throw 'Go service build failed.' }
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
    if ($Os -eq 'windows' -and $Arch -eq 'amd64') {
        Copy-Item (Join-Path $root 'windows\core\*') $outCore -Force
    }
}
Write-Host "Service output: $out"
