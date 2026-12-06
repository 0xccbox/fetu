# Builds and verifies a candidate AAR without touching android/app/libs/.
# SourceRepository must contain the upstream sing-box v1.14.7 commit.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)] [string]$SourceRepository,
    [string]$AndroidSdk = $env:ANDROID_HOME
)

$ErrorActionPreference = 'Stop'
# v1.14.7: REALITY-клиент больше не вырезает X25519MLKEM768 из ClientHello,
# поэтому sing-box снова проходит handshake против xray-core >= v26.9.8
# (без этого узлы VLESS Reality новых провайдеров падают с
# "reality verification failed", см. SagerNet/sing-box#4520).
$version = '1.14.7'
$commit = '36c518d82febfc36a2ce65ab5557ab14948e9afa'
$ndkRevision = '26.3.11579264'
$bindingGenerator = 'github.com/sagernet/gomobile@v0.1.12'
$generatorChecksum = 'h1:XwzjZaclFF96deLqwAgK8gU3w0M2A8qxgDmhV+A0wjg='
# with_conntrack удалён из апстрима (тег больше не существует). with_naive_outbound
# НЕ включаем: sing-box 'naive' тянет cronet-go/libcronet.a, который NDK r26 линковать
# не умеет; приложение реализует Naive через http-outbound (type: http + TLS + utls).
# grpcnotrace и ts_omit_* отсекают неиспользуемую отладку gRPC и модули Tailscale.
$tags = 'with_gvisor,with_quic,with_wireguard,with_utls,with_clash_api,with_low_memory,grpcnotrace,ts_omit_logtail,ts_omit_ssh,ts_omit_drive,ts_omit_taildrop,ts_omit_webclient,ts_omit_doctor,ts_omit_capture,ts_omit_kube,ts_omit_aws,ts_omit_synology,ts_omit_bird'

function Invoke-BuildTool([string]$Executable, [string[]]$Arguments) {
    # Legacy PowerShell treats ordinary native stderr as an error when set to Stop.
    $ErrorActionPreference = 'Continue'
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path -Leaf $Executable) failed (exit $LASTEXITCODE)." }
}

if (-not $AndroidSdk) { $AndroidSdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$AndroidSdk = (Resolve-Path -LiteralPath $AndroidSdk).Path
$androidJar = Join-Path $AndroidSdk 'platforms\android-34\android.jar'
$ndk = Join-Path $AndroidSdk "ndk\$ndkRevision"
$llvmBin = Join-Path $ndk 'toolchains\llvm\prebuilt\windows-x86_64\bin'
$readelf = Join-Path $llvmBin 'llvm-readelf.exe'
$clang = Join-Path $llvmBin 'x86_64-linux-android24-clang.cmd'
$clangxx = Join-Path $llvmBin 'x86_64-linux-android24-clang++.cmd'
if (-not $env:JAVA_HOME) { throw 'Set JAVA_HOME to a JDK 17 installation.' }
$javaBin = Join-Path $env:JAVA_HOME 'bin'
$javac = Join-Path $javaBin 'javac.exe'
foreach ($file in @($androidJar, $readelf, $clang, $clangxx, $javac)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Required tool or SDK file not found: $file" }
}
if ((Invoke-BuildTool $javac @('-version')) -notmatch '^javac 17(\.|$)') { throw 'JDK 17 is required.' }
$go = (Get-Command go.exe -CommandType Application).Source
$git = (Get-Command git.exe -CommandType Application).Source
$upstream = (Resolve-Path -LiteralPath $SourceRepository).Path

$projectRoot = Split-Path -Parent $PSScriptRoot
# Keep verified artifacts outside build/, which Flutter and Gradle clean delete.
$outputDir = Join-Path $projectRoot 'local-artifacts\android'
$workDir = Join-Path $projectRoot 'build'
$run = Join-Path $workDir ([guid]::NewGuid().ToString('N').Substring(0, 8))
foreach ($dir in @((Split-Path -Parent $outputDir), $outputDir, $workDir, $run)) {
    $item = Get-Item -LiteralPath $dir -Force -ErrorAction SilentlyContinue
    if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Build directory cannot be a link: $dir"
    }
}
$bin = Join-Path $run 'bin'
$tmp = Join-Path $run 'tmp'
$source = Join-Path $run 'source'
$archive = Join-Path $run 'source.zip'
$aar = Join-Path $run 'libbox.aar'

$changedEnv = @{
    PATH = "$bin;$javaBin;$llvmBin;$env:PATH"
    ANDROID_HOME = $AndroidSdk
    ANDROID_NDK_HOME = $ndk
    TEMP = $tmp
    TMP = $tmp
    GOTMPDIR = $tmp
    GOTOOLCHAIN = 'local'
    GOWORK = 'off'
    GOENV = 'off'
    GOFLAGS = $null
    GOOS = $null
    GOARCH = $null
    GOAMD64 = $null
    GOARM64 = $null
    GOEXPERIMENT = $null
    CGO_ENABLED = $null
    CGO_CFLAGS = $null
    CGO_CXXFLAGS = $null
    CGO_CPPFLAGS = $null
    CGO_LDFLAGS = $null
    # gobind loads Android packages before gomobile sets the per-ABI compiler.
    CC = $clang
    CXX = $clangxx
    GIT_NO_REPLACE_OBJECTS = '1'
}
$originalEnv = @{}
try {
    New-Item -ItemType Directory -Force -Path $bin, $tmp | Out-Null
    foreach ($name in $changedEnv.Keys) {
        $originalEnv[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $changedEnv[$name], 'Process')
    }
    if ((Invoke-BuildTool $go @('version')) -ne 'go version go1.27.4 windows/amd64') {
        throw 'Use Go 1.27.4 for Windows x64 to reproduce this build.'
    }

    # Export only the pinned source. gomobile writes generated files into its source tree.
    Invoke-BuildTool $git @('-C', $upstream, 'archive', '--format=zip', "--output=$archive", $commit)
    Expand-Archive -LiteralPath $archive -DestinationPath $source
    $gomobile = Join-Path $bin 'gomobile.exe'
    Invoke-BuildTool $go @('-C', $source, 'build', '-mod=readonly', '-trimpath', '-o', $gomobile, 'github.com/sagernet/gomobile/cmd/gomobile')
    $gen = (Invoke-BuildTool $go @('-C', $source, 'mod', 'download', '-json', $bindingGenerator)) -join "`n" | ConvertFrom-Json
    if ($gen.Sum -cne $generatorChecksum) { throw 'Unexpected gobind module checksum.' }
    Invoke-BuildTool $go @('-C', $gen.Dir, 'build', '-mod=readonly', '-trimpath', '-o', (Join-Path $bin 'gobind.exe'), './cmd/gobind')

    $ldFlags = "-X github.com/sagernet/sing-box/constant.Version=$version -s -w -buildid= -checklinkname=0 -extldflags=-Wl,-z,max-page-size=16384,-z,common-page-size=16384"
    Push-Location -LiteralPath $source
    try {
        # Load the Android package first: gobind otherwise hides cold-cache
        # package-loading errors behind its generic "no exported names" message.
        $pkg = 'github.com/sagernet/sing-box/experimental/libbox'
        $env:GOOS = 'android'
        $env:GOARCH = 'amd64'
        $env:CGO_ENABLED = '1'
        Invoke-BuildTool $go @('list', '-mod=readonly', '-tags', $tags, $pkg) | Out-Null
        [Environment]::SetEnvironmentVariable('GOOS', $null, 'Process')
        [Environment]::SetEnvironmentVariable('GOARCH', $null, 'Process')
        [Environment]::SetEnvironmentVariable('CGO_ENABLED', $null, 'Process')
        Invoke-BuildTool $gomobile @('bind', '-o', $aar, '-target', 'android/arm64,android/amd64', '-androidapi', '24',
            '-javapkg=io.nekohasekai', '-libname=box', '-bootclasspath', $androidJar, '-trimpath', '-buildvcs=false',
            "-ldflags=$ldFlags", '-tags', $tags, 'github.com/sagernet/sing-box/experimental/libbox')
    } finally { Pop-Location }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($aar)
    try {
        $machines = [ordered]@{'arm64-v8a' = 'AArch64'; 'x86_64' = 'Advanced Micro Devices X86-64'}
        foreach ($abi in $machines.Keys) {
            $entry = $zip.GetEntry("jni/$abi/libbox.so")
            if ($null -eq $entry) { throw "Missing libbox.so for $abi." }
            $so = Join-Path $run "libbox-$abi.so"
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $so)
            $report = (Invoke-BuildTool $readelf @('-h', '-lW', $so)) -join "`n"
            if ($report -notmatch '(?m)^\s*Class:\s*ELF64\s*$' -or
                $report -notmatch '(?m)^\s*Type:\s*DYN\b' -or
                $report -notmatch "(?m)^\s*Machine:\s*$([regex]::Escape($machines[$abi]))\s*$") {
                throw "Unexpected ELF class, type, or machine for $abi."
            }
            $loads = [regex]::Matches($report, '(?m)^\s*LOAD\s+0x([0-9a-fA-F]+)\s+0x([0-9a-fA-F]+)[^\r\n]+\s+0x([0-9a-fA-F]+)[ \t]*$')
            if ($loads.Count -eq 0 -or $loads.Count -ne [regex]::Matches($report, '(?m)^\s*LOAD[ \t]').Count) {
                throw "Could not read the LOAD segments for $abi."
            }
            foreach ($load in $loads) {
                $offset = [Convert]::ToUInt64($load.Groups[1].Value, 16)
                $address = [Convert]::ToUInt64($load.Groups[2].Value, 16)
                $align = [Convert]::ToUInt64($load.Groups[3].Value, 16)
                if ($align -lt 16384 -or ($align -band ($align - 1)) -ne 0 -or ($offset -band 16383) -ne ($address -band 16383)) {
                    throw "libbox.so for $abi has a LOAD segment that is not 16 KB aligned."
                }
            }
            Write-Host "$abi`: all LOAD segments are aligned to at least 16 KB."
        }
    } finally { $zip.Dispose() }

    # Publish by same-volume move to a unique new name, never overwrite a working AAR.
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    $candidate = Join-Path $outputDir "libbox-$((Get-Item -LiteralPath $run).Name).aar"
    [IO.File]::Move($aar, $candidate)
    Write-Host "Verified candidate: $candidate"
    Get-FileHash -LiteralPath $candidate -Algorithm SHA256
} finally {
    foreach ($name in $originalEnv.Keys) {
        [Environment]::SetEnvironmentVariable($name, $originalEnv[$name], 'Process')
    }
    $resolvedRun = Resolve-Path -LiteralPath $run -ErrorAction SilentlyContinue
    if ($null -ne $resolvedRun -and $resolvedRun.Path -eq $run -and (Split-Path -Parent $resolvedRun.Path) -eq $workDir) {
        Remove-Item -LiteralPath $resolvedRun.Path -Recurse -Force
    }
}
