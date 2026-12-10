param(
    [Parameter(Mandatory)]
    [ValidatePattern('\A[0-9A-Fa-f]{64}\z')]
    [string]$ExpectedSignerSha256,
    [Parameter(Mandatory)]
    [string[]]$Artifact
)

$ErrorActionPreference = 'Stop'
$sha256 = [System.Security.Cryptography.SHA256]::Create()
try {
    foreach ($path in $Artifact) {
        $file = Get-Item -LiteralPath $path
        if ($file.PSIsContainer) { throw "Ожидался подписанный Windows-файл: $path." }
        $signature = Get-AuthenticodeSignature -LiteralPath $file.FullName
        if ($signature.Status -ne 'Valid' -or $signature.SignatureType -ne 'Authenticode' -or
            $null -eq $signature.SignerCertificate) {
            throw "Недействительная подпись Authenticode файла ${path}: $($signature.Status)."
        }
        $fingerprint = [BitConverter]::ToString($sha256.ComputeHash($signature.SignerCertificate.RawData)).Replace('-', '')
        if ($fingerprint -ne $ExpectedSignerSha256) {
            throw "Сертификат подписи $path не совпал с закреплённым отпечатком SHA-256."
        }
        Write-Host "Подпись Authenticode проверена: $path"
    }
} finally {
    $sha256.Dispose()
}
