# Скачивает sing-box.exe для Windows (amd64) в windows/core/ с проверкой SHA-256.
# Тонкая обёртка над unified-скриптом fetch_singbox_desktop.ps1.
param(
    [string]$Version = '1.14.4',
    [string]$Sha256 = '99185d75d314a07dbba4a130c8ad986cbeb629a07927975636b341ca61f991df'
)

$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'fetch_singbox_desktop.ps1') `
    -Os 'windows' `
    -Arch 'amd64' `
    -Version $Version `
    -Sha256 $Sha256
exit $LASTEXITCODE
