# Собирает внешние транспортные модули Fetu (OlcRTC и StormDNS) из
# закреплённых коммитов upstream-репозиториев.
param(
    [ValidateSet('linux', 'windows', 'darwin', 'android')]
    [string]$Os = 'windows',
    [ValidateSet('amd64', 'arm64', 'arm')]
    [string]$Arch = 'amd64',
    [string]$OutDir = '',
    [string]$CacheDir = '',
    [string]$AndroidNdk = ''
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$OlcRtcRepo = if ($env:FETU_OLCRTC_REPO) { $env:FETU_OLCRTC_REPO } else { 'https://github.com/ghostlane-project/olcrtc.git' }
$OlcRtcCommit = 'a2131d942ac23a0acc0a24b367473b1a626d2be2'
$StormDnsRepo = if ($env:FETU_STORMDNS_REPO) { $env:FETU_STORMDNS_REPO } else { 'https://github.com/nullroute1970/StormDNS.git' }
$StormDnsCommit = 'a9a8e92a51f08c3030d7a1656cafd3bf07c9903b'

if ($Os -ne 'android' -and $Arch -eq 'arm') {
    throw '--Arch arm is only supported for -Os android.'
}
if (-not (Get-Command go -ErrorAction SilentlyContinue)) { throw 'go is required to build transport modules.' }
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'git is required to fetch transport modules.' }

if (-not $OutDir) {
    $OutDir = Join-Path $ProjectRoot "build/transport-modules/$Os-$Arch"
} elseif (-not [IO.Path]::IsPathRooted($OutDir)) {
    $OutDir = Join-Path $ProjectRoot $OutDir
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path -LiteralPath $OutDir).Path

if (-not $CacheDir) {
    $baseCache = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'Fetu/transport-modules' } else { Join-Path $HOME '.cache/fetu-transport-modules' }
    $CacheDir = $baseCache
} elseif (-not [IO.Path]::IsPathRooted($CacheDir)) {
    $CacheDir = Join-Path $ProjectRoot $CacheDir
}
New-Item -ItemType Directory -Force -Path $CacheDir | Out-Null

function Invoke-Git {
    param([string[]]$Arguments, [switch]$Quiet)
    if ($Quiet) {
        & git @Arguments *> $null
    } else {
        & git @Arguments
    }
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed with exit code $LASTEXITCODE." }
}

function Prepare-Source {
    param([string]$Name, [string]$Repo, [string]$Commit, [string]$EnvVar)
    $override = [Environment]::GetEnvironmentVariable($EnvVar)
    if ($override) {
        $dir = $override
        if (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) {
            throw "$EnvVar does not point to a git checkout: $dir"
        }
        $actual = (& git -C $dir rev-parse HEAD).Trim()
        if ($LASTEXITCODE -ne 0) { throw "git rev-parse failed for $dir" }
        if ($actual -ne $Commit -and $env:FETU_MODULES_ALLOW_UNPINNED -ne '1') {
            throw "$Name source is at $actual, expected pinned $Commit. Check out $Commit or set FETU_MODULES_ALLOW_UNPINNED=1 for local development."
        }
        return (Resolve-Path -LiteralPath $dir).Path
    }

    $dir = Join-Path $CacheDir $Name
    if (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) {
        if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Invoke-Git -Arguments @('init', '-q', $dir) -Quiet
        Invoke-Git -Arguments @('-C', $dir, 'remote', 'add', 'origin', $Repo) -Quiet
    }
    $actual = ''
    $previousEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $head = & git -C $dir rev-parse --verify HEAD 2>$null | Select-Object -First 1
    if ($LASTEXITCODE -eq 0 -and $head) { $actual = $head.Trim() }
    $ErrorActionPreference = $previousEap
    if ($actual -ne $Commit) {
        & git -C $dir fetch -q --depth 1 origin $Commit *> $null
        if ($LASTEXITCODE -ne 0) {
            Invoke-Git -Arguments @('-C', $dir, 'fetch', '-q', 'origin', $Commit) -Quiet
        }
        Invoke-Git -Arguments @('-C', $dir, 'checkout', '-q', '--detach', 'FETCH_HEAD') -Quiet
    }
    return (Resolve-Path -LiteralPath $dir).Path
}

function Find-AndroidNdk {
    $candidates = @(
        $AndroidNdk,
        $env:ANDROID_NDK_ROOT,
        $env:ANDROID_NDK_HOME,
        $(if ($env:ANDROID_HOME) { Join-Path $env:ANDROID_HOME 'ndk' }),
        $(if ($env:ANDROID_SDK_ROOT) { Join-Path $env:ANDROID_SDK_ROOT 'ndk' })
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    foreach ($root in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $root 'source.properties')) { return $root }
        $latest = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'source.properties') } |
            Sort-Object Name | Select-Object -Last 1
        if ($latest) { return $latest.FullName }
    }
    return $null
}

function Resolve-AndroidClang {
    param([string]$Triple)
    $ndk = Find-AndroidNdk
    if (-not $ndk) {
        throw "Android NDK is required to cross-build modules for android/$Arch (CGO). Set ANDROID_NDK_ROOT or pass -AndroidNdk."
    }
    $prebuilts = Get-ChildItem -LiteralPath (Join-Path $ndk 'toolchains/llvm/prebuilt') -Directory -ErrorAction SilentlyContinue
    foreach ($prebuilt in $prebuilts) {
        $base = Join-Path (Join-Path $prebuilt.FullName 'bin') ($Triple + '24-clang')
        foreach ($candidate in @("$base.cmd", "$base.exe", $base)) {
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        }
    }
    throw "Android NDK clang for $Triple was not found in $ndk."
}

$olcRtcSrc = Prepare-Source -Name 'olcrtc' -Repo $OlcRtcRepo -Commit $OlcRtcCommit -EnvVar 'OLCRTC_SRC'
$stormDnsSrc = Prepare-Source -Name 'stormdns' -Repo $StormDnsRepo -Commit $StormDnsCommit -EnvVar 'STORMDNS_SRC'

# Android modules ship with a small fwmarkd socket-protection patch. It is
# applied to an isolated copy of the pinned sources so the cache checkout
# stays pristine and a patch that no longer applies fails the build loudly
# instead of producing an unprotected module.
function Stage-AndroidModule {
    param([string]$Name, [string]$Source)
    $patch = Join-Path $ProjectRoot "tools/module_patches/$Name/android-protect.patch"
    if (-not (Test-Path -LiteralPath $patch)) {
        throw "Android module patch is missing: $patch"
    }
    $stageRoot = Join-Path $OutDir '.stage'
    New-Item -ItemType Directory -Force -Path $stageRoot | Out-Null
    $stage = Join-Path $stageRoot $Name
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    Copy-Item -LiteralPath $Source -Destination $stage -Recurse
    $stageGit = Join-Path $stage '.git'
    if (Test-Path -LiteralPath $stageGit) { Remove-Item -LiteralPath $stageGit -Recurse -Force }
    Invoke-Git -Arguments @('-C', $stage, 'init', '-q') -Quiet
    & git -C $stage apply --whitespace=nowarn $patch
    if ($LASTEXITCODE -ne 0) {
        throw "Android protection patch does not apply to $Name ($patch). Refresh tools/module_patches/$Name for the pinned commit."
    }
    if (-not (Test-Path -LiteralPath (Join-Path $stage 'internal/protect/android_fwmark.go'))) {
        throw "Android protection patch produced no fwmarkd source for $Name."
    }
    return $stage
}

$script:Cgo = '0'
$script:Cc = ''
$script:Cxx = ''
$script:GoArm = ''
if ($Os -eq 'android') {
    switch ($Arch) {
        'arm64' { $script:Cgo = '0' }
        'amd64' {
            $script:Cgo = '1'
            $script:Cc = Resolve-AndroidClang -Triple 'x86_64-linux-android'
        }
        'arm' {
            $script:Cgo = '1'
            $script:GoArm = '7'
            $script:Cc = Resolve-AndroidClang -Triple 'armv7a-linux-androideabi'
        }
    }
    if ($script:Cc) { $script:Cxx = ($script:Cc -replace 'clang(\.cmd|\.exe)?$', 'clang++$1') }
}

if ($Os -eq 'android') {
    $olcRtcSrc = Stage-AndroidModule -Name 'olcrtc' -Source $olcRtcSrc
    $stormDnsSrc = Stage-AndroidModule -Name 'stormdns' -Source $stormDnsSrc
    $olcRtcName = 'libolcrtc.so'
    $stormDnsName = 'libstormdns.so'
} elseif ($Os -eq 'windows') {
    $olcRtcName = 'olcrtc.exe'
    $stormDnsName = 'stormdns.exe'
} else {
    $olcRtcName = 'olcrtc'
    $stormDnsName = 'stormdns'
}

function Build-Module {
    param([string]$Name, [string]$Source, [string]$Package, [string]$OutputPath, [string]$LdFlags)
    Write-Host "Building $Name for $Os/$Arch..."
    $keys = @('CGO_ENABLED', 'GOOS', 'GOARCH', 'GOARM', 'CC', 'CXX')
    $saved = @{}
    foreach ($key in $keys) { $saved[$key] = [Environment]::GetEnvironmentVariable($key) }
    Push-Location -LiteralPath $Source
    try {
        $env:CGO_ENABLED = $script:Cgo
        $env:GOOS = $Os
        $env:GOARCH = $Arch
        if ($script:GoArm) { $env:GOARM = $script:GoArm } else { Remove-Item Env:GOARM -ErrorAction SilentlyContinue }
        if ($script:Cc) { $env:CC = $script:Cc } else { Remove-Item Env:CC -ErrorAction SilentlyContinue }
        if ($script:Cxx) { $env:CXX = $script:Cxx } else { Remove-Item Env:CXX -ErrorAction SilentlyContinue }
        & go build -trimpath "-ldflags=$LdFlags" -o $OutputPath $Package
        if ($LASTEXITCODE -ne 0) { throw "go build failed for $Name." }
    } finally {
        Pop-Location
        foreach ($key in $keys) {
            if ($null -eq $saved[$key]) {
                Remove-Item "Env:$key" -ErrorAction SilentlyContinue
            } else {
                Set-Item "Env:$key" $saved[$key]
            }
        }
    }
}

$olcRtcLdFlags = '-s -w'
if ($Os -eq 'android') { $olcRtcLdFlags += ' -checklinkname=0' }

try {
    Build-Module -Name 'OlcRTC' -Source $olcRtcSrc -Package './cmd/olcrtc' -OutputPath (Join-Path $OutDir $olcRtcName) -LdFlags $olcRtcLdFlags
    Build-Module -Name 'StormDNS' -Source $stormDnsSrc -Package './cmd/client' -OutputPath (Join-Path $OutDir $stormDnsName) -LdFlags '-s -w'
} finally {
    # The Android staging copies carry patched sources; never leave them in the output directory.
    if ($Os -eq 'android') {
        $stageDir = Join-Path $OutDir '.stage'
        if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force }
    }
}

Write-Host "Transport modules ready in ${OutDir}:"
Get-Item -LiteralPath (Join-Path $OutDir $olcRtcName), (Join-Path $OutDir $stormDnsName) |
    Select-Object Name, Length | Format-Table -AutoSize | Out-String | Write-Host
