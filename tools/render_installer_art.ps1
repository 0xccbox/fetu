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
        [System.Drawing.Color]::FromArgb(255, 15, 22, 34), [System.Drawing.Color]::FromArgb(255, 11, 14, 20))
    $graphics.FillRectangle($background, 0, 0, $width, $height)
    $background.Dispose()

    # Emerald glow behind the mark, matching AppColors.brand (#10B981).
    $glow = [System.Drawing.Drawing2D.PathGradientBrush]::new(
        [System.Drawing.Point[]]@(
            [System.Drawing.Point]::new(0, 0), [System.Drawing.Point]::new(260, 0),
            [System.Drawing.Point]::new(260, 260), [System.Drawing.Point]::new(0, 260)))
    $glow.CenterPoint = [System.Drawing.PointF]::new(130, 130)
    $glow.CenterColor = [System.Drawing.Color]::FromArgb(72, 16, 185, 129)
    $glow.SurroundColors = [System.Drawing.Color[]]@([System.Drawing.Color]::FromArgb(0, 16, 185, 129))
    $graphics.TranslateTransform($logoCenter.X - 130, $logoCenter.Y - 130)
    $graphics.FillRectangle($glow, 0, 0, 260, 260)
    $graphics.ResetTransform()
    $graphics.ScaleTransform($scale * $supersample, $scale * $supersample)
    $glow.Dispose()

    # Signal rings that leave the frame on purpose.
    foreach ($ring in @(@(84, 38), @(112, 24), @(146, 14))) {
        $radius = $ring[0]
        $pen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb($ring[1], 52, 211, 153), 1.4)
        $graphics.DrawEllipse($pen, $logoCenter.X - $radius, $logoCenter.Y - $radius, $radius * 2, $radius * 2)
        $pen.Dispose()
    }

    # Subtle vertical emerald seam fading at top/bottom to separate the sidebar cleanly.
    $seam = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Point]::new(0, 0), [System.Drawing.Point]::new(0, $height),
        [System.Drawing.Color]::FromArgb(0, 52, 211, 153),
        [System.Drawing.Color]::FromArgb(44, 52, 211, 153))
    $blend = [System.Drawing.Drawing2D.ColorBlend]::new(3)
    $blend.Colors = [System.Drawing.Color[]]@(
        [System.Drawing.Color]::FromArgb(0, 52, 211, 153),
        [System.Drawing.Color]::FromArgb(48, 52, 211, 153),
        [System.Drawing.Color]::FromArgb(0, 52, 211, 153))
    $blend.Positions = [single[]]@(0.0, 0.45, 1.0)
    $seam.InterpolationColors = $blend
    $seamPen = [System.Drawing.Pen]::new($seam, 1.0)
    $graphics.DrawLine($seamPen, $width - 0.5, 0.0, $width - 0.5, [single]$height)
    $seamPen.Dispose()
    $seam.Dispose()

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

function New-SmallBadge([int]$PixelSize) {
    $supersample = 2
    $logical = 55.0
    $scale = $PixelSize / $logical
    $bitmap = [System.Drawing.Bitmap]::new(
        $PixelSize * $supersample,
        $PixelSize * $supersample,
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([System.Drawing.Color]::Transparent)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.ScaleTransform($scale * $supersample, $scale * $supersample)

    $icon = [System.Drawing.Image]::FromFile($iconPath)
    try {
        $pad = 3.5
        $graphics.DrawImage($icon, [System.Drawing.RectangleF]::new($pad, $pad, $logical - $pad * 2, $logical - $pad * 2))
    } finally {
        $icon.Dispose()
    }

    $result = [System.Drawing.Bitmap]::new(
        $PixelSize,
        $PixelSize,
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $downscaled = [System.Drawing.Graphics]::FromImage($result)
    $downscaled.Clear([System.Drawing.Color]::Transparent)
    $downscaled.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $downscaled.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $downscaled.DrawImage($bitmap, 0, 0, $PixelSize, $PixelSize)
    $downscaled.Dispose()
    $graphics.Dispose()
    $bitmap.Dispose()
    return $result
}

function New-WizardBack([int]$PixelWidth, [int]$PixelHeight) {
    $bitmap = [System.Drawing.Bitmap]::new($PixelWidth, $PixelHeight)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality

    $bg = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Point]::new(0, 0), [System.Drawing.Point]::new($PixelWidth, $PixelHeight),
        [System.Drawing.Color]::FromArgb(255, 11, 14, 20), [System.Drawing.Color]::FromArgb(255, 15, 22, 34))
    $graphics.FillRectangle($bg, 0, 0, $PixelWidth, $PixelHeight)
    $bg.Dispose()

    $glowW = [int]($PixelWidth * 0.8)
    $glowH = [int]($PixelHeight * 0.8)
    $glow = [System.Drawing.Drawing2D.PathGradientBrush]::new(
        [System.Drawing.Point[]]@(
            [System.Drawing.Point]::new(0, 0), [System.Drawing.Point]::new($glowW, 0),
            [System.Drawing.Point]::new($glowW, $glowH), [System.Drawing.Point]::new(0, $glowH)))
    $glow.CenterPoint = [System.Drawing.PointF]::new($glowW / 2.0, $glowH / 2.0)
    $glow.CenterColor = [System.Drawing.Color]::FromArgb(28, 16, 185, 129)
    $glow.SurroundColors = [System.Drawing.Color[]]@([System.Drawing.Color]::FromArgb(0, 16, 185, 129))
    $graphics.TranslateTransform($PixelWidth - $glowW * 0.58, $PixelHeight - $glowH * 0.52)
    $graphics.FillRectangle($glow, 0, 0, $glowW, $glowH)
    $graphics.ResetTransform()
    $glow.Dispose()

    $graphics.Dispose()
    return $bitmap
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
foreach ($badge in @(@(55, 'wizard-small-100.png'), @(110, 'wizard-small-200.png'))) {
    $small = New-SmallBadge $badge[0]
    try {
        $path = Join-Path $OutDir $badge[1]
        $small.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        Write-Host "Rendered: $path ($($small.Width)x$($small.Height))"
    } finally {
        $small.Dispose()
    }
}
foreach ($back in @(@(600, 400, 'wizard-back-100.png'), @(1200, 800, 'wizard-back-200.png'))) {
    $panel = New-WizardBack $back[0] $back[1]
    try {
        $path = Join-Path $OutDir $back[2]
        $panel.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        Write-Host "Rendered: $path ($($panel.Width)x$($panel.Height))"
    } finally {
        $panel.Dispose()
    }
}
