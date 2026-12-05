import 'package:fetu/features/connection/services/background_protection_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/background');
  final calls = <String>[];
  var ignored = false;

  setUp(() {
    calls.clear();
    ignored = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'isIgnoringBatteryOptimizations' => ignored,
        'requestIgnoreBatteryOptimizations' => true,
        _ => null,
      };
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  BackgroundProtectionService build(TestStorage storage) =>
      BackgroundProtectionService(channel: channel, storage: storage);

  test('после первого подключения показывает системный диалог', () async {
    final shown = await build(TestStorage()).maybePromptAfterFirstConnect();

    expect(shown, isTrue);
    expect(calls, contains('requestIgnoreBatteryOptimizations'));
  });

  test('повторно не предлагает', () async {
    final storage = TestStorage();
    await build(storage).maybePromptAfterFirstConnect();
    calls.clear();

    final shown = await build(storage).maybePromptAfterFirstConnect();

    expect(shown, isFalse);
    expect(calls, isEmpty);
  });

  test('если приложение уже исключено, диалога нет', () async {
    ignored = true;
    final shown = await build(TestStorage()).maybePromptAfterFirstConnect();

    expect(shown, isFalse);
    expect(calls, isNot(contains('requestIgnoreBatteryOptimizations')));
  });

  test('без хранилища ничего не делает', () async {
    final service = BackgroundProtectionService(channel: channel);
    expect(await service.maybePromptAfterFirstConnect(), isFalse);
  });
}
