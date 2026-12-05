import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/features/settings/controllers/shell_access_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/shell-access');
  var notificationsEnabled = true;

  setUp(() {
    notificationsEnabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'areNotificationsEnabled' => notificationsEnabled,
        'requestAddQuickTile' => 'added',
        'openNotificationSettings' => true,
        _ => null,
      };
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  ShellAccessController build() => ShellAccessController(
        shell: AndroidShellChannel(channel: channel),
      );

  test('по умолчанию уведомления считаются включёнными', () {
    expect(build().notificationsEnabled, isTrue);
  });

  test('refresh замечает выключенные уведомления и сообщает слушателям',
      () async {
    final controller = build();
    var notified = 0;
    controller.addListener(() => notified++);

    notificationsEnabled = false;
    await controller.refresh();

    expect(controller.notificationsEnabled, isFalse);
    expect(notified, 1);

    await controller.refresh();
    expect(notified, 1, reason: 'без изменений слушателей не будим');
  });

  test('refresh возвращает «включены» после выдачи разрешения', () async {
    final controller = build();
    notificationsEnabled = false;
    await controller.refresh();

    notificationsEnabled = true;
    await controller.refresh();

    expect(controller.notificationsEnabled, isTrue);
  });

  test('добавление плитки и открытие настроек доходят до канала', () async {
    final controller = build();
    expect(await controller.addQuickTile(), QuickTileResult.added);
    expect(await controller.openNotificationSettings(), isTrue);
  });
}
