# Contributing to Fetu

Thanks for helping make private, censorship-resistant connectivity simpler. Fetu is a Flutter client built on the externally maintained [`sing-box-lx`](https://github.com/Leadaxe/sing-box-lx) core.

## Start here

- **Question or setup help:** open a [Discussion](https://github.com/0xccbox/fetu/discussions).
- **Bug report:** use the [issue form](https://github.com/0xccbox/fetu/issues/new/choose) and include your Fetu version, platform and exact steps.
- **Security or privacy issue:** report it privately through [GitHub Security Advisories](https://github.com/0xccbox/fetu/security/advisories/new). Do not post exploit details or real subscription links publicly.

Remove subscription URLs, keys, tokens, account names and personal traces from logs, screenshots and attachments.

## Making a change

1. Fork the repository and create a focused branch from `main`.
2. Keep the change small and explain the problem it solves.
3. Add or update a test when behaviour changes. UI work should include a screenshot or recording.
4. Use `context.l10n` for user-facing text and update the localization resources in `lib/l10n/`.
5. Run the checks below before opening a pull request using the [PR template](.github/PULL_REQUEST_TEMPLATE.md).

```bash
dart format lib test tools
flutter analyze
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter test
```

All checks must pass. Architecture and localization checks are part of CI.

## Project ground rules

- Fetu uses the upstream `sing-box-lx` binaries as-is. Do not add core forks or patches to this repository.
- Keep the defined VPN safety invariants intact: encrypted in-tunnel DNS, DNS leak and Kill Switch protections, zero-drop switching and serialized tunnel operations.
- No hardcoded servers, credentials, analytics or user-data logging. Report leaks privately.
- Keep platform permissions store-clean: no root, `QUERY_ALL_PACKAGES` or accessibility-based automation in the standard build.
- UI follows the existing design system and supports phones, tablets, TV and desktop layouts.

## License

Fetu is licensed under **GNU GPLv3**. By submitting a contribution you agree that it is distributed under the same license. Keep copyright and third-party notices intact, and state significant changes when you redistribute a modified version.
