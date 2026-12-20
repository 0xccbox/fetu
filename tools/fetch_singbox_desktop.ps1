# Скачивает официальный бинарник Leadaxe/sing-box-lx для Windows, Linux или macOS с проверкой SHA-256.
# Пример: tools/fetch_singbox_desktop.ps1 -Os linux -Arch amd64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [ValidatePattern('\A[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\z')]
    [string]$Version = '1.14.10-lx.57',
    [string]$OutDir = '',
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$Sha256,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

# Официальные контрольные суммы релизов Leadaxe/sing-box-lx v1.14.10-lx.57.
$knownHashes = @{
    'windows-amd64' = 'df74fd5d478d1aa2aaee9cea34822371a8be7d4d07d3dc35317ae905e5b14451'
    'windows-arm64' = '62310b225f9e250de0cd7d5938dad03e289846370497a37289f6105b4e2e7b7c'
    'linux-amd64'   = 'bb48674d408cc0b459e09f78cd173c9e15b3849db5c1f64a0fdd087f6eaf27d1'
    'linux-arm64'   = 'aa9e2dd7f2f80dbb6afe3b6d1e0b1efead4cb1a411f95c4399c8b77e0ae92dd5'
    'darwin-amd64'  = '3abf0a50bfa22a9388cb68cd224bb3e61e30b4124159fc2fd9d0f18db5d3ea3e'
    'darwin-arm64'  = '75ed8082c3e7db82e99c9b71c94f68148c7fc5da099195518db6a57dd31e1d2c'
}

$key = "$Os-$Arch"
if (-not $Sha256) {
    if ($Version -ne '1.14.10-lx.57' -or -not $knownHashes.ContainsKey($key)) {
        throw "Не задан -Sha256 для $key версии $Version."
    }
    $Sha256 = $knownHashes[$key]
}

$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) {
    $OutDir = Join-Path $root "$Os\core"
}

$binName = if ($Os -eq 'windows') { 'sing-box.exe' } else { 'sing-box' }
$destBin = Join-Path $OutDir $binName

# Windows amd64 v1.14.10-lx.57, извлечено из архива с SHA-256 выше.
$windowsFiles = if ($key -eq 'windows-amd64' -and $Version -eq '1.14.10-lx.57' -and $Sha256 -eq $knownHashes[$key]) {
    @{
        'sing-box.exe' = 'c5c9edb8db0e08ca250c938ef0026e7d57397ba49927957617b1e21f0f174fdc'
        'libcronet.dll' = '605af9efeb8daeab3926f6c3f34e0f075edf31645e2952be2e2a5dca13a97fc2'
    }
}

function Test-WindowsFiles([string]$Directory) {
    foreach ($file in $windowsFiles.Keys) {
        $path = Join-Path $Directory $file
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
            (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $windowsFiles[$file]) {
            return $false
        }
    }
    return $true
}

if ($windowsFiles -and (Test-WindowsFiles $OutDir)) {
    Write-Host "Хеши sing-box $Version проверены: $OutDir"
    return
}
if ($VerifyOnly) {
    throw "Не удалось подтвердить SHA-256 файлов sing-box $Version в $OutDir."
}

$ext = if ($Os -eq 'windows') { 'zip' } else { 'tar.gz' }
$name = "sing-box-$Version-$key"
$url = "https://github.com/Leadaxe/sing-box-lx/releases/download/v$Version/$name.$ext"
$tempDir = Join-Path ([IO.Path]::GetTempPath()) "fetu-singbox-$([Guid]::NewGuid())"
New-Item -ItemType Directory -Path $tempDir | Out-Null
try {
    $archive = Join-Path $tempDir "$name.$ext"
    Write-Host "Скачиваю $url"
    $curl = Get-Command curl -CommandType Application -ErrorAction Stop | Select-Object -First 1 -ExpandProperty Source
    & $curl -L --fail --connect-timeout 20 --max-time 600 -o $archive $url
    if ($LASTEXITCODE -ne 0) { throw "Не удалось скачать $url." }

    $actual = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
    if ($actual -ne $Sha256) {
        throw "SHA-256 архива не совпал: ожидался $Sha256, получен $actual."
    }

    if ($ext -eq 'zip') {
        Expand-Archive -LiteralPath $archive -DestinationPath $tempDir
    } else {
        & tar -xzf $archive -C $tempDir
        if ($LASTEXITCODE -ne 0) { throw "Не удалось распаковать $archive." }
    }

    $unpack = Join-Path $tempDir $name
    $sourceBin = Join-Path $unpack $binName
    if (-not (Test-Path -LiteralPath $sourceBin -PathType Leaf)) {
        throw "В архиве не найден ${binName}: $sourceBin"
    }
    if ($windowsFiles -and -not (Test-WindowsFiles $unpack)) {
        throw 'SHA-256 распакованных файлов Windows не совпали с закреплёнными значениями.'
    }

    New-Item -ItemType Directory -Force $OutDir | Out-Null
    if ($Os -eq 'windows') {
        $dll = Join-Path $unpack 'libcronet.dll'
        $destDll = Join-Path $OutDir 'libcronet.dll'
        if (Test-Path -LiteralPath $dll -PathType Leaf) {
            Copy-Item -LiteralPath $dll -Destination $destDll -Force
        } elseif (Test-Path -LiteralPath $destDll) {
            throw "Проверьте содержимое ${OutDir}: в новом архиве нет libcronet.dll."
        }
    }
    Copy-Item -LiteralPath $sourceBin -Destination $destBin -Force
    if ($windowsFiles -and -not (Test-WindowsFiles $OutDir)) {
        throw 'SHA-256 установленных файлов Windows не совпали с закреплёнными значениями.'
    }
    Write-Host "Готово: $destBin"
} finally {
    Remove-Item -LiteralPath $tempDir -Recurse -Force
}
