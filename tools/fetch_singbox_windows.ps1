# Скачивает sing-box.exe для Windows (amd64) в windows/core/ с проверкой SHA-256.
# Файл не хранится в git (лицензия ядра, размер ~80 МБ); CMake копирует его
# в каталог core/ рядом с fetu.exe при установке сборки.
param(
    [string]$Version = '1.14.4',
    # SHA-256 архива sing-box-<version>-windows-amd64.zip с релиза SagerNet/sing-box.
    [string]$Sha256 = '99185d75d314a07dbba4a130c8ad986cbeb629a07927975636b341ca61f991df'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$target = Join-Path $root 'windows\core'
$exe = Join-Path $target 'sing-box.exe'

if (Test-Path $exe) {
    $current = (& $exe version | Select-Object -First 1)
    if ($current -match [regex]::Escape($Version)) {
        Write-Host "sing-box $Version уже установлен: $exe"
        exit 0
    }
}

$name = "sing-box-$Version-windows-amd64"
$zip = Join-Path ([IO.Path]::GetTempPath()) "$name.zip"
$url = "https://github.com/SagerNet/sing-box/releases/download/v$Version/$name.zip"
Write-Host "Скачиваю $url"
& curl.exe -L --fail --connect-timeout 20 --max-time 600 -o $zip $url
if ($LASTEXITCODE -ne 0) { throw 'Не удалось скачать sing-box.' }

$actual = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $Sha256.ToLowerInvariant()) {
    Remove-Item $zip -Force
    throw "SHA-256 не совпал: ожидался $Sha256, получен $actual."
}

New-Item -ItemType Directory -Force $target | Out-Null
$unpack = Join-Path ([IO.Path]::GetTempPath()) "fetu-$name"
if (Test-Path $unpack) { Remove-Item $unpack -Recurse -Force }
Expand-Archive $zip -DestinationPath $unpack -Force
Copy-Item (Join-Path $unpack "$name\sing-box.exe") $exe -Force
$dll = Join-Path $unpack "$name\libcronet.dll"
if (Test-Path $dll) { Copy-Item $dll $target -Force }
Remove-Item $zip, $unpack -Recurse -Force
Write-Host "Готово: $exe"
