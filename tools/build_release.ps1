# По умолчанию: подписанный Android App Bundle для закрытого тестирования.
# С -Universal: отладочный APK для ARM64-телефона или x64-эмулятора, без ключа релиза.
param([switch]$Universal)

$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    if ($Universal) {
        & flutter build apk --debug --target-platform android-arm64,android-x64
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать отладочный APK.' }
        return
    }

    if (-not (Test-Path -LiteralPath 'android/key.properties' -PathType Leaf)) {
        throw 'Для релизного AAB нужен android/key.properties. См. раздел «Релизная сборка Android» в README.'
    }

    & flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'Не прошла проверка flutter analyze. Сборка отменена.' }

    & flutter test
    if ($LASTEXITCODE -ne 0) { throw 'Не прошла проверка flutter test. Сборка отменена.' }

    $symbolsDir = 'build/symbols'
    & flutter build appbundle --release --obfuscate "--split-debug-info=$symbolsDir" --target-platform android-arm64
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный AAB.' }

    Write-Host 'Собран подписанный AAB: build/app/outputs/bundle/release/app-release.aab'
    Write-Host "Сохраните $symbolsDir для расшифровки отчётов о сбоях. Не публикуйте его."
} finally {
    Pop-Location
}
