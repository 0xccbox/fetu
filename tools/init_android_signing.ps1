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
$inputPass = Read-Host 'Введите пароль для нового keystore (или нажмите Enter для надёжного случайного пароля)' -AsSecureString
try {
    $password = if ($inputPass.Length -eq 0) {
        New-RandomPassword
    } else {
        [System.Net.NetworkCredential]::new('', $inputPass).Password
    }
} finally {
    $inputPass.Dispose()
}
if ($password.Length -lt 6) {
    throw 'Пароль keystore должен быть не короче 6 символов.'
}

Write-Host "Создаю ключ: $keystorePath"
$passwordVariable = "FETU_KEYTOOL_PASSWORD_$([Guid]::NewGuid().ToString('N'))"
try {
    [Environment]::SetEnvironmentVariable($passwordVariable, $password, 'Process')
    & $keytool -genkeypair -v `
        -keystore $keystorePath `
        -alias $alias `
        -keyalg RSA `
        -keysize 2048 `
        -validity 10000 `
        -storepass:env $passwordVariable `
        -keypass:env $passwordVariable `
        -dname 'CN=Fetu, O=Fetu, C=RU'
    if ($LASTEXITCODE -ne 0) {
        throw 'keytool завершился с ошибкой.'
    }
} finally {
    [Environment]::SetEnvironmentVariable($passwordVariable, $null, 'Process')
}

function ConvertTo-JavaProperty([string]$Value) {
    -join ($Value.ToCharArray() | ForEach-Object { '\u{0:x4}' -f [int]$_ })
}

$escapedStorePath = ConvertTo-JavaProperty ($keystorePath -replace '\\', '/')
$escapedPassword = ConvertTo-JavaProperty $password
$keyPropsContent = @"
storeFile=$escapedStorePath
storePassword=$escapedPassword
keyAlias=$alias
keyPassword=$escapedPassword
"@
[System.IO.File]::WriteAllText($keyPropsPath, $keyPropsContent, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host "Готово! Локальный конфиг создан: $keyPropsPath"
Write-Host 'Сохраните keystore и пароль в зашифрованном хранилище. Имя ключа: fetu.'
