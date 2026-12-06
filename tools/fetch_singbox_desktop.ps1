# Скачивает официальный бинарник sing-box для Windows, Linux или macOS с проверкой SHA-256.
# Пример: tools/fetch_singbox_desktop.ps1 -Os linux -Arch amd64
param(
    [ValidateSet('windows', 'linux', 'darwin')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [string]$Version = '1.14.4',
    [string]$OutDir = '',
    [string]$Sha256 = ''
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

if ($Os -eq 'windows' -and (Test-Path $destBin)) {
    try {
        $current = (& $destBin version | Select-Object -First 1)
        if ($current -match [regex]::Escape($Version)) {
            Write-Host "sing-box $Version уже установлен: $destBin"
            exit 0
        }
    } catch {
        # Перекачаем, если существующий бинарник повреждён.
    }
}

$ext = if ($Os -eq 'windows') { 'zip' } else { 'tar.gz' }
$name = "sing-box-$Version-$key"
$archive = Join-Path ([IO.Path]::GetTempPath()) "$name.$ext"
$url = "https://github.com/SagerNet/sing-box/releases/download/v$Version/$name.$ext"

Write-Host "Скачиваю $url"
& curl.exe -L --fail --connect-timeout 20 --max-time 600 -o $archive $url
if ($LASTEXITCODE -ne 0) { throw "Не удалось скачать $url." }

$actual = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $Sha256.ToLowerInvariant()) {
    Remove-Item $archive -Force -ErrorAction SilentlyContinue
    throw "SHA-256 не совпал: ожидался $Sha256, получен $actual."
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
$unpack = Join-Path ([IO.Path]::GetTempPath()) "fetu-$name"
if (Test-Path $unpack) { Remove-Item $unpack -Recurse -Force }
New-Item -ItemType Directory -Force $unpack | Out-Null

if ($ext -eq 'zip') {
    Expand-Archive $archive -DestinationPath $unpack -Force
} else {
    & tar -xzf $archive -C $unpack
    if ($LASTEXITCODE -ne 0) { throw "Не удалось распаковать $archive." }
}

$sourceBin = Join-Path (Join-Path $unpack $name) $binName
if (-not (Test-Path $sourceBin)) {
    throw "В архиве не найден ${binName}: $sourceBin"
}
Copy-Item $sourceBin $destBin -Force

if ($Os -eq 'windows') {
    $dll = Join-Path (Join-Path $unpack $name) 'libcronet.dll'
    if (Test-Path $dll) { Copy-Item $dll $OutDir -Force }
}

Remove-Item $archive, $unpack -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "Готово: $destBin"
