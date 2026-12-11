# Renders the Inno Setup wizard images from the Fetu brand assets.
# Usage: tools/render_installer_art.ps1
param(
    [string]$OutDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'windows\packaging\art')
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$iconPath = Join-Path $root 'assets\brand\fetu-icon.png'
$fontPath = Join-Path $root 'assets\fonts\Inter-SemiBold.ttf'
if (-not (Test-Path -LiteralPath $iconPath)) { throw "Missing brand icon: $iconPath" }

$fonts = [System.Drawing.Text.PrivateFontCollection]::new()
$fonts.AddFontFile($fontPath)
$wordmarkFont = $fonts.Families[0]

# Logical canvas; every element is positioned in this space and scaled to the output.
$width = 202
$height = 386
$logoCenter = [System.Drawing.PointF]::new(101, 150)
$logoSide = 96

function New-BrandPanel([int]$PixelWidth, [int]$PixelHeight) {
    $supersample = 2
    $scale = $PixelWidth / $width
    $bitmap = [System.Drawing.Bitmap]::new($PixelWidth * $supersample, $PixelHeight * $supersample)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
    $graphics.ScaleTransform($scale * $supersample, $scale * $supersample)

    $background = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Point]::new(0, 0), [System.Drawing.Point]::new($width, $height),
        [System.Drawing.Color]::FromArgb(255, 18, 25, 38), [System.Drawing.Color]::FromArgb(255, 11, 14, 20))
    $graphics.FillRectangle($background, 0, 0, $width, $height)
    $background.Dispose()

    # Emerald glow behind the mark, drawn as a radial gradient that fades to nothing.
    $glow = [System.Drawing.Drawing2D.PathGradientBrush]::new(
        [System.Drawing.Point[]]@(
            [System.Drawing.Point]::new(0, 0), [System.Drawing.Point]::new(260, 0),
            [System.Drawing.Point]::new(260, 260), [System.Drawing.Point]::new(0, 260)))
    $glow.CenterPoint = [System.Drawing.PointF]::new(130, 130)
    $glow.CenterColor = [System.Drawing.Color]::FromArgb(64, 31, 207, 163)
    $glow.SurroundColors = [System.Drawing.Color[]]@([System.Drawing.Color]::FromArgb(0, 31, 207, 163))
    $graphics.TranslateTransform($logoCenter.X - 130, $logoCenter.Y - 130)
    $graphics.FillRectangle($glow, 0, 0, 260, 260)
    $graphics.ResetTransform()
    $graphics.ScaleTransform($scale * $supersample, $scale * $supersample)
    $glow.Dispose()

    # Signal rings that leave the frame on purpose.
    foreach ($ring in @(@(84, 34), @(112, 22), @(146, 13))) {
        $radius = $ring[0]
        $pen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb($ring[1], 94, 234, 212), 1.4)
        $graphics.DrawEllipse($pen, $logoCenter.X - $radius, $logoCenter.Y - $radius, $radius * 2, $radius * 2)
        $pen.Dispose()
    }

    $icon = [System.Drawing.Image]::FromFile($iconPath)
    try {
        $graphics.DrawImage($icon, [System.Drawing.RectangleF]::new(
            $logoCenter.X - $logoSide / 2, $logoCenter.Y - $logoSide / 2, $logoSide, $logoSide))
    } finally {
        $icon.Dispose()
    }

    $format = [System.Drawing.StringFormat]::new()
    $format.Alignment = [System.Drawing.StringAlignment]::Center
    $format.LineAlignment = [System.Drawing.StringAlignment]::Center
    $font = [System.Drawing.Font]::new($wordmarkFont, 25, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $textBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 248, 250, 252))
    $graphics.DrawString('Fetu', $font, $textBrush,
        [System.Drawing.RectangleF]::new(0, 220, $width, 44), $format)
    $textBrush.Dispose()
    $font.Dispose()
    $format.Dispose()

    $result = [System.Drawing.Bitmap]::new($PixelWidth, $PixelHeight)
    $downscaled = [System.Drawing.Graphics]::FromImage($result)
    $downscaled.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $downscaled.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $downscaled.DrawImage($bitmap, 0, 0, $PixelWidth, $PixelHeight)
    $downscaled.Dispose()
    $graphics.Dispose()
    $bitmap.Dispose()
    return $result
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
foreach ($size in @(@(202, 386, 'wizard-left-100.png'), @(430, 824, 'wizard-left-200.png'))) {
    $panel = New-BrandPanel $size[0] $size[1]
    try {
        $path = Join-Path $OutDir $size[2]
        $panel.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        Write-Host "Rendered: $path ($($panel.Width)x$($panel.Height))"
    } finally {
        $panel.Dispose()
    }
}
