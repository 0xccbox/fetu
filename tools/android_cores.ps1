# Нативное ядро Android для сборки Fetu: sing-box-lx (libbox.aar).
#
# Библиотека не хранится в Git, поэтому перед запуском или сборкой проверяем
# её наличие и подсказываем, как скачать проверенный AAR.
# Подключение: . "$PSScriptRoot\android_cores.ps1"

# Только факты о файле ядра. Путь к корню проекта передаётся параметром,
# чтобы проверку можно было прогнать на временной папке в самопроверке.
function Get-FetuAndroidCoresStatus {
    param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))

    $libbox = Join-Path $ProjectRoot 'android\app\libs\libbox.aar'
    $libboxOverride = $env:FETU_ANDROID_LIBBOX
    if ($libboxOverride) {
        $candidate = $libboxOverride.Trim()
        if ($candidate) {
            if (-not [IO.Path]::IsPathRooted($candidate)) {
                $candidate = Join-Path $ProjectRoot $candidate
            }
            $libbox = $candidate
        }
    }

    return [pscustomobject]@{
        HasLibbox = Test-Path -LiteralPath $libbox -PathType Leaf
    }
}

# Печатает отчёт и возвращает $true, если сборку можно запускать.
function Test-FetuAndroidCores {
    param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))

    $status = Get-FetuAndroidCoresStatus -ProjectRoot $ProjectRoot
    if (-not $status.HasLibbox) {
        Write-Host '  ❌ Сборка невозможна — не хватает нативного ядра Android:' -ForegroundColor Red
        Write-Host '      • android\app\libs\libbox.aar (загрузка: tools\fetch_android_libbox.ps1)' -ForegroundColor Red
        return $false
    }

    Write-Host '  ✅ Ядро на месте: sing-box-lx (libbox.aar)' -ForegroundColor Green
    return $true
}
