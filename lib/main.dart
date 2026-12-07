import 'package:fetu/app.dart';
import 'package:fetu/core/di/service_locator.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Точка входа приложения Fetu.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupDependencies();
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
  runApp(FetuApp(initialIsTelevision: isTelevision));
}
