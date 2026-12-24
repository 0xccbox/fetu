# Скачивает sing-box.exe для Windows (amd64) в windows/core/ с проверкой SHA-256.
# Тонкая обёртка над unified-скриптом fetch_singbox_desktop.ps1.
param(
    [string]$Version = '1.14.10-lx.60',
    [string]$Sha256,
    [string]$OutDir,
    [switch]$VerifyOnly
)

$ErrorActionPreference = 'Stop'
$fetchArgs = @{
    Os = 'windows'
    Arch = 'amd64'
    Version = $Version
    OutDir = $OutDir
    VerifyOnly = $VerifyOnly
}
if ($PSBoundParameters.ContainsKey('Sha256')) {
    $fetchArgs.Sha256 = $Sha256
}
& (Join-Path $PSScriptRoot 'fetch_singbox_desktop.ps1') @fetchArgs
