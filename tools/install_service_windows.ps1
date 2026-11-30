# Устанавливает fetu-service как службу Windows. Запускать от администратора.
# Службе доступен каталог Program Files: пользователь не может подменить ядро.
param(
    [string]$Source = (Join-Path (Split-Path -Parent $PSScriptRoot) 'service\dist\windows-amd64'),
    [string]$User = $env:USERNAME,
    [string]$Target = (Join-Path $env:ProgramFiles 'Fetu')
)

$ErrorActionPreference = 'Stop'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw 'Запустите скрипт от имени администратора.' }
if (-not (Test-Path (Join-Path $Source 'fetu-service.exe'))) {
    throw "Не найден fetu-service.exe в $Source. Сначала выполните tools/build_service.ps1."
}

$exe = Join-Path $Target 'fetu-service.exe'
if (Get-Service FetuVpnService -ErrorAction SilentlyContinue) {
    & $exe stop 2>$null
    & $exe uninstall 2>$null
}

New-Item -ItemType Directory -Force $Target | Out-Null
Copy-Item (Join-Path $Source '*') $Target -Recurse -Force
# Запись в каталог службы — только SYSTEM и администраторам.
& icacls $Target /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null

& $exe install $User
if ($LASTEXITCODE -ne 0) { throw 'Не удалось установить службу.' }
& $exe start
if ($LASTEXITCODE -ne 0) { throw 'Не удалось запустить службу.' }
Write-Host "Служба FetuVpnService установлена и запущена. Читать service.json может: $User."
