# Downloads the official Leadaxe/sing-box-lx libbox AAR with strict SHA-256 verification.
# Example: tools/fetch_android_libbox.ps1
param(
    [ValidatePattern('\A[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\z')]
    [string]$Version = '1.14.10-lx.57',
    [string]$OutFile = '',
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$Sha256,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'

# Official checksum published in Leadaxe/sing-box-lx release SHA256SUMS.
$knownHashes = @{
    '1.14.10-lx.57' = 'e02a7da21683dd736463cddaaee793401cf0da596698472546704c660d46ad7e'
}

if (-not $Sha256) {
    if (-not $knownHashes.ContainsKey($Version)) {
        throw "Не задан -Sha256 для libbox версии $Version."
    }
    $Sha256 = $knownHashes[$Version]
}

$root = Split-Path -Parent $PSScriptRoot
if (-not $OutFile) {
    $OutFile = Join-Path $root 'android\app\libs\libbox.aar'
}

function Test-LibboxHash([string]$Path, [string]$ExpectedSha256) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $ExpectedSha256
}

if (Test-LibboxHash $OutFile $Sha256) {
    Write-Host "Хеш libbox $Version проверен: $OutFile"
    return
}
if ($VerifyOnly) {
    throw "Не удалось подтвердить SHA-256 libbox ${Version}: $OutFile"
}

$asset = "libbox-$Version.aar"
$url = "https://github.com/Leadaxe/sing-box-lx/releases/download/v$Version/$asset"
$destDir = Split-Path -Parent $OutFile
New-Item -ItemType Directory -Force -Path $destDir | Out-Null
$tempFile = Join-Path ([IO.Path]::GetTempPath()) "fetu-libbox-$([Guid]::NewGuid()).aar"
try {
    Write-Host "Скачиваю $url"
    $curl = Get-Command curl -CommandType Application -ErrorAction Stop | Select-Object -First 1 -ExpandProperty Source
    & $curl -L --fail --connect-timeout 20 --max-time 600 -o $tempFile $url
    if ($LASTEXITCODE -ne 0) { throw "Не удалось скачать $url." }

    $actual = (Get-FileHash -LiteralPath $tempFile -Algorithm SHA256).Hash
    if ($actual -ne $Sha256) {
        throw "SHA-256 libbox не совпал: ожидался $Sha256, получен $actual."
    }

    Copy-Item -LiteralPath $tempFile -Destination $OutFile -Force
    Write-Host "Готово: $OutFile"
} finally {
    Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
}
