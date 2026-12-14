# По умолчанию: релизный APK для прямой установки и AAB для Google Play.
# С -Apk: только релизный APK для ARM64.
# С -Universal: отладочный APK для ARM64-телефона или x64-эмулятора, без ключа релиза.
# В обоих релизных форматах используется единое ядро sing-box-lx (libbox.aar).
param(
    [switch]$Universal,
    [switch]$Apk
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'android_cores.ps1')
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    if (-not (Test-FetuAndroidCores)) {
        throw 'Не хватает нативных ядер Android (см. список выше).'
    }

    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Зависимости не совпали с pubspec.lock. Сборка отменена.' }

    if ($Universal) {
        & flutter build apk --no-pub --debug --target-platform android-arm64,android-x64
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать отладочный APK.' }
        return
    }

    if (-not (Test-Path -LiteralPath 'android/key.properties' -PathType Leaf)) {
        throw 'Для релизной сборки нужен android/key.properties. Запустите .\tools\init_android_signing.ps1.'
    }

    & flutter analyze --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Не прошла проверка flutter analyze. Сборка отменена.' }

    & flutter test --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Не прошла проверка flutter test. Сборка отменена.' }

    $verifyAndroid = '.github/scripts/verify_android_release.ps1'
    & flutter build apk --no-pub --release --obfuscate '--split-debug-info=build/symbols/android-apk' --target-platform android-arm64
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный релизный APK.' }

    $apkPath = 'build/app/outputs/flutter-apk/app-release.apk'
    & $verifyAndroid -Artifact $apkPath
    $hash = (Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host "Собран подписанный APK: $apkPath"
    Write-Host "SHA-256: $hash"

    if (-not $Apk) {
        & flutter build appbundle --no-pub --release --obfuscate '--split-debug-info=build/symbols/android-aab' --target-platform android-arm64 --dart-define=FETU_PLAY_BUILD=true
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный AAB.' }

        $aabPath = 'build/app/outputs/bundle/release/app-release.aab'
        & $verifyAndroid -Artifact $aabPath
        $hash = (Get-FileHash -LiteralPath $aabPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Write-Host "Собран подписанный AAB: $aabPath"
        Write-Host "SHA-256: $hash"
    }
    Write-Host 'Сохраните build/symbols для расшифровки отчётов о сбоях.'
} finally {
    Pop-Location
}
