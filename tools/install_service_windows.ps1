# Installs the VPN service from a trusted Fetu release package. Run as administrator.
param(
    [string]$Source = (Join-Path (Split-Path -Parent $PSScriptRoot) 'service\dist\windows-amd64'),
    [string]$User = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value,
    [string]$Target,
    [string]$PublisherThumbprint,
    [switch]$VerifyOnly,
    [switch]$FromInnoSetup,
    [switch]$AllowUnsignedDevelopmentBuild
)

$ErrorActionPreference = 'Stop'
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)


$programFiles = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)
$serviceDir = Join-Path $programFiles 'FetuVpnService'
if ($Target -and [IO.Path]::GetFullPath($Target) -ne $serviceDir) {
    throw 'The VPN service must be installed in the protected Program Files directory.'
}
$sourceRoot = (Resolve-Path -LiteralPath $Source).ProviderPath
$files = @('fetu-service.exe', 'core\sing-box.exe', 'core\libcronet.dll')
foreach ($file in $files) {
    if (-not [IO.File]::Exists((Join-Path $sourceRoot $file))) { throw "Missing service package file: $file" }
}

$shoesSource = Join-Path $sourceRoot 'core\shoes'
try {
    $shoesModule = Get-Item -LiteralPath $shoesSource -Force -ErrorAction Stop
} catch [System.Management.Automation.ItemNotFoundException] {
    $shoesModule = $null
}
$shoesFiles = @(
    'shoes.exe', 'wintun.dll', 'Wintun-LICENSE.txt', 'LICENSE', 'THIRD_PARTY_NOTICES.md', 'SOURCE.txt', '0001-stdin.patch',
    'licenses\MPL-2.0.txt', 'licenses\dependencies.txt', 'licenses\gotatun-CLOUDFLARE.txt', 'licenses\musl-1.2.5.txt',
    'licenses\rust-1.100.0-COPYRIGHT-library.html', 'licenses\rust-1.100.0-compiler-builtins.txt',
    'licenses\rust-1.100.0-sysroot-supplement.txt'
)

function Assert-ShoesPackage([string]$Directory) {
    foreach ($path in $Directory, (Join-Path $Directory 'licenses')) {
        $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($null -eq $item -or -not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Invalid shoes module directory: $path"
        }
    }
    foreach ($file in $shoesFiles) {
        $item = Get-Item -LiteralPath (Join-Path $Directory $file) -Force -ErrorAction SilentlyContinue
        if ($null -eq $item -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -eq 0) {
            throw "Missing or invalid shoes package file: core\shoes\$file"
        }
    }
    $wintunHash = 'E5DA8447DC2C320EDC0FC52FA01885C103DE8C118481F683643CACC3220DAFCE'
    if ((Get-FileHash -LiteralPath (Join-Path $Directory 'wintun.dll') -Algorithm SHA256).Hash -ne $wintunHash) {
        throw 'The shoes package failed its SHA-256 check for official x64 wintun.dll.'
    }
}

function Assert-ServicePublisher([string]$Path) {
    if ($FromInnoSetup -or $AllowUnsignedDevelopmentBuild) { return }
    if ($PublisherThumbprint -notmatch '\A[0-9A-Fa-f]{64}\z') {
        throw 'Supply the SHA-256 fingerprint of the trusted release certificate using -PublisherThumbprint.'
    }
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate) {
        throw 'The Fetu service executable does not have a valid Authenticode signature.'
    }
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $actual = [BitConverter]::ToString($algorithm.ComputeHash($signature.SignerCertificate.RawData)).Replace('-', '')
    } finally {
        $algorithm.Dispose()
    }
    if ($actual -ne $PublisherThumbprint) {
        throw 'The Fetu service executable is not signed by the expected publisher.'
    }
}

if ($VerifyOnly -and ($FromInnoSetup -or $AllowUnsignedDevelopmentBuild)) {
    throw 'Verification requires the trusted publisher thumbprint.'
}
Assert-ServicePublisher (Join-Path $sourceRoot 'fetu-service.exe')

function Assert-ProtectedDirectory([string]$Path, [bool]$SystemDirectory = $false, [bool]$CanHaveSiblings = $false) {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'The service directory must be a local directory without redirections.'
    }
    $acl = Get-Acl -LiteralPath $Path
    $descriptor = [Security.AccessControl.RawSecurityDescriptor]::new($acl.GetSecurityDescriptorBinaryForm(), 0)
    if ($null -eq $descriptor.DiscretionaryAcl -or $descriptor.DiscretionaryAcl.Count -eq 0) {
        throw 'The service directory has no usable access control list.'
    }
    $trusted = @('S-1-5-18', 'S-1-5-32-544')
    if ($SystemDirectory) { $trusted += 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464' }
    if ($descriptor.Owner.Value -notin $trusted) {
        throw 'The service directory has an untrusted owner.'
    }
    $write = if ($CanHaveSiblings) { 0x520D0040 } else { 0x520D0156 } # Write, delete, change ACL or owner.
    foreach ($rule in $descriptor.DiscretionaryAcl) {
        # AceFlags -band AceFlags throws InvalidCastException in Windows
        # PowerShell: compare with a plain int mask (InheritOnly = 0x08).
        if ($SystemDirectory -and (([int]$rule.AceFlags) -band 0x08)) { continue }
        if ($rule.AceType -eq 'AccessDenied') { continue }
        if ($rule.AceType -ne 'AccessAllowed') { throw 'Unsupported Windows access rule.' }
        if (($rule.AccessMask -band $write) -and $rule.SecurityIdentifier.Value -notin $trusted) {
            throw 'The service directory permits untrusted writes.'
        }
    }
}

function New-ProtectedDirectory([string]$Path, [bool]$AppFiles = $true) {
    $userAccess = if ($AppFiles) { '(A;OICI;FRFX;;;BU)' } else { '(A;;FRFX;;;BU)' }
    $acl = [Security.AccessControl.DirectorySecurity]::new()
    $acl.SetSecurityDescriptorSddlForm('O:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)' + $userAccess)
    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        [IO.Directory]::CreateDirectory($Path, $acl) | Out-Null
    } else {
        [IO.FileSystemAclExtensions]::Create([IO.DirectoryInfo]::new($Path), $acl)
    }
    Assert-ProtectedDirectory $Path
}

function Assert-CoreHashes([string]$Package) {
    $hashes = @{
        'core\sing-box.exe' = '8f30682ee198855440d2a7fe070d5d3653793b2d01bb8c85eea88f93bbe7c8b9'
        'core\libcronet.dll' = '3217c6260fbca5f16072e0b79735742f40109a63bb0ff88fd6b96dd6b54a2928'
    }
    foreach ($file in $hashes.Keys) {
        if ((Get-FileHash -LiteralPath (Join-Path $Package $file) -Algorithm SHA256).Hash -ne $hashes[$file]) {
            throw "The service package failed its SHA-256 check: $file"
        }
    }
}

Assert-CoreHashes $sourceRoot
if ($null -ne $shoesModule) { Assert-ShoesPackage $shoesSource }
if ($VerifyOnly) {
    Write-Host 'Fetu service publisher and core package files verified.'
    if ($null -ne $shoesModule) { Write-Host 'The installed service checks the shoes executable hash before registration.' }
    return
}
if (-not $admin -or -not [Environment]::Is64BitProcess) { throw 'Run 64-bit PowerShell as administrator.' }

# Complete validation before touching the existing service registration.
if ($User -match '\AS-1-') {
    $sid = [Security.Principal.SecurityIdentifier]::new($User)
    [void]$sid.Translate([Security.Principal.NTAccount])
} else {
    $sid = ([Security.Principal.NTAccount]::new($User)).Translate([Security.Principal.SecurityIdentifier])
}
$User = $sid.Value
$programData = [Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)
Assert-ProtectedDirectory $programData $true $true
New-ProtectedDirectory (Join-Path $programData 'FetuVpnService') $false

# Releases before 1.1.2 kept the service endpoint in ProgramData\Fetu.
# Remove stale endpoints so upgraded old clients cannot reach a dead service.
try {
    $legacyData = Join-Path $programData 'Fetu'
    if ([IO.Directory]::Exists($legacyData)) {
        Assert-ProtectedDirectory $legacyData
        foreach ($legacyName in @('service.json', 'install.json')) {
            $legacyFile = Join-Path $legacyData $legacyName
            if ([IO.File]::Exists($legacyFile)) { [IO.File]::Delete($legacyFile) }
        }
        if (-not (Get-ChildItem -LiteralPath $legacyData -Force | Select-Object -First 1)) {
            [IO.Directory]::Delete($legacyData)
        }
    }
} catch {
    # A leftover directory with unexpected permissions must not block the install.
}

Assert-ProtectedDirectory $programFiles $true
New-ProtectedDirectory $serviceDir
New-ProtectedDirectory (Join-Path $serviceDir 'core')
if ($null -ne $shoesModule) {
    $shoesTarget = Join-Path $serviceDir 'core\shoes'
    New-ProtectedDirectory $shoesTarget
    New-ProtectedDirectory (Join-Path $shoesTarget 'licenses')
}

$sc = Join-Path ([Environment]::SystemDirectory) 'sc.exe'
$existingService = Get-Service -Name FetuVpnService -ErrorAction SilentlyContinue
if ($existingService) {
    try {
        if ($existingService.Status -ne 'Stopped') {
            $existingService.Stop()
            $existingService.WaitForStatus('Stopped', [TimeSpan]::FromSeconds(30))
        }
    } finally {
        $existingService.Dispose()
    }
    & $sc delete FetuVpnService | Out-Null
    # 1072: already marked for deletion, which is the state we want.
    if ($LASTEXITCODE -notin 0, 1072) { throw 'Could not remove the previous service registration.' }
    for ($attempt = 0; $attempt -lt 40; $attempt++) {
        if (-not (Get-Service -Name FetuVpnService -ErrorAction SilentlyContinue)) { break }
        Start-Sleep -Milliseconds 250
    }
    if (Get-Service -Name FetuVpnService -ErrorAction SilentlyContinue) {
        throw 'The previous VPN service is still registered. Restart Windows and run the installer again.'
    }
}

function Copy-ProtectedFile([string]$InputFile, [string]$Destination) {
    [IO.File]::Delete($Destination)
    $inputStream = [IO.File]::OpenRead($InputFile)
    try {
        $output = [IO.File]::Open($Destination, 'CreateNew', 'Write', 'None')
        try { $inputStream.CopyTo($output) } finally { $output.Dispose() }
    } finally {
        $inputStream.Dispose()
    }
}

foreach ($file in $files) {
    Copy-ProtectedFile (Join-Path $sourceRoot $file) (Join-Path $serviceDir $file)
}
if ($null -ne $shoesModule) {
    foreach ($file in $shoesFiles) {
        Copy-ProtectedFile (Join-Path $shoesSource $file) (Join-Path $shoesTarget $file)
    }
}
if ($FromInnoSetup) {
    Copy-ProtectedFile (Join-Path $PSScriptRoot 'uninstall_service_windows.ps1') (Join-Path $serviceDir 'uninstall_service_windows.ps1')
}

Assert-ServicePublisher (Join-Path $serviceDir 'fetu-service.exe')
Assert-CoreHashes $serviceDir
$exe = Join-Path $serviceDir 'fetu-service.exe'
if ($null -ne $shoesModule) {
    & $exe verify-shoes
    if ($LASTEXITCODE -ne 0) { throw 'Installed shoes module verification failed. Use shoes and fetu-service.exe from the same build.' }
}
& $exe install $User
if ($LASTEXITCODE -ne 0) { throw 'Could not register the VPN service. Check the service files and ProgramData permissions.' }
try {
    # Keep only file traversal and driver loading privileges in the LocalSystem service token.
    & $sc privs FetuVpnService 'SeChangeNotifyPrivilege/SeLoadDriverPrivilege' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not restrict the VPN service privileges.' }
    $controller = Get-Service -Name FetuVpnService
    try {
        $controller.Start()
        $controller.WaitForStatus('Running', [TimeSpan]::FromSeconds(30))
    } finally {
        $controller.Dispose()
    }
} catch {
    & $sc delete FetuVpnService | Out-Null
    throw
}
Write-Host 'Fetu VPN service installed and started.'
