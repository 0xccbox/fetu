# Подготавливает официальную подписанную Wintun DLL вместе с её лицензией.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$OutDir,
    [ValidateSet('amd64', 'arm64')]
    [string]$Arch = 'amd64'
)

$ErrorActionPreference = 'Stop'
$version = '0.14.1'
$expectedDigest = '07c256185d6ee3652e09fa55c0b673e2624b565e02c4b9091c79ca7d2f24ef51'

$download = Invoke-WebRequest -UseBasicParsing -Uri "https://www.wintun.net/builds/wintun-$version.zip"
$archiveBytes = [byte[]]$download.Content
$sha256 = [System.Security.Cryptography.SHA256]::Create()
try {
    $actualDigest = [BitConverter]::ToString($sha256.ComputeHash($archiveBytes)).Replace('-', '')
    if ($actualDigest -ine $expectedDigest) {
        throw "Wintun $version archive SHA-256 mismatch."
    }
} finally {
    $sha256.Dispose()
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipArchive]::new([System.IO.MemoryStream]::new($archiveBytes))
try {
    $files = [ordered]@{
        'Wintun-LICENSE.txt' = $archive.GetEntry('wintun/LICENSE.txt')
        'wintun.dll' = $archive.GetEntry("wintun/bin/$Arch/wintun.dll")
    }
    foreach ($entry in $files.Values) {
        if ($null -eq $entry -or $entry.Length -eq 0) {
            throw "Wintun $version archive is missing the driver or its license."
        }
    }
    $destination = New-Item -ItemType Directory -Path $OutDir -Force
    foreach ($file in $files.GetEnumerator()) {
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile(
            $file.Value, (Join-Path $destination.FullName $file.Key), $true)
    }
} finally {
    $archive.Dispose()
}
