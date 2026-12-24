# Скачивает официальный бинарник Leadaxe/sing-box-lx для Windows, Linux или macOS с проверкой SHA-256.
# Пример: tools/fetch_singbox_desktop.ps1 -Os linux -Arch amd64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [ValidatePattern('\A[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\z')]
    [string]$Version = '1.14.10-lx.60',
    [string]$OutDir = '',
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$Sha256,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

# Официальные контрольные суммы релизов Leadaxe/sing-box-lx v1.14.10-lx.60.
$knownHashes = @{
    'windows-amd64' = '659fd316198ea4dd140f15d3960988a87a4d574b5ab3a4c69a6c8cd946c43c6f'
    'windows-arm64' = 'bb98a578d5917189dd65567c601d87ce5680e6815a775246de23ed92410b4fa5'
    'linux-amd64'   = '0ae6374b201a45af9c45b95afd43692174aafcd97c0bf3a69adf5969324825ed'
    'linux-arm64'   = 'c8ebc5d022588281d6745e7834a80823a95c4e4c7d839a738a409712727a3ed7'
    'darwin-amd64'  = 'ed8ab2e2c76b62966d506738ab207e92e1a96a64110119d2112e5d8e170030b4'
    'darwin-arm64'  = '4312a92badb1f5be7ff88c491c030ce974992296fa38f8ebb9d7fdfc8da7cb1b'
}

$key = "$Os-$Arch"
if (-not $Sha256) {
    if ($Version -ne '1.14.10-lx.60' -or -not $knownHashes.ContainsKey($key)) {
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

# Windows amd64 v1.14.10-lx.60, извлечено из архива с SHA-256 выше.
$windowsFiles = if ($key -eq 'windows-amd64' -and $Version -eq '1.14.10-lx.60' -and $Sha256 -eq $knownHashes[$key]) {
    @{
        'sing-box.exe' = '9b1f56877db5c05b67687180cd06b13c91e1545176fe4e4e2f1445468f1e9fcc'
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
