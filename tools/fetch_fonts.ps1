# Downloads pinned Inter, JetBrains Mono and Noto Sans Arabic releases,
# subsets them and installs the exact TTFs bundled into assets/fonts/.
# Run after changing the pinned versions or the subset ranges below.
[CmdletBinding()]
param(
    # Cache for downloaded archives (safe to delete; re-downloaded on demand).
    [string]$CacheDir = "$env:TEMP\fetu-fonts",
    # Python interpreter with the 'fonttools' package (pip install fonttools).
    [string]$Python = 'python'
)

$ErrorActionPreference = 'Stop'

# --- Pinned sources -----------------------------------------------------------
$interUrl = 'https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip'
$interSha256 = '9883FDD4A49D4FB66BD8177BA6625EF9A64AA45899767DDE3D36AA425756B11E'
$jetbrainsUrl = 'https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip'
$jetbrainsSha256 = '6F6376C6ED2960EA8A963CD7387EC9D76E3F629125BC33D1FDCD7EB7012F7BBF'
$notoArabicUrl = 'https://github.com/notofonts/arabic/releases/download/NotoSansArabic-v2.013/NotoSansArabic-v2.013.zip'
$notoArabicSha256 = '1301ACEAEA84C501CF2E6DCFB3182E2328C8EAE5725817FCB239672BDA7154F1'

# Static instances actually used by AppTypography (+ weight overrides in UI):
# Inter 400/500/600/700, JetBrains Mono 400/500/600.
$fontPlan = @(
    @{ Archive = 'Inter';     ZipEntry = 'extras/ttf/Inter-Regular.ttf';         Output = 'Inter-Regular.ttf';           Weight = 400 },
    @{ Archive = 'Inter';     ZipEntry = 'extras/ttf/Inter-Medium.ttf';          Output = 'Inter-Medium.ttf';            Weight = 500 },
    @{ Archive = 'Inter';     ZipEntry = 'extras/ttf/Inter-SemiBold.ttf';        Output = 'Inter-SemiBold.ttf';          Weight = 600 },
    @{ Archive = 'Inter';     ZipEntry = 'extras/ttf/Inter-Bold.ttf';            Output = 'Inter-Bold.ttf';              Weight = 700 },
    @{ Archive = 'JetBrains'; ZipEntry = 'fonts/ttf/JetBrainsMono-Regular.ttf';  Output = 'JetBrainsMono-Regular.ttf';   Weight = 400 },
    @{ Archive = 'JetBrains'; ZipEntry = 'fonts/ttf/JetBrainsMono-Medium.ttf';   Output = 'JetBrainsMono-Medium.ttf';    Weight = 500 },
    @{ Archive = 'JetBrains'; ZipEntry = 'fonts/ttf/JetBrainsMono-SemiBold.ttf'; Output = 'JetBrainsMono-SemiBold.ttf';  Weight = 600 },
    @{ Archive = 'NotoArabic'; ZipEntry = 'NotoSansArabic/hinted/ttf/NotoSansArabic-Regular.ttf';  Output = 'NotoSansArabic-Regular.ttf';  Weight = 400 },
    @{ Archive = 'NotoArabic'; ZipEntry = 'NotoSansArabic/hinted/ttf/NotoSansArabic-Medium.ttf';   Output = 'NotoSansArabic-Medium.ttf';   Weight = 500 },
    @{ Archive = 'NotoArabic'; ZipEntry = 'NotoSansArabic/hinted/ttf/NotoSansArabic-SemiBold.ttf'; Output = 'NotoSansArabic-SemiBold.ttf'; Weight = 600 },
    @{ Archive = 'NotoArabic'; ZipEntry = 'NotoSansArabic/hinted/ttf/NotoSansArabic-Bold.ttf';     Output = 'NotoSansArabic-Bold.ttf';     Weight = 700 }
)

# Inter/JetBrains: Latin (+ extended for provider names), full Cyrillic,
# punctuation, currencies (₽ ₸ €), №, arrows and math signs (− × ↑ ↓).
$latinSubsetUnicodes = 'U+0020-007E,U+00A0-024F,U+0400-052F,U+2000-206F,U+20A0-20BF,U+2100-214F,U+2190-21FF,U+2200-22FF'
# Noto Sans Arabic: Arabic, Arabic Supplement, Extended-A/B and Presentation
# Forms, plus ZWNJ/ZWJ and bidi marks used by Arabic, Persian and Urdu.
$arabicSubsetUnicodes = 'U+0600-06FF,U+0750-077F,U+0870-089F,U+08A0-08FF,U+200C-200F,U+FB50-FDFF,U+FE70-FEFF'

# --- Helpers ------------------------------------------------------------------
function Get-Archive([string]$Url, [string]$Sha256) {
    New-Item -ItemType Directory -Force $CacheDir | Out-Null
    $name = Split-Path -Leaf $Url
    $path = Join-Path $CacheDir $name
    $needsDownload = -not (Test-Path $path)
    if (-not $needsDownload) {
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        $needsDownload = $hash -ne $Sha256
    }
    if ($needsDownload) {
        Write-Host "Downloading $name ..."
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $Url -OutFile $path -UseBasicParsing
    }
    $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($actual -ne $Sha256) { throw "SHA-256 mismatch for $name : $actual" }
    return $path
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

$projectRoot = Split-Path -Parent $PSScriptRoot
$outputDir = Join-Path $projectRoot 'assets\fonts'
New-Item -ItemType Directory -Force $outputDir | Out-Null
$workDir = Join-Path $CacheDir 'work'
if (Test-Path $workDir) { Remove-Item -Recurse -Force $workDir }
New-Item -ItemType Directory -Force $workDir | Out-Null

$interZip = Get-Archive $interUrl $interSha256
$jetbrainsZip = Get-Archive $jetbrainsUrl $jetbrainsSha256
$notoArabicZip = Get-Archive $notoArabicUrl $notoArabicSha256

# The OFL text must ship with the font inside the app. Keep it in sync with
# the exact upstream archive whose binaries are bundled.
$licenseZip = [IO.Compression.ZipFile]::OpenRead($notoArabicZip)
try {
    $licenseEntry = $licenseZip.GetEntry('OFL.txt')
    if ($null -eq $licenseEntry) { throw 'Entry OFL.txt not found in NotoSansArabic archive.' }
    [IO.Compression.ZipFileExtensions]::ExtractToFile(
        $licenseEntry,
        (Join-Path $outputDir 'NotoSansArabic-OFL.txt'),
        $true
    )
} finally { $licenseZip.Dispose() }

$totalRaw = 0L
$totalSubset = 0L
foreach ($font in $fontPlan) {
    # Each plan entry names its archive explicitly (no path-prefix guessing).
    $zipPath = if ($font.Archive -eq 'Inter') {
        $interZip
    } elseif ($font.Archive -eq 'JetBrains') {
        $jetbrainsZip
    } elseif ($font.Archive -eq 'NotoArabic') {
        $notoArabicZip
    } else {
        throw "Unknown font archive: $($font.Archive)"
    }
    $unicodes = if ($font.Archive -eq 'NotoArabic') {
        $arabicSubsetUnicodes
    } else {
        $latinSubsetUnicodes
    }
    $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        $entry = $zip.GetEntry($font.ZipEntry)
        if ($null -eq $entry) { throw "Entry $($font.ZipEntry) not found in $(Split-Path -Leaf $zipPath)" }
        $rawTtf = Join-Path $workDir ($font.ZipEntry -replace '/', '_')
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $rawTtf, $true)
    } finally { $zip.Dispose() }

    $outTtf = Join-Path $outputDir $font.Output
    $subsetArgs = @(
        '-m', 'fontTools.subset', $rawTtf,
        "--output-file=$outTtf",
        "--unicodes=$unicodes",
        '--name-IDs=*', '--name-languages=*',
        '--layout-features=*',
        '--notdef-outline'
    )
    & $Python @subsetArgs
    if ($LASTEXITCODE -ne 0) { throw "pyftsubset failed for $($font.Output)." }

    # Sanity checks: subset must keep its required codepoints (including
    # Urdu-only Arabic letters) and carry the declared weight.
    if ($font.Archive -eq 'NotoArabic') {
        $requiredCodepoints = '0x0627, 0x0628, 0x0679, 0x067E, 0x0688, 0x06AF, 0x06D2'
        $scriptName = 'Arabic/Urdu'
    } else {
        $requiredCodepoints = '0x41, 0x430, 0x401'
        $scriptName = 'Latin/Cyrillic'
    }
    $check = "import sys; from fontTools.ttLib import TTFont; f = TTFont(sys.argv[1]); cmap = f.getBestCmap(); weight = f['OS/2'].usWeightClass; ok = all(c in cmap for c in ($requiredCodepoints)) and weight == int(sys.argv[2]); print(weight); sys.exit(0 if ok else 1)"
    $actualWeight = (& $Python -c $check $outTtf $font.Weight | Select-Object -Last 1)
    if ($LASTEXITCODE -ne 0) { throw "$($font.Output): $scriptName glyphs missing or weight mismatch (expected $($font.Weight), got $actualWeight)." }

    $rawSize = (Get-Item $rawTtf).Length
    $outSize = (Get-Item $outTtf).Length
    $totalRaw += $rawSize
    $totalSubset += $outSize
    Write-Host ("{0,-28} {1,8:N0} KB -> {2,8:N0} KB" -f $font.Output, ($rawSize / 1KB), ($outSize / 1KB))
}

Write-Host ("TOTAL: {0:N0} KB -> {1:N0} KB (subset)" -f ($totalRaw / 1KB), ($totalSubset / 1KB))
Write-Host "Installed to $outputDir"
