# Интерактивный мастер создания релизного ключа Android (keystore).
# Ключ сохраняется ВНЕ репозитория (%USERPROFILE%\FetuSigning), чтобы он не
# пропал при переустановке/переклонировании проекта и не попал в Git.
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$keyPropsPath = Join-Path $root 'android\key.properties'
if (Test-Path -LiteralPath $keyPropsPath -PathType Leaf) {
    throw "Файл $keyPropsPath уже существует. Удалите его вручную только если точно хотите создать новый ключ."
}

$keytool = if ($env:JAVA_HOME) {
    Join-Path $env:JAVA_HOME 'bin\keytool.exe'
} else {
    (Get-Command keytool.exe -ErrorAction SilentlyContinue).Source
}
if (-not $keytool -or -not (Test-Path -LiteralPath $keytool -PathType Leaf)) {
    throw 'Не найден keytool.exe. Укажите JAVA_HOME (JDK 17) или добавьте JDK в PATH.'
}

$signingDir = Join-Path $env:USERPROFILE 'FetuSigning'
New-Item -ItemType Directory -Force -Path $signingDir | Out-Null
$keystorePath = Join-Path $signingDir 'fetu-release.jks'
if (Test-Path -LiteralPath $keystorePath -PathType Leaf) {
    throw "Ключ $keystorePath уже существует. Используйте существующий ключ или переименуйте старый файл."
}

function New-RandomPassword([int]$length = 24) {
    $alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789-_!@#'.ToCharArray()
    $bytes = New-Object byte[] $length
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    -join ($bytes | ForEach-Object { $alphabet[$_ % $alphabet.Length] })
}

$alias = 'fetu'
$inputPass = Read-Host 'Введите пароль для нового keystore (или нажмите Enter для надёжного случайного пароля)'
$password = if ([string]::IsNullOrWhiteSpace($inputPass)) { New-RandomPassword } else { $inputPass.Trim() }
if ($password.Length -lt 6) {
    throw 'Пароль keystore должен быть не короче 6 символов.'
}

Write-Host "Создаю ключ: $keystorePath"
& $keytool -genkeypair -v `
    -keystore $keystorePath `
    -alias $alias `
    -keyalg RSA `
    -keysize 2048 `
    -validity 10000 `
    -storepass $password `
    -keypass $password `
    -dname 'CN=Fetu, O=Fetu, C=RU'
if ($LASTEXITCODE -ne 0) {
    throw 'keytool завершился с ошибкой.'
}

$escapedStorePath = $keystorePath -replace '\\', '/'
$keyPropsContent = @"
storeFile=$escapedStorePath
storePassword=$password
keyAlias=$alias
keyPassword=$password
"@
[System.IO.File]::WriteAllText($keyPropsPath, $keyPropsContent, (New-Object System.Text.UTF8Encoding($false)))

$keystoreBase64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($keystorePath))
$backupDoc = Join-Path $signingDir 'GITHUB_SECRETS_BACKUP.txt'
$backupContent = @"
=== РЕЗЕРВНАЯ КОПИЯ КЛЮЧА ПОДПИСИ FETU (СОХРАНИТЕ В МЕНЕДЖЕР ПАРОЛЕЙ И УДАЛИТЕ ЭТОТ ТЕКСТОВИК) ===

Файл ключа: $keystorePath

Секреты для GitHub (Settings -> Secrets and variables -> Actions):
1. ANDROID_STORE_PASSWORD = $password
2. ANDROID_KEY_ALIAS      = $alias
3. ANDROID_KEY_PASSWORD   = $password
4. ANDROID_KEYSTORE_BASE64 =
$keystoreBase64
"@
[System.IO.File]::WriteAllText($backupDoc, $backupContent, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host "Готово! Локальный конфиг создан: $keyPropsPath"
Write-Host "Данные для GitHub Secrets и резервная копия записаны в: $backupDoc"
Write-Host 'ВАЖНО: перенесите fetu-release.jks и пароли в менеджер паролей (Bitwarden/1Password/KeePass) и зашифрованный облачный/офлайн бэкап, после чего удалите GITHUB_SECRETS_BACKUP.txt.'
