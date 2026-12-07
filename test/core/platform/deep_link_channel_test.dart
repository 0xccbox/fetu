import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/deep_link');
  late Object? Function(MethodCall call) handler;

  setUp(() {
    handler = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => handler(call));
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('отдаёт отложенный deep-link холодного старта', () async {
    handler = (call) =>
        call.method == 'consumePendingDeepLink' ? 'fetu://tv?h=1.2.3.4' : null;
    final deepLink = DeepLinkChannel(channel: channel);
    addTearDown(deepLink.dispose);

    expect(await deepLink.consumePendingLink(), 'fetu://tv?h=1.2.3.4');
  });

  test('передаёт входящие onDeepLink события в поток', () async {
    final deepLink = DeepLinkChannel(channel: channel);
    final received = <String>[];
    final sub = deepLink.links.listen(received.add);
    addTearDown(() async {
      await sub.cancel();
      deepLink.dispose();
    });

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onDeepLink', 'fetu://tv?h=192.168.1.5&p=123&k=abc'),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(received, ['fetu://tv?h=192.168.1.5&p=123&k=abc']);
  });

  test('ошибка платформы не роняет consumePendingLink', () async {
    handler = (_) => throw PlatformException(code: 'UNAVAILABLE');
    final deepLink = DeepLinkChannel(channel: channel);
    addTearDown(deepLink.dispose);

    expect(await deepLink.consumePendingLink(), isNull);
  });
}
