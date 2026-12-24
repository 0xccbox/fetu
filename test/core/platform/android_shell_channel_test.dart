import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/shell');
  final calls = <MethodCall>[];
  late Object? Function(MethodCall call) handler;

  setUp(() {
    calls.clear();
    handler = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return handler(call);
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('отдаёт отложенное быстрое действие один раз', () async {
    handler =
        (call) => call.method == 'consumePendingQuickAction' ? 'connect' : null;
    final shell = AndroidShellChannel(channel: channel);

    expect(await shell.consumePendingQuickAction(), 'connect');
    expect(calls.single.method, 'consumePendingQuickAction');
  });

  test('быстрое действие от нативного слоя попадает в поток', () async {
    final shell = AndroidShellChannel(channel: channel);
    final received = <String>[];
    final sub = shell.quickActions.listen(received.add);

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onQuickAction', 'auto'),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(received, ['auto']);
    await sub.cancel();
    shell.dispose();
  });

  test('передаёт живые данные уведомления как есть', () async {
    final shell = AndroidShellChannel(channel: channel);
    await shell.updateTunnelLive('{"quality":"bad"}');

    expect(calls.single.method, 'updateTunnelLive');
    expect(calls.single.arguments, {'live': '{"quality":"bad"}'});
  });

  test('уведомления считаются включёнными, если канал не ответил', () async {
    final shell = AndroidShellChannel(channel: channel);
    expect(await shell.areNotificationsEnabled(), isTrue);
  });

  test('читает ответ о состоянии уведомлений', () async {
    handler = (call) => call.method == 'areNotificationsEnabled' ? false : null;
    final shell = AndroidShellChannel(channel: channel);
    expect(await shell.areNotificationsEnabled(), isFalse);
  });

  test('разбирает результат добавления плитки', () async {
    final shell = AndroidShellChannel(channel: channel);
    for (final entry in {
      'added': QuickTileResult.added,
      'already': QuickTileResult.already,
      'denied': QuickTileResult.denied,
      'unsupported': QuickTileResult.unsupported,
    }.entries) {
      handler = (_) => entry.key;
      expect(await shell.requestAddQuickTile(), entry.value);
    }
  });

  test('передаёт итог быстрого действия нативно', () async {
    final shell = AndroidShellChannel(channel: channel);
    await shell.finishQuickAction(success: false);

    expect(calls.single.method, 'finishQuickAction');
    expect(calls.single.arguments, {'success': false});
  });

  test('ошибка платформы не пробрасывается', () async {
    handler = (_) => throw PlatformException(code: 'X');
    final shell = AndroidShellChannel(channel: channel);
    await shell.finishQuickAction();
    expect(await shell.openNotificationSettings(), isFalse);
    expect(await shell.isQuickTileAdded(), isFalse);
  });

  test('читает статус плитки в шторке', () async {
    handler = (call) => call.method == 'isQuickTileAdded' ? true : null;
    final shell = AndroidShellChannel(channel: channel);
    expect(await shell.isQuickTileAdded(), isTrue);
  });

  test('ошибка определения ТВ не кэшируется и следующий вызов повторяет запрос',
      () async {
    var tvCalls = 0;
    handler = (call) {
      if (call.method == 'isTelevision') {
        tvCalls++;
        if (tvCalls == 1) {
          throw PlatformException(code: 'NOT_READY');
        }
        return true;
      }
      return null;
    };
    final shell = AndroidShellChannel(channel: channel);

    expect(await shell.isTelevision(), isFalse);
    expect(shell.cachedIsTelevision, isNull);

    expect(await shell.isTelevision(), isTrue);
    expect(shell.cachedIsTelevision, isTrue);
    expect(tvCalls, 2);
  });

  test('requestOrOpenNotificationSettings вызывает нативный метод', () async {
    handler = (call) =>
        call.method == 'requestOrOpenNotificationSettings' ? true : null;
    final shell = AndroidShellChannel(channel: channel);
    expect(await shell.requestOrOpenNotificationSettings(), isTrue);
    expect(calls.single.method, 'requestOrOpenNotificationSettings');
  });
}
