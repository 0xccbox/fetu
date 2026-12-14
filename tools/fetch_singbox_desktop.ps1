# Скачивает официальный бинарник Leadaxe/sing-box-lx для Windows, Linux или macOS с проверкой SHA-256.
# Пример: tools/fetch_singbox_desktop.ps1 -Os linux -Arch amd64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [ValidatePattern('\A[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\z')]
    [string]$Version = '1.14.9-lx.56',
    [string]$OutDir = '',
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$Sha256,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

# Официальные контрольные суммы релизов Leadaxe/sing-box-lx v1.14.9-lx.56.
$knownHashes = @{
    'windows-amd64' = '0ec19dc062623a3210bd8b57d7fc3fc1d9aa9510dcdd6f35be79393a72b9450a'
    'windows-arm64' = '668f6f94d1a7b0c81cafe5d54a25f461c8e6096eb1fbb3383302893aed64482c'
    'linux-amd64'   = 'e0d6e8b219337a278ccd546c2a8ef3470bac881ddfd0dffecadb6b85d3a6b715'
    'linux-arm64'   = 'f4be0a4779e470dc2280718f785e5ba71c5ecd2100b335c061446d31e2cb6fda'
    'darwin-amd64'  = '4e57a6482b5bca69c27dbb1ee320dd195ffca73973b9d8c1b0cda14cdc859a88'
    'darwin-arm64'  = 'fbb5bded31128f7c8cb4e0351775311d3197fc677f2ad8a112ad12218fb9d62f'
}

$key = "$Os-$Arch"
if (-not $Sha256) {
    if ($Version -ne '1.14.9-lx.56' -or -not $knownHashes.ContainsKey($key)) {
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

# Windows amd64 v1.14.9-lx.56, извлечено из архива с SHA-256 выше.
$windowsFiles = if ($key -eq 'windows-amd64' -and $Version -eq '1.14.9-lx.56' -and $Sha256 -eq $knownHashes[$key]) {
    @{
        'sing-box.exe' = 'c2885b15698de614373c0a9e5bef1c8db5190125e339f462950134a082a6d98c'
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
