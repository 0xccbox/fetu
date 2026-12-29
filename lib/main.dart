import 'dart:async';

import 'package:fetu/app.dart';
import 'package:fetu/core/app/startup_recovery_app.dart';
import 'package:fetu/core/di/service_locator.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/licenses/third_party_licenses.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/secure_storage_setup.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Точка входа приложения Fetu с глобальным перехватом ошибок и экраном восстановления.
void main() {
  runZonedGuarded<void>(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      registerThirdPartyLicenses();
      FlutterError.onError = (_) {
        CoreEventLog.instance
            .record('flutter', CoreLogLevel.error, 'framework_error');
      };
      PlatformDispatcher.instance.onError = (_, __) {
        CoreEventLog.instance
            .record('platform', CoreLogLevel.fatal, 'platform_error');
        return true;
      };
      unawaited(bootstrapFetuApp());
    },
    (_, __) {
      CoreEventLog.instance
          .record('zone', CoreLogLevel.fatal, 'unhandled_error');
    },
  );
}

/// Загружает зависимости и запускает [FetuApp], либо [StartupRecoveryApp] при сбое.
Future<void> bootstrapFetuApp({
  Future<void> Function()? setup,
  Future<void> Function()? resetStorage,
  Future<bool> Function()? resetSecureStorage,
  Widget Function(bool isTelevision)? appBuilder,
  void Function(Widget app)? runAppFn,
}) async {
  final run = runAppFn ?? runApp;
  try {
    await (setup ?? setupDependencies)();
    var isTelevision = false;
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        sl.isRegistered<AndroidShellChannel>()) {
      try {
        isTelevision = await sl<AndroidShellChannel>().isTelevision();
      } on Object {
        CoreEventLog.instance.recordSubsystemIssue(
          'tv_check_failed',
          level: CoreLogLevel.warn,
        );
      }
    }
    if (isTelevision) {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
    }
    run(
      appBuilder?.call(isTelevision) ??
          FetuApp(initialIsTelevision: isTelevision),
    );
  } on Object catch (error) {
    CoreEventLog.instance.record(
      'startup',
      CoreLogLevel.fatal,
      'bootstrap_failed',
    );
    await _safeResetDependencies();
    run(
      StartupRecoveryApp(
        error: error,
        onRetry: () => bootstrapFetuApp(
          setup: setup,
          resetStorage: resetStorage,
          resetSecureStorage: resetSecureStorage,
          appBuilder: appBuilder,
          runAppFn: runAppFn,
        ),
        onResetAndRetry: () async {
          await _safeResetDependencies();
          try {
            await (resetStorage ?? HiveStorage.resetLocalStorage)();
          } on Object {
            // Не смогли очистить кэш — всё равно пробуем запуститься заново,
            // чтобы пользователь получил свежий экран ошибки или рабочий старт.
            CoreEventLog.instance.record(
              'startup',
              CoreLogLevel.error,
              'reset_storage_failed',
            );
          }
          await bootstrapFetuApp(
            setup: setup,
            resetStorage: resetStorage,
            resetSecureStorage: resetSecureStorage,
            appBuilder: appBuilder,
            runAppFn: runAppFn,
          );
        },
        onResetSecureStorageAndRetry: () async {
          await _safeResetDependencies();
          try {
            await (resetSecureStorage ?? resetProtectedStorageOnStartup)();
          } on Object {
            CoreEventLog.instance.record(
              'startup',
              CoreLogLevel.error,
              'reset_secure_storage_failed',
            );
          }
          await bootstrapFetuApp(
            setup: setup,
            resetStorage: resetStorage,
            resetSecureStorage: resetSecureStorage,
            appBuilder: appBuilder,
            runAppFn: runAppFn,
          );
        },
      ),
    );
  }
}

Future<void> _safeResetDependencies() async {
  try {
    await sl.reset(dispose: true);
  } on Object {
    // Повторная инициализация не должна падать при очистке неполного DI.
  }
}
