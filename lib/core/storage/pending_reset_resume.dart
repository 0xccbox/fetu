/// Дозавершение прерванного полного сброса при следующем запуске (аудит A68).
///
/// Если в прошлый раз процесс завершился или сбой произошёл между шагами
/// сброса, при старте мы ещё раз идемпотентно очищаем хранилища и снимаем
/// автозапуск, после чего удаляем постоянную метку.
library;

import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/storage/pending_reset_marker.dart';

/// Выполняет дозавершение сброса, если осталась метка незавершённого сброса.
class PendingResetResume {
  const PendingResetResume._();

  /// Возвращает `true`, если метки нет или дозавершение прошло успешно.
  ///
  /// Очистка хранилищ передаётся колбэками, чтобы не зависеть от конкретных
  /// реализаций и легко проверяться в тестах.
  static Future<bool> resumeIfNeeded({
    PendingResetMarker? marker,
    required Future<void> Function() clearLocalStorage,
    required Future<void> Function() clearSecureStorage,
    Future<void> Function()? clearRuleSetCache,
    Future<bool> Function()? disableAutostart,
    CoreEventLog? log,
  }) async {
    final pending = marker ?? PendingResetMarker();
    final events = log ?? CoreEventLog.instance;
    bool isPending;
    try {
      isPending = await pending.isPending();
    } on Object {
      events.recordSubsystemIssue('app_reset_resume_failed');
      return false;
    }
    if (!isPending) return true;

    var failed = false;
    Future<void> step(String code, Future<void> Function() action) async {
      try {
        await action();
      } on Object {
        failed = true;
        events.recordSubsystemIssue(code);
      }
    }

    await step('app_reset_storage_failed', clearSecureStorage);
    await step('app_reset_storage_failed', clearLocalStorage);
    if (clearRuleSetCache != null) {
      await step('app_reset_storage_failed', clearRuleSetCache);
    }
    if (disableAutostart != null) {
      await step('app_reset_autostart_failed', () async {
        final disabled = await disableAutostart();
        if (!disabled) {
          throw StateError('Autostart disable was not confirmed');
        }
      });
    }
    if (!failed) {
      try {
        await pending.clear();
      } on Object {
        events.recordSubsystemIssue('app_reset_resume_failed');
        return false;
      }
    } else {
      events.recordSubsystemIssue('app_reset_resume_failed');
    }
    return !failed;
  }
}
