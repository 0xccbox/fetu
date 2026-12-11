# Removes the VPN service registration and its files. Run as administrator.
param([string]$Target)

$ErrorActionPreference = 'Stop'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin -or -not [Environment]::Is64BitProcess) { throw 'Run 64-bit PowerShell as administrator.' }

$programFiles = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)
$serviceDir = Join-Path $programFiles 'FetuVpnService'
if ($Target -and [IO.Path]::GetFullPath($Target) -ne $serviceDir) {
    throw 'The target is outside the protected Fetu service location.'
}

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
    $sc = Join-Path ([Environment]::SystemDirectory) 'sc.exe'
    & $sc delete FetuVpnService | Out-Null
    # 1072: already marked for deletion, which is the state we want.
    if ($LASTEXITCODE -notin 0, 1072) { throw 'Could not remove the VPN service registration.' }
    for ($attempt = 0; $attempt -lt 40; $attempt++) {
        if (-not (Get-Service -Name FetuVpnService -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Milliseconds 250
    }
    if (Get-Service -Name FetuVpnService -ErrorAction SilentlyContinue) {
        throw 'The VPN service is still registered. Restart Windows and run the uninstaller again.'
    }
}

function Assert-SafeDirectory([string]$Path, [bool]$SystemDirectory = $false, [bool]$CanHaveSiblings = $false) {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Refusing to remove files through a redirected directory.'
    }
    $acl = Get-Acl -LiteralPath $Path
    $descriptor = [Security.AccessControl.RawSecurityDescriptor]::new($acl.GetSecurityDescriptorBinaryForm(), 0)
    if ($null -eq $descriptor.DiscretionaryAcl -or $descriptor.DiscretionaryAcl.Count -eq 0) {
        throw 'The service directory has no usable access control list.'
    }
    $trusted = @('S-1-5-18', 'S-1-5-32-544')
    if ($SystemDirectory) { $trusted += 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464' }
    if ($descriptor.Owner.Value -notin $trusted) {
        throw 'Refusing to remove files from a directory with an untrusted owner.'
    }
    $write = if ($CanHaveSiblings) { 0x520D0040 } else { 0x520D0156 }
    foreach ($rule in $descriptor.DiscretionaryAcl) {
        # AceFlags -band AceFlags throws InvalidCastException in Windows
        # PowerShell: compare with a plain int mask (InheritOnly = 0x08).
        if ($SystemDirectory -and (([int]$rule.AceFlags) -band 0x08)) { continue }
        if ($rule.AceType -eq 'AccessDenied') { continue }
        if ($rule.AceType -ne 'AccessAllowed') { throw 'Unsupported Windows access rule.' }
        if (($rule.AccessMask -band $write) -and $rule.SecurityIdentifier.Value -notin $trusted) {
            throw 'Refusing to remove files from a directory that permits untrusted writes.'
        }
    }
}

function Remove-ServiceFiles([string]$Directory, [string[]]$Files) {
    if (-not [IO.Directory]::Exists($Directory)) { return }
    Assert-SafeDirectory $Directory
    foreach ($file in $Files) { [IO.File]::Delete((Join-Path $Directory $file)) }
    if (-not (Get-ChildItem -LiteralPath $Directory -Force | Select-Object -First 1)) {
        [IO.Directory]::Delete($Directory)
    }
}

Assert-SafeDirectory $programFiles $true
if ([IO.Directory]::Exists($serviceDir)) {
    Assert-SafeDirectory $serviceDir
    $coreDir = Join-Path $serviceDir 'core'
    if ([IO.Directory]::Exists($coreDir)) {
        Assert-SafeDirectory $coreDir
        $shoesDir = Join-Path $coreDir 'shoes'
        if ([IO.Directory]::Exists($shoesDir)) {
            Assert-SafeDirectory $shoesDir
            Remove-ServiceFiles (Join-Path $shoesDir 'licenses') @(
                'MPL-2.0.txt', 'dependencies.txt', 'gotatun-CLOUDFLARE.txt', 'musl-1.2.5.txt',
                'rust-1.100.0-COPYRIGHT-library.html', 'rust-1.100.0-compiler-builtins.txt',
                'rust-1.100.0-sysroot-supplement.txt')
            Remove-ServiceFiles $shoesDir @(
                'shoes.exe', 'wintun.dll', 'Wintun-LICENSE.txt', 'LICENSE',
                'THIRD_PARTY_NOTICES.md', 'SOURCE.txt', '0001-stdin.patch')
        }
        Remove-ServiceFiles $coreDir @('sing-box.exe', 'libcronet.dll')
    }
    Remove-ServiceFiles $serviceDir @('fetu-service.exe', 'uninstall_service_windows.ps1')
}
$programData = [Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)
Assert-SafeDirectory $programData $true $true
$serviceData = Join-Path $programData 'FetuVpnService'
if ([IO.Directory]::Exists($serviceData)) {
    Assert-SafeDirectory $serviceData
    $ruleSetDir = Join-Path $serviceData 'rulesets'
    if ([IO.Directory]::Exists($ruleSetDir)) {
        Assert-SafeDirectory $ruleSetDir
        foreach ($item in Get-ChildItem -LiteralPath $ruleSetDir -Force) {
            if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
            if ($item.Name -cnotmatch '\A(?:[0-9a-f]{64}\.srs|\.srs-tmp-[0-9]{1,10})\z') { continue }
            [IO.File]::Delete($item.FullName)
        }
        if (-not (Get-ChildItem -LiteralPath $ruleSetDir -Force | Select-Object -First 1)) {
            [IO.Directory]::Delete($ruleSetDir)
        }
    }
    Remove-ServiceFiles $serviceData @('install.json', 'service.json')
}
# Releases before 1.1.2 kept the endpoint in ProgramData\Fetu (the data
# directory was renamed to FetuVpnService). A stale endpoint there sends
# old clients to a service that no longer exists. Best effort: the directory
# predates the protected-directory hardening, so its ACLs can be weaker than
# the current policy requires.
try {
    $legacyData = Join-Path $programData 'Fetu'
    if ([IO.Directory]::Exists($legacyData)) {
        Assert-SafeDirectory $legacyData
        Remove-ServiceFiles $legacyData @('service.json', 'install.json')
    }
} catch {
    Write-Warning "Could not remove the legacy service endpoint directory: $_"
}
Write-Host 'Fetu VPN service removed.'
