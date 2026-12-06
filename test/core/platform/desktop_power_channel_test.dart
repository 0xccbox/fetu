import 'package:fetu/core/constants/windows_core_constants.dart';
import 'package:fetu/core/platform/desktop_power_channel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(WindowsCoreConstants.desktopPowerChannelName);

  Future<void> dispatchPower(String kind) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('onPowerEvent', kind)),
        (_) {},
      );

  test('транслирует suspend и схлопывает серию событий resume в одно',
      () async {
    final power = DesktopPowerChannel(
      channel: channel,
      resumeDebounce: const Duration(milliseconds: 60),
    );
    addTearDown(power.dispose);

    final events = <DesktopPowerEvent>[];
    final sub = power.events.listen(events.add);
    addTearDown(sub.cancel);

    await dispatchPower('suspend');
    expect(events, [DesktopPowerEvent.suspend]);

    await dispatchPower('resume');
    await dispatchPower('resume');
    await dispatchPower('resume');
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(
      events,
      [DesktopPowerEvent.suspend, DesktopPowerEvent.resume],
    );
  });

  test('событие suspend отменяет отложенный resume', () async {
    final power = DesktopPowerChannel(
      channel: channel,
      resumeDebounce: const Duration(milliseconds: 80),
    );
    addTearDown(power.dispose);

    final events = <DesktopPowerEvent>[];
    final sub = power.events.listen(events.add);
    addTearDown(sub.cancel);

    await dispatchPower('resume');
    await dispatchPower('suspend');
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(events, [DesktopPowerEvent.suspend]);
  });
}
