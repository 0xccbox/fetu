# Собирает закреплённый модуль shoes с настольным режимом stdin.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('windows', 'linux')]
    [string]$Os,
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64',
    [Parameter(Mandatory = $true)]
    [string]$OutDir
)

$ErrorActionPreference = 'Stop'
$version = 'v0.3.8'
$revision = '7680938b96a245a21d9e481ad009205b956e4436'
$machine = if ($Arch -eq 'amd64') { 'x86_64' } else { 'aarch64' }
$target = if ($Os -eq 'windows') { "$machine-pc-windows-msvc" } else { "$machine-unknown-linux-gnu" }
$exe = if ($Os -eq 'windows') { 'shoes.exe' } else { 'shoes' }
$patch = Join-Path $PSScriptRoot 'shoes_desktop_patches/0001-stdin.patch'

$tempRoot = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path
$workDir = Join-Path $tempRoot ('fetu-shoes-desktop-' + [Guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $workDir)
$source = Join-Path $workDir 'source'
$targetDir = Join-Path $workDir 'target'
try {
    & git clone -q -c core.autocrlf=false --depth 1 --branch $version https://github.com/cfal/shoes.git $source
    if ($LASTEXITCODE -ne 0) { throw "Could not fetch shoes $version." }
    $actual = & git -C $source rev-parse HEAD
    if ($LASTEXITCODE -ne 0 -or $actual -ne $revision) { throw "Unexpected shoes $version revision." }
    & git -C $source apply --whitespace=error $patch
    if ($LASTEXITCODE -ne 0) { throw 'Could not apply the desktop stdin patch.' }

    Push-Location -LiteralPath $source
    try {
        & cargo build --locked --release --bin shoes --target $target --target-dir $targetDir
        if ($LASTEXITCODE -ne 0) { throw "Could not build shoes for $target." }
    } finally {
        Pop-Location
    }

    $prepared = Join-Path $workDir 'module'
    [void](New-Item -ItemType Directory -Path $prepared)
    Copy-Item -LiteralPath (Join-Path $targetDir "$target/release/$exe") -Destination $prepared
    foreach ($item in 'LICENSE', 'THIRD_PARTY_NOTICES.md', 'licenses') {
        Copy-Item -LiteralPath (Join-Path $source $item) -Destination $prepared -Recurse
    }
    "https://github.com/cfal/shoes/tree/$revision" | Set-Content -LiteralPath (Join-Path $prepared 'SOURCE.txt') -Encoding ascii
    Copy-Item -LiteralPath $patch -Destination $prepared
    if ($Os -eq 'windows') {
        & (Join-Path $PSScriptRoot 'fetch_wintun.ps1') -OutDir $prepared -Arch $Arch
    }

    $destination = New-Item -ItemType Directory -Path $OutDir -Force
    Get-ChildItem -LiteralPath $prepared | Copy-Item -Destination $destination.FullName -Recurse -Force
} finally {
    $resolved = (Resolve-Path -LiteralPath $workDir).Path
    if ($resolved -ceq $workDir -and (Split-Path -Parent $resolved) -ceq $tempRoot) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
