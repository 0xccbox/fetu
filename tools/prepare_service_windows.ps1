# Frees the Fetu install directory before Inno Setup unpacks a new version.
# Run as administrator from the installer (PrepareToInstall), before any file is copied.
param(
    [Parameter(Mandatory = $true)]
    [string]$AppDir
)

$ErrorActionPreference = 'Stop'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin -or -not [Environment]::Is64BitProcess) { throw 'Run 64-bit PowerShell as administrator.' }

$appRoot = [IO.Path]::GetFullPath($AppDir).TrimEnd('\')
if (-not [IO.Path]::IsPathRooted($appRoot)) { throw 'The application directory must be an absolute path.' }
$serviceRoot = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)) 'FetuVpnService'
$roots = @($appRoot, $serviceRoot)

# The service keeps the core binaries open, so stop it before the unpack.
# Do not delete its registration here: if the installation is interrupted,
# the existing service must remain recoverable.
$controller = Get-Service -Name FetuVpnService -ErrorAction SilentlyContinue
if ($controller) {
    try {
        if ($controller.Status -ne 'Stopped') {
            $controller.Stop()
            $controller.WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30))
        }
    } finally {
        $controller.Dispose()
    }
}

function Test-UnderRoot([string]$Path) {
    foreach ($root in $roots) {
        if ($Path.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

# Anything still running from our own directories blocks the unpack.
$names = @('fetu.exe', 'fetu-service.exe', 'sing-box.exe', 'shoes.exe')
$own = @(Get-CimInstance Win32_Process |
    Where-Object { $names -contains $_.Name -and $_.ExecutablePath -and (Test-UnderRoot $_.ExecutablePath) })
foreach ($process in $own) {
    if ($process.Name -eq 'fetu.exe') {
        $gui = Get-Process -Id $process.ProcessId -ErrorAction SilentlyContinue
        if ($gui -and $gui.MainWindowHandle -ne [IntPtr]::Zero -and $gui.CloseMainWindow() -and $gui.WaitForExit(5000)) {
            continue
        }
    }
    Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue
}
foreach ($process in $own) { Wait-Process -Id $process.ProcessId -Timeout 15 -ErrorAction SilentlyContinue }

function Test-Locked([string]$Path) {
    if (-not [IO.File]::Exists($Path)) { return $false }
    try {
        $stream = [IO.File]::Open($Path, 'Open', 'ReadWrite', 'None')
        $stream.Dispose()
        return $false
    } catch [IO.IOException] {
        return $true
    } catch [UnauthorizedAccessException] {
        return $false
    }
}

$replaced = @(
    'fetu.exe', 'fetu-service.exe', 'core\sing-box.exe', 'core\libcronet.dll',
    'core\shoes\shoes.exe', 'core\shoes\wintun.dll'
) | ForEach-Object { Join-Path $appRoot $_ }
$locked = @()
for ($attempt = 0; $attempt -lt 20; $attempt++) {
    $locked = @($replaced | Where-Object { Test-Locked $_ })
    if ($locked.Count -eq 0) { break }
    Start-Sleep -Milliseconds 250
}
if ($locked.Count -gt 0) {
    throw "Fetu files are still in use: $($locked -join ', '). Restart Windows and run the installer again."
}

# Older releases registered the service next to the application.
$legacyService = Join-Path $appRoot 'fetu-service.exe'
if ([IO.File]::Exists($legacyService)) { [IO.File]::Delete($legacyService) }
Write-Host 'Fetu install directory is free.'
