part of 'app_lock_controller.dart';

/// Системный диалог и проверка текущего PIN для [AppLockController].
///
/// Вынесено, чтобы контроллер оставался в пределах лимита строк; доступ к
/// состоянию остаётся приватным внутри той же библиотеки.
Future<AppLockResult> _appLockRunSystemPrompt(
  AppLockController controller, {
  required bool allowDeviceCredential,
  required DeviceAuthPrompt prompt,
}) async {
  final client = controller._deviceAuth;
  if (client == null) return AppLockResult.biometricUnavailable;
  if (controller._authPromptsInFlight > 0) return AppLockResult.cancelled;
  controller._authPromptsInFlight++;
  try {
    final outcome = await client.authenticate(
      allowDeviceCredential: allowDeviceCredential,
      title: prompt.title,
      subtitle: prompt.subtitle,
      negativeButton: prompt.negativeButton,
    );
    return switch (outcome) {
      BiometricAuthOutcome.success => AppLockResult.success,
      BiometricAuthOutcome.cancelled => AppLockResult.cancelled,
      BiometricAuthOutcome.lockout => AppLockResult.biometricLockout,
      BiometricAuthOutcome.unavailable => AppLockResult.biometricUnavailable,
      BiometricAuthOutcome.busy => AppLockResult.cancelled,
      BiometricAuthOutcome.error => AppLockResult.storageError,
    };
  } on Object {
    return AppLockResult.storageError;
  } finally {
    if (controller._authPromptsInFlight > 0) {
      controller._authPromptsInFlight--;
    }
  }
}

Future<AppLockResult> _appLockCheckCurrent(
  AppLockController controller,
  String pin,
) async {
  if (!isValidPin(pin)) return AppLockResult.invalidPin;
  if (controller.isBlocked) return AppLockResult.blocked;
  if (!await controller._attempts.beginAttempt()) {
    controller._safeNotify();
    return AppLockResult.storageError;
  }
  bool verified;
  try {
    verified = await controller._service.verifyPin(pin);
  } on Object {
    controller._safeNotify();
    return AppLockResult.storageError;
  }
  if (verified) {
    await controller._attempts.reset();
    controller._safeNotify();
    return AppLockResult.success;
  }
  controller._safeNotify();
  return AppLockResult.wrongPin;
}

void _appLockNow(AppLockController controller) {
  controller._deviceSwitchVerified = false;
  controller._hiddenAt = null;
  if (!controller._canLockNow || controller._locked) return;
  controller._locked = true;
  controller._safeNotify();
}

void _appLockNoteHidden(AppLockController controller) {
  controller._deviceSwitchVerified = false;
  if (!controller._canLockNow) return;
  controller._hiddenAt = controller._now();
}

void _appLockNoteResumed(AppLockController controller) {
  final hiddenAt = controller._hiddenAt;
  controller._hiddenAt = null;
  if (controller._authPromptsInFlight > 0 ||
      hiddenAt == null ||
      !controller._canLockNow ||
      controller._locked) {
    return;
  }
  if (controller._now().difference(hiddenAt) >=
      controller._settings.returnDelay.duration) {
    controller._locked = true;
    controller._safeNotify();
  }
}

void _appLockResetAfterStorageClear(AppLockController controller) {
  controller._settings = const AppLockSettings();
  controller._hasPin = false;
  controller._pinPresenceUnknown = false;
  controller._locked = false;
  controller._deviceSwitchVerified = false;
  controller._attempts.clearInMemory();
  controller._hiddenAt = null;
  controller._safeNotify();
}

Future<void> _appLockFinishUnlock(AppLockController controller) async {
  await controller._attempts.reset();
  controller._hiddenAt = null;
  controller._locked = false;
  controller._safeNotify();
}

Future<bool> _appLockSaveSettings(
  AppLockController controller,
  AppLockSettings next,
) async {
  try {
    await controller._service.saveSettings(next);
    return true;
  } on Object {
    return false;
  }
}
