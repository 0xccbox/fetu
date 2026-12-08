# Security Policy

## Reporting a Vulnerability

If you discover a traffic leak (IP, DNS, WebRTC/STUN, IPv6, Kill Switch bypass), cryptographic weakness, privilege-escalation bug in the Windows service, or subscription parser issue in **Fetu VPN**, please report it responsibly without posting exploit details or personal keys publicly:

- Open a private report via **[GitHub Security Advisories](https://github.com/0xccbox/fetu/security/advisories/new)**.
- Include the affected platform (`Android` / `Windows`), Fetu release tag (for example `v1.0.6`), reproduction steps, and expected vs actual behavior.

## Security & Privacy Guarantees

- **Zero hardcoded servers** inside published binaries.
- **Zero user telemetry of IPs, DNS queries, or URLs** in release logs.
- **Store-clean Android manifest**: no `QUERY_ALL_PACKAGES`, `AccessibilityService`, or root privileges.
- **Encrypted local secret storage** via `EncryptedSharedPreferences` / Keychain.
