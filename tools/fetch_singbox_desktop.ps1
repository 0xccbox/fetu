# Скачивает официальный бинарник sing-box для Windows, Linux или macOS с проверкой SHA-256.
# Пример: tools/fetch_singbox_desktop.ps1 -Os linux -Arch amd64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [ValidatePattern('\A[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\z')]
    [string]$Version = '1.14.4',
    [string]$OutDir = '',
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$Sha256,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

# Официальные контрольные суммы релизов SagerNet/sing-box v1.14.4.
$knownHashes = @{
    'windows-amd64' = '99185d75d314a07dbba4a130c8ad986cbeb629a07927975636b341ca61f991df'
    'linux-amd64'   = '699a1b510aa4396b2176d32d1181920399ebf1e267835da6f3b598d0f7c24968'
    'linux-arm64'   = '436441f76ee2f7fe21b5b2d426d3cb261a480455a704865789ad533e4273ec26'
    'darwin-amd64'  = 'eae86b9b033bba50b7c44ab719e4bfac0aca05efd28483390ed3aa510f32db25'
    'darwin-arm64'  = '0d8c7f5ed5d587b0f1a5e9772a708ec3bfa4ac4c9329604b01d8d9c2ba406838'
}

$key = "$Os-$Arch"
if (-not $Sha256) {
    if ($Version -ne '1.14.4' -or -not $knownHashes.ContainsKey($key)) {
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

# Windows amd64 v1.14.4, извлечено из архива с SHA-256 выше.
$windowsFiles = if ($key -eq 'windows-amd64' -and $Version -eq '1.14.4' -and $Sha256 -eq $knownHashes[$key]) {
    @{
        'sing-box.exe' = '8f30682ee198855440d2a7fe070d5d3653793b2d01bb8c85eea88f93bbe7c8b9'
        'libcronet.dll' = '3217c6260fbca5f16072e0b79735742f40109a63bb0ff88fd6b96dd6b54a2928'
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
$url = "https://github.com/SagerNet/sing-box/releases/download/v$Version/$name.$ext"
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
