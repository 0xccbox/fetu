import 'dart:async';

import 'package:fetu/core/constants/desktop_constants.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Общий тестовый конфиг: нативные desktop-каналы в widget-тестах не имеют
/// реализации, поэтому отдаём пустой каталог программ вместо зависшего
/// platform-сообщения при открытии экрана маршрутизации на Linux-хосте.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel(DesktopConstants.appsChannelName),
    (call) async => switch (call.method) {
      'listInstalledPrograms' => <dynamic>[],
      'listRunningProcesses' => <dynamic>[],
      _ => null,
    },
  );
  await testMain();
}
