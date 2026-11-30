# Удаляет службу FetuVpnService. Запускать от администратора.
param([string]$Target = (Join-Path $env:ProgramFiles 'Fetu'))

$ErrorActionPreference = 'Stop'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw 'Запустите скрипт от имени администратора.' }

$exe = Join-Path $Target 'fetu-service.exe'
if (Test-Path $exe) {
    & $exe stop 2>$null
    & $exe uninstall 2>$null
}
Remove-Item $Target -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $env:ProgramData 'Fetu') -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'Служба удалена.'
