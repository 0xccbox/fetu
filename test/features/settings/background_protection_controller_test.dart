import 'package:fetu/features/connection/services/background_protection_service.dart';
import 'package:fetu/features/settings/controllers/background_protection_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/background-controller');
  var batteryIgnored = false;
  var hasAutostart = false;
  final calls = <String>[];

  setUp(() {
    batteryIgnored = false;
    hasAutostart = false;
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'isIgnoringBatteryOptimizations' => batteryIgnored,
        'hasVendorAutostartSettings' => hasAutostart,
        'requestIgnoreBatteryOptimizations' => true,
        'openAppBatterySettings' => true,
        _ => null,
      };
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  BackgroundProtectionController build() => BackgroundProtectionController(
        service: BackgroundProtectionService(channel: channel),
      );

  test('refresh обновляет статус батареи и наличие автозапуска', () async {
    final controller = build();
    var notified = 0;
    controller.addListener(() => notified++);

    batteryIgnored = true;
    hasAutostart = true;
    await controller.refresh();

    expect(controller.isBatteryIgnored, isTrue);
    expect(controller.hasVendorAutostart, isTrue);
    expect(notified, 1);

    await controller.refresh();
    expect(notified, 1);
  });

  test('enableBatteryProtection запрашивает исключение и обновляет статус',
      () async {
    final controller = build();
    await controller.refresh();
    expect(controller.isBatteryIgnored, isFalse);

    batteryIgnored = true;
    expect(await controller.enableBatteryProtection(), isTrue);
    expect(calls, contains('requestIgnoreBatteryOptimizations'));
    expect(controller.isBatteryIgnored, isTrue);
  });

  test('openBatterySettings и openAutostart доходят до канала', () async {
    final controller = build();
    expect(await controller.openBatterySettings(), isTrue);
    await controller.openAutostart();
    expect(calls, contains('openAppBatterySettings'));
    expect(calls, contains('openVendorAutostartSettings'));
  });
}
