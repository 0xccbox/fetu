# Скачивает официальный бинарник Leadaxe/sing-box-lx для Windows, Linux или macOS с проверкой SHA-256.
# Пример: tools/fetch_singbox_desktop.ps1 -Os linux -Arch amd64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [ValidatePattern('\A[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\z')]
    [string]$Version = '1.14.11-lx.62',
    [string]$OutDir = '',
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$Sha256,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

# Официальные контрольные суммы релизов Leadaxe/sing-box-lx v1.14.11-lx.62.
$knownHashes = @{
    'windows-amd64' = 'a4ed08af83c293c1c2b6a735a89030f81a023461f6108538e17ccd64b6ffe900'
    'windows-arm64' = '909eaee079230f216f1ebd53d7007e22f2bb4de36c4e558ca87e01c0b611b49b'
    'linux-amd64'   = '29db62f4869367ae1efad0dba46925475d4d76bd02ba8325a3ecc92d18afbbb8'
    'linux-arm64'   = 'b360bf9c53ed05ee8a61f90e211d1ed745268029be48e16d8585ac3d1487a7f1'
    'darwin-amd64'  = '7b1671b0a94162ca058b38d3c6de4dad2547f734e48b90ec5b4297b33b1ffbe3'
    'darwin-arm64'  = '1f9d63fe170b1eb44578c1ec7b245d48fb9af9f7c9748d102f704e02c0958696'
}

$key = "$Os-$Arch"
if (-not $Sha256) {
    if ($Version -ne '1.14.11-lx.62' -or -not $knownHashes.ContainsKey($key)) {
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

# Windows amd64 v1.14.11-lx.62, извлечено из архива с SHA-256 выше.
$windowsFiles = if ($key -eq 'windows-amd64' -and $Version -eq '1.14.11-lx.62' -and $Sha256 -eq $knownHashes[$key]) {
    @{
        'sing-box.exe' = '8f7d207f6ab211fe8c0a9b3dc563af4e7911822c01b4027db6202c7021865f23'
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
