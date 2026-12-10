# Нативные ядра Android для стандартной сборки Fetu.
#
# Стандартный APK всегда содержит оба ядра: sing-box (libbox.aar) и shoes
# (libshoes.so). Библиотеки не хранятся в Git, поэтому перед запуском или
# сборкой проверяем их наличие и говорим понятным языком, чего не хватает.
# Подключение: . "$PSScriptRoot\android_cores.ps1"

# Только факты о файлах ядер. Путь к корню проекта передаётся параметром,
# чтобы проверку можно было прогнать на временной папке в самопроверке.
function Get-FetuAndroidCoresStatus {
    param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))

    $libbox = Join-Path $ProjectRoot 'android\app\libs\libbox.aar'
    $shoesArm64 = Join-Path $ProjectRoot 'android\app\libs\shoes\arm64-v8a\libshoes.so'
    $shoesX64 = Join-Path $ProjectRoot 'android\app\libs\shoes\x86_64\libshoes.so'
    # Разработчик может подменить или отключить sing-box через переменную
    # окружения: `none` отключает ядро, любой другой путь проверяем сами —
    # иначе опечатка выглядела бы как «ядра на месте», а упал бы Gradle.
    $libboxOverride = $env:FETU_ANDROID_LIBBOX
    $libboxDisabled = $libboxOverride -and $libboxOverride.Trim().Equals('none', [StringComparison]::OrdinalIgnoreCase)
    if ($libboxOverride -and -not $libboxDisabled) {
        $candidate = $libboxOverride.Trim()
        if (-not [IO.Path]::IsPathRooted($candidate)) {
            $candidate = Join-Path $ProjectRoot $candidate
        }
        $libbox = $candidate
    }
    $requiresLibbox = -not $libboxDisabled

    return [pscustomobject]@{
        RequiresLibbox = $requiresLibbox
        HasLibbox = Test-Path -LiteralPath $libbox -PathType Leaf
        HasShoesArm64 = Test-Path -LiteralPath $shoesArm64 -PathType Leaf
        HasShoesX64 = Test-Path -LiteralPath $shoesX64 -PathType Leaf
    }
}

# Печатает отчёт и возвращает $true, если стандартную сборку можно запускать.
function Test-FetuAndroidCores {
    param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))

    $status = Get-FetuAndroidCoresStatus -ProjectRoot $ProjectRoot
    $missing = @()
    if ($status.RequiresLibbox -and -not $status.HasLibbox) {
        $missing += 'ядро sing-box — android\app\libs\libbox.aar (сборка: tools\build_android_libbox.ps1)'
    }
    if (-not $status.HasShoesArm64) {
        $missing += 'ядро shoes для телефонов — android\app\libs\shoes\arm64-v8a\libshoes.so (сборка: tools\build_shoes_android.sh в Git Bash)'
    }

    if ($missing.Count -gt 0) {
        Write-Host '  ❌ Стандартная сборка невозможна — не хватает нативных ядер:' -ForegroundColor Red
        foreach ($item in $missing) { Write-Host "      • $item" -ForegroundColor Red }
        return $false
    }

    # Эмулятор без своей библиотеки shoes не должен удивлять: выбор ядра там
    # пропадёт молча, поэтому говорим об этом заранее.
    Write-Host '  ✅ Ядра на месте: sing-box + shoes' -ForegroundColor Green
    if (-not $status.HasShoesX64) {
        Write-Host '  ℹ️  Нет shoes для x86_64: на эмуляторе будет доступен только sing-box.' -ForegroundColor Yellow
    }
    return $true
}
