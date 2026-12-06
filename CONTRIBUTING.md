# Contributing to Fetu VPN

Thank you for helping improve Fetu VPN!

## Architecture & Code Rules

Every change must preserve the project's architectural invariants (see [ARCHITECTURE.md](ARCHITECTURE.md)):

- **File size**: any non-generated Dart file under `lib/` must stay **<= 500 lines**.
- **Feature isolation**: files in `lib/features/<A>/` must not directly import another feature's internals (only `models/`). Wire dependencies in `lib/core/di/`.
- **Design tokens**: use `AppColors` / `context.palette` from `lib/design_system/` — never hardcode `Color(...)` or `Colors.*` inside features.
- **Networking**: always reuse `HttpConnectionPool.instance.client` instead of instantiating `HttpClient()`.
- **Privacy**: never log user IP addresses, DNS queries, subscription secrets, or URLs.
- **Localization**: keep `lib/l10n/app_ru.arb` and `lib/l10n/app_en.arb` synchronized (`flutter gen-l10n`), with no hardcoded UI text.

## Local Verification Before Opening a PR

```bash
dart format --output=none --set-exit-if-changed lib/ test/ tools/
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

For native service or Android bridge changes:

```powershell
Push-Location service; go test -v ./...; Pop-Location
Push-Location android; .\gradlew.bat :app:testDebugUnitTest --no-daemon; Pop-Location
```
