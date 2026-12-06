## Summary

<!-- Describe what changed and why. -->

## Verification

- [ ] `dart format --output=none --set-exit-if-changed lib/ test/ tools/`
- [ ] `dart run tools/architecture_check.dart`
- [ ] `dart run tools/l10n_check.dart`
- [ ] `flutter analyze`
- [ ] `flutter test`
- [ ] `go test -v ./...` (if `service/` changed)
- [ ] `./gradlew :app:testDebugUnitTest --no-daemon` (if `android/` changed)
