import 'dart:async';

import 'package:fetu/app.dart';
import 'package:fetu/core/app/shoes_license_notice.dart';
import 'package:fetu/core/app/startup_recovery_app.dart';
import 'package:fetu/core/di/service_locator.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Точка входа приложения Fetu с глобальным перехватом ошибок и экраном восстановления.
void main() {
  runZonedGuarded<void>(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      FlutterError.onError = (details) {
        CoreEventLog.instance.record(
          'flutter',
          CoreLogLevel.error,
          '${details.exception.runtimeType}: ${details.exception}',
        );
        FlutterError.presentError(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        CoreEventLog.instance.record(
          'platform',
          CoreLogLevel.fatal,
          '${error.runtimeType}: $error',
        );
        return true;
      };
      // Уведомления о лицензиях ядра shoes — лениво, при открытии страницы.
      registerShoesLicenseNotices();
      unawaited(bootstrapFetuApp());
    },
    (error, stack) {
      CoreEventLog.instance.record(
        'zone',
        CoreLogLevel.fatal,
        '${error.runtimeType}: $error',
      );
    },
  );
}

/// Загружает зависимости и запускает [FetuApp], либо [StartupRecoveryApp] при сбое.
Future<void> bootstrapFetuApp({
  Future<void> Function()? setup,
  Future<void> Function()? resetStorage,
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
      } catch (_) {}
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
      'bootstrap failed (${error.runtimeType})',
    );
    await _safeResetDependencies();
    run(
      StartupRecoveryApp(
        error: error,
        onRetry: () => bootstrapFetuApp(
          setup: setup,
          resetStorage: resetStorage,
          appBuilder: appBuilder,
          runAppFn: runAppFn,
        ),
        onResetAndRetry: () async {
          await _safeResetDependencies();
          await (resetStorage ?? HiveStorage.resetLocalStorage)();
          await bootstrapFetuApp(
            setup: setup,
            resetStorage: resetStorage,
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
