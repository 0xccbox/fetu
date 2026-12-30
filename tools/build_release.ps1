# По умолчанию: релизные APK (ARM64 для телефонов и универсальный ARM для Android TV) и AAB для Google Play.
# С -Apk: только релизные APK (ARM64 и универсальный ARM для Android TV).
# С -Universal: отладочный APK для ARM64-телефона или x64-эмулятора, без ключа релиза.
# Во всех релизных форматах используется единое ядро sing-box-lx (libbox.aar).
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

    $go = Get-Command go -ErrorAction SilentlyContinue
    if (-not $go) { throw 'Для сборки модулей OlcRTC/StormDNS нужен Go.' }
    $modulesOut = 'build/transport-modules/android-arm64'
    & (Join-Path $PSScriptRoot 'build_transport_modules.ps1') -Os android -Arch arm64 -OutDir $modulesOut
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать модули OlcRTC/StormDNS для Android.' }
    $jniDir = 'android/app/src/main/jniLibs/arm64-v8a'
    New-Item -ItemType Directory -Force -Path $jniDir | Out-Null
    Copy-Item -LiteralPath (Join-Path $modulesOut 'libolcrtc.so'), (Join-Path $modulesOut 'libstormdns.so') -Destination $jniDir -Force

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
    $apkDir = 'build/app/outputs/flutter-apk'
    $apkOutput = Join-Path $apkDir 'app-release.apk'

    # Не добавлять --no-pub: Flutter должен пересоздать список Android-плагинов
    # в режиме release, иначе в нём может остаться integration_test после тестов.
    # Универсальный APK для Android TV (32- и 64-битный ARM) собираем первым,
    # чтобы в app-release.apk после сборки остался основной ARM64-APK для телефонов.
    & flutter build apk --release --obfuscate '--split-debug-info=build/symbols/android-tv-apk' --target-platform android-arm,android-arm64
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать универсальный APK для Android TV.' }
    & $verifyAndroid -Artifact $apkOutput -ExpectedAbis 'arm64-v8a,armeabi-v7a'
    if ($LASTEXITCODE -ne 0) { throw 'Универсальный APK для Android TV не прошёл проверку.' }
    $tvApkPath = Join-Path $apkDir 'Fetu-android-tv.apk'
    Copy-Item -LiteralPath $apkOutput -Destination $tvApkPath -Force
    $hash = (Get-FileHash -LiteralPath $tvApkPath -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host "Собран APK для Android TV (ARM64 + ARM32): $tvApkPath"
    Write-Host "SHA-256: $hash"

    & flutter build apk --release --obfuscate '--split-debug-info=build/symbols/android-apk' --target-platform android-arm64
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный релизный APK.' }
    & $verifyAndroid -Artifact $apkOutput -ExpectedAbis 'arm64-v8a'
    if ($LASTEXITCODE -ne 0) { throw 'Подписанный релизный APK не прошёл проверку.' }
    $arm64ApkPath = Join-Path $apkDir 'Fetu-android-arm64.apk'
    Copy-Item -LiteralPath $apkOutput -Destination $arm64ApkPath -Force
    $hash = (Get-FileHash -LiteralPath $arm64ApkPath -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host "Собран подписанный APK для ARM64: $arm64ApkPath"
    Write-Host "SHA-256: $hash"

    if (-not $Apk) {
        & flutter build appbundle --release --obfuscate '--split-debug-info=build/symbols/android-aab' --target-platform android-arm64 --dart-define=FETU_PLAY_BUILD=true
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать подписанный AAB.' }

        $aabPath = 'build/app/outputs/bundle/release/app-release.aab'
        & $verifyAndroid -Artifact $aabPath -ExpectedAbis 'arm64-v8a'
        $hash = (Get-FileHash -LiteralPath $aabPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Write-Host "Собран подписанный AAB: $aabPath"
        Write-Host "SHA-256: $hash"
    }
    Write-Host 'Сохраните build/symbols для расшифровки отчётов о сбоях.'
} finally {
    Pop-Location
}
