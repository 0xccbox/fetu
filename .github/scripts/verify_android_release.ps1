param(
    [Parameter(Mandatory)]
    [string]$Artifact,
    [string[]]$ExpectedAbis = @()
)

$ErrorActionPreference = 'Stop'
$artifactPath = (Get-Item -LiteralPath $Artifact).FullName
$extension = [IO.Path]::GetExtension($artifactPath)
if ($extension -notin '.apk', '.aab') { throw 'Ожидается APK или AAB.' }
$isBundle = $extension -eq '.aab'
$ExpectedSignerSha256 = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'android-release-cert.sha256') -Raw).Trim()
if ($ExpectedSignerSha256 -notmatch '\A[0-9A-Fa-f]{64}\z') {
    throw 'Не задан корректный ожидаемый отпечаток сертификата Android (SHA-256).'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($artifactPath)
try {
    $entries = $zip.Entries.FullName
} finally {
    $zip.Dispose()
}
if ($entries.Count -ne @($entries | Sort-Object -CaseSensitive -Unique).Count) {
    throw 'В архиве Android есть повторяющиеся пути.'
}

$allowedApkAbis = @('arm64-v8a', 'armeabi-v7a')
$actualAbis = @('arm64-v8a')
if ($isBundle) {
    foreach ($required in @('libbox.so', 'libolcrtc.so', 'libstormdns.so')) {
        if ($entries -cnotcontains "base/lib/arm64-v8a/$required") {
            throw "В AAB нет base/lib/arm64-v8a/$required."
        }
    }
    if ($entries -cmatch '^(?:[^/]+/)?lib/(?!arm64-v8a/)[^/]+/.+\.so$') {
        throw 'AAB для Google Play должен содержать нативные библиотеки только для arm64-v8a.'
    }
} else {
    # Прямой APK теперь бывает arm64-only, arm32-only или универсальным ARM
    # (arm64-v8a + armeabi-v7a) для Android TV. В каждой ABI должны лежать
    # движок Flutter, AOT-код приложения и ядро sing-box-lx.
    $apkAbis = @($entries | Where-Object { $_ -cmatch '^lib/[^/]+/.+\.so$' } |
        ForEach-Object { ($_ -split '/')[1] } | Sort-Object -Unique)
    if ($apkAbis.Count -eq 0) {
        throw 'В APK нет нативных библиотек Android.'
    }
    $unexpectedAbis = @($apkAbis | Where-Object { $_ -cnotin $allowedApkAbis })
    if ($unexpectedAbis.Count -gt 0) {
        throw "APK содержит неподдерживаемую ABI: $($unexpectedAbis -join ', ')."
    }
    $allNativeEntries = @($entries | Where-Object { $_ -cmatch '\.so$' })
    $nativeLibraryEntries = @($entries | Where-Object { $_ -cmatch '^lib/[^/]+/.+\.so$' })
    if ($allNativeEntries.Count -ne $nativeLibraryEntries.Count) {
        throw 'APK содержит .so вне каталогов lib/<abi>/.'
    }
    foreach ($abi in $apkAbis) {
        $requiredLibs = @('libbox.so', 'libflutter.so', 'libapp.so')
        if ($abi -ceq 'arm64-v8a') {
            $requiredLibs += @('libolcrtc.so', 'libstormdns.so')
        }
        foreach ($required in $requiredLibs) {
            if ($entries -cnotcontains "lib/$abi/$required") {
                throw "В APK для $abi нет lib/$abi/$required."
            }
        }
    }
    $actualAbis = @($apkAbis)
}
$wantedAbis = @($ExpectedAbis | ForEach-Object { $_ -split ',' } |
    ForEach-Object { $_.Trim() } | Where-Object { $_ } | Sort-Object -Unique)
if ($wantedAbis.Count -gt 0) {
    $actualSorted = @($actualAbis | Sort-Object)
    $wantedSorted = @($wantedAbis | Sort-Object)
    if (($actualSorted -join ',') -cne ($wantedSorted -join ',')) {
        throw "Неверный набор ABI: в артефакте [$($actualSorted -join ', ')], ожидалось [$($wantedSorted -join ', ')]."
    }
}
$verifiedAbis = $actualAbis -join ', '

if ($isBundle) {
    $javaName = if ($env:OS -eq 'Windows_NT') { 'java.exe' } else { 'java' }
    $java = if ($env:JAVA_HOME) {
        Join-Path $env:JAVA_HOME "bin/$javaName"
    } else {
        (Get-Command $javaName -CommandType Application).Source
    }
    & $java (Join-Path $PSScriptRoot 'VerifyAabSignature.java') $artifactPath $ExpectedSignerSha256
    if ($LASTEXITCODE -ne 0) { throw 'AAB не прошёл проверку подписи.' }

    # Сверяем архив до запуска, чтобы проверка AAB выполнялась известной версией.
    $bundletoolVersion = '1.18.3'
    $bundletoolHash = 'a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29'
    $tempDir = Join-Path ([IO.Path]::GetTempPath()) "fetu-bundletool-$([Guid]::NewGuid())"
    New-Item -ItemType Directory -Path $tempDir | Out-Null
    try {
        $bundletool = Join-Path $tempDir "bundletool-all-$bundletoolVersion.jar"
        $bundletoolUrl = "https://github.com/google/bundletool/releases/download/$bundletoolVersion/bundletool-all-$bundletoolVersion.jar"
        $curl = Get-Command curl -CommandType Application -ErrorAction Stop | Select-Object -First 1 -ExpandProperty Source
        & $curl -fLsS --connect-timeout 20 --max-time 180 -o $bundletool $bundletoolUrl
        if ($LASTEXITCODE -ne 0 -or (Get-FileHash -LiteralPath $bundletool -Algorithm SHA256).Hash -ne $bundletoolHash) {
            throw 'Не удалось получить bundletool с закреплённым SHA-256.'
        }
        & $java -jar $bundletool validate "--bundle=$artifactPath"
        if ($LASTEXITCODE -ne 0) { throw 'bundletool отклонил структуру AAB.' }
        $bundleConfig = & $java -jar $bundletool dump config "--bundle=$artifactPath"
        if ($LASTEXITCODE -ne 0 -or -not ($bundleConfig -cmatch '\bPAGE_ALIGNMENT_16K\b')) {
            throw 'В AAB не задано выравнивание нативных библиотек на 16 КБ.'
        }
        $manifestOutput = & $java -jar $bundletool dump manifest "--bundle=$artifactPath" --module=base
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось проверить манифест AAB.' }
    } finally {
        Remove-Item -LiteralPath $tempDir -Recurse -Force
    }
    [xml]$manifest = $manifestOutput -join "`n"
    $androidNs = 'http://schemas.android.com/apk/res/android'
    if ($manifest.DocumentElement.GetAttribute('package') -cne 'com.fetu.app') {
        throw 'В AAB ожидается applicationId com.fetu.app.'
    }
    $usesSdk = $manifest.SelectNodes('/manifest/uses-sdk')
    if ($usesSdk.Count -ne 1 -or $usesSdk[0].GetAttribute('targetSdkVersion', $androidNs) -cne '36') {
        throw 'В AAB ожидается targetSdkVersion 36.'
    }
    $application = $manifest.SelectSingleNode('/manifest/application')
    if (-not $application -or ($application.HasAttribute('debuggable', $androidNs) -and
        $application.GetAttribute('debuggable', $androidNs) -cne 'false')) {
        throw 'AAB должен содержать манифест приложения без режима отладки.'
    }
    if (-not $application.GetAttribute('networkSecurityConfig', $androidNs)) {
        throw 'В манифесте AAB отсутствует android:networkSecurityConfig.'
    }
    if ($application.GetAttribute('extractNativeLibs', $androidNs) -cne 'true') {
        throw 'В AAB должно быть android:extractNativeLibs="true", иначе sidecar-модули libolcrtc.so/libstormdns.so не появятся в nativeLibraryDir.'
    }
} else {
    $sdk = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT) | Where-Object { $_ } | Select-Object -First 1
    if (-not $sdk -and $env:LOCALAPPDATA) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
    if (-not $sdk) { throw 'Укажите ANDROID_HOME или ANDROID_SDK_ROOT.' }
    $tools = Join-Path $sdk 'build-tools/36.0.0'
    $apksignerName = if ($env:OS -eq 'Windows_NT') { 'apksigner.bat' } else { 'apksigner' }
    $aaptName = if ($env:OS -eq 'Windows_NT') { 'aapt.exe' } else { 'aapt' }
    $zipalignName = if ($env:OS -eq 'Windows_NT') { 'zipalign.exe' } else { 'zipalign' }
    $apksigner = Join-Path $tools $apksignerName
    $aapt = Join-Path $tools $aaptName
    $zipalign = Join-Path $tools $zipalignName
    foreach ($tool in $apksigner, $aapt, $zipalign) {
        if (-not (Test-Path -LiteralPath $tool -PathType Leaf)) {
            throw "Нужны установленные Android Build-Tools 36.0.0: $tools."
        }
    }
    & $zipalign -c -P 16 4 $artifactPath
    if ($LASTEXITCODE -ne 0) { throw 'В APK нарушено выравнивание нативных библиотек на 16 КБ.' }
    $certs = & $apksigner verify --verbose --print-certs $artifactPath
    if ($LASTEXITCODE -ne 0) {
        throw 'APK не прошёл проверку подписи apksigner.'
    }
    # На minSdk 24 apksigner по умолчанию пропускает JAR-подпись (v1).
    # Проверяем v1 отдельно через --min-sdk-version 23, чтобы Xiaomi/TV-файловые
    # менеджеры гарантированно видели совместимую подпись.
    $v1Certs = & $apksigner verify --verbose --min-sdk-version 23 $artifactPath
    if ($LASTEXITCODE -ne 0) {
        throw 'APK не прошёл проверку совместимой подписи apksigner (minSdk 23).'
    }
    foreach ($scheme in @('v1', 'v2', 'v3')) {
        $outputToCheck = if ($scheme -eq 'v1') { $v1Certs } else { $certs }
        if (-not ($outputToCheck -match "^Verified using $scheme scheme [^:]*: true\s*$")) {
            $summary = ($outputToCheck | Select-String '^Verified using ') -join '; '
            throw "APK не прошёл проверку подписи по схеме $scheme. ($summary)"
        }
    }
    $fingerprints = @($certs | Select-String '^Signer #[0-9]+ certificate SHA-256 digest: ([0-9a-f]{64})\s*$')
    if ($fingerprints.Count -ne 1 -or $fingerprints[0].Matches[0].Groups[1].Value -ne $ExpectedSignerSha256 -or
        ($certs -match '^Signer #[0-9]+ certificate DN:.*CN=Android Debug')) {
        throw 'APK должен быть подписан ровно одним сертификатом с ожидаемым отпечатком SHA-256.'
    }
    $badging = & $aapt dump badging $artifactPath
    if ($LASTEXITCODE -ne 0 -or ($badging -match '^application-debuggable')) {
        throw 'APK не прошёл проверку режима отладки.'
    }
    $manifest = & $aapt dump xmltree $artifactPath AndroidManifest.xml
    if ($LASTEXITCODE -ne 0 -or ($manifest -match 'android:debuggable.*=\(type 0x12\)0x(?:0*[1-9a-f][0-9a-f]*)') -or
        -not ($manifest -match 'android:networkSecurityConfig')) {
        throw 'APK не прошёл проверку защиты манифеста.'
    }
}
Write-Host "Проверены подпись Android, настройки манифеста и наличие ядра sing-box-lx для $verifiedAbis."
