# По умолчанию: подписанный Android App Bundle (AAB) для Google Play.
# С -Apk: подписанный релизный APK для ARM64 (GitHub Releases / прямая установка).
# С -Universal: отладочный APK для ARM64-телефона или x64-эмулятора, без ключа релиза.
param(
    [switch]$Universal,
    [switch]$Apk
)

$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    if ($Universal) {
        & flutter build apk --debug --target-platform android-arm64,android-x64
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать отладочный APK.' }
        return
    }

    if (-not (Test-Path -LiteralPath 'android/key.properties' -PathType Leaf)) {
        throw 'Для релизной сборки нужен android/key.properties. Запустите .\tools\init_android_signing.ps1.'
    }

    & flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'Не прошла проверка flutter analyze. Сборка отменена.' }

    & flutter test
    if ($LASTEXITCODE -ne 0) { throw 'Не прошла проверка flutter test. Сборка отменена.' }

    $symbolsDir = 'build/symbols'
    if ($Apk) {
        & flutter build apk --release --obfuscate "--split-debug-info=$symbolsDir" --target-platform android-arm64
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный релизный APK.' }

        $apkPath = 'build/app/outputs/flutter-apk/app-release.apk'
        $hash = (Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Write-Host "Собран подписанный APK: $apkPath"
        Write-Host "SHA-256: $hash"
        Write-Host "Сохраните $symbolsDir для расшифровки отчётов о сбоях. Не публикуйте его."
        return
    }

    & flutter build appbundle --release --obfuscate "--split-debug-info=$symbolsDir" --target-platform android-arm64
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный AAB.' }

    Write-Host 'Собран подписанный AAB: build/app/outputs/bundle/release/app-release.aab'
    Write-Host "Сохраните $symbolsDir для расшифровки отчётов о сбоях. Не публикуйте его."
} finally {
    Pop-Location
}
