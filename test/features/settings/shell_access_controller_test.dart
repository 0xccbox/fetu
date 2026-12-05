import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/features/settings/controllers/shell_access_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/shell-access');
  var notificationsEnabled = true;
  var quickTileAdded = false;
  final calls = <String>[];

  setUp(() {
    notificationsEnabled = true;
    quickTileAdded = false;
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'areNotificationsEnabled' => notificationsEnabled,
        'isQuickTileAdded' => quickTileAdded,
        'requestAddQuickTile' => 'added',
        'openNotificationSettings' => true,
        'requestOrOpenNotificationSettings' => true,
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
    expect(controller.quickTileAdded, isTrue);
    expect(await controller.openNotificationSettings(), isTrue);
  });

  test('openOrRequestNotifications вызывает канал и обновляет состояние',
      () async {
    final controller = build();
    notificationsEnabled = false;
    await controller.refresh();
    expect(controller.notificationsEnabled, isFalse);

    notificationsEnabled = true;
    expect(await controller.openOrRequestNotifications(), isTrue);
    expect(calls, contains('requestOrOpenNotificationSettings'));
    expect(controller.notificationsEnabled, isTrue);
  });
}
