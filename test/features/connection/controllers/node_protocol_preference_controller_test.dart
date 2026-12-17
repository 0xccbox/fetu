import 'package:fetu/core/constants/settings_constants.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('сохраняет, восстанавливает и сбрасывает выбор протокола', () async {
    final storage = TestStorage();
    final controller = NodeProtocolPreferenceController(storage: storage);
    await controller.initialize();

    expect(controller.preferenceFor('node-1'), isNull);
    await controller.setPreference('node-1', ProtocolType.anytls);
    expect(controller.preferenceFor('node-1'), ProtocolType.anytls);

    final restored = NodeProtocolPreferenceController(storage: storage);
    await restored.initialize();
    expect(restored.preferenceFor('node-1'), ProtocolType.anytls);

    await restored.setPreference('node-1', null);
    expect(restored.preferenceFor('node-1'), isNull);
    expect(
      await storage.read(
        key: SettingsConstants.nodeProtocolChoiceStorageKey,
      ),
      isNull,
    );
  });

  test('хранит точный канал и читает старые значения как тип протокола',
      () async {
    final storage = TestStorage();
    await storage.write(
      key: SettingsConstants.nodeProtocolChoiceStorageKey,
      value: '{"node-legacy":"anytls","node-xhttp":"vlessReality:xhttp"}',
    );

    final controller = NodeProtocolPreferenceController(storage: storage);
    await controller.initialize();

    expect(controller.preferenceFor('node-legacy'), ProtocolType.anytls);
    expect(controller.channelPreferenceFor('node-legacy'), 'anytls');
    expect(controller.preferenceFor('node-xhttp'), ProtocolType.vlessReality);
    expect(
      controller.channelPreferenceFor('node-xhttp'),
      'vlessReality:xhttp',
    );

    await controller.setChannelPreference('node-2', 'vlessReality:tcp');
    final restored = NodeProtocolPreferenceController(storage: storage);
    await restored.initialize();
    expect(restored.channelPreferenceFor('node-2'), 'vlessReality:tcp');
    expect(restored.preferenceFor('node-2'), ProtocolType.vlessReality);
  });

  test('forgetMany удаляет только перечисленные узлы и сохраняет остальные',
      () async {
    final storage = TestStorage();
    final controller = NodeProtocolPreferenceController(storage: storage);
    await controller.initialize();
    await controller.setChannelPreference('a', 'anytls');
    await controller.setChannelPreference('b', 'vlessReality:xhttp');
    await controller.setChannelPreference('c', 'hysteria2');

    await controller.forgetMany(['a', 'b', 'missing']);

    expect(controller.channelPreferenceFor('a'), isNull);
    expect(controller.channelPreferenceFor('b'), isNull);
    expect(controller.channelPreferenceFor('c'), 'hysteria2');
    final restored = NodeProtocolPreferenceController(storage: storage);
    await restored.initialize();
    expect(restored.channelPreferenceFor('c'), 'hysteria2');
    expect(restored.channelPreferenceFor('a'), isNull);
  });

  test('игнорирует неизвестные протоколы и битые записи', () async {
    final storage = TestStorage();
    await storage.write(
      key: SettingsConstants.nodeProtocolChoiceStorageKey,
      value: '{"node-1":"unknown","node-2":"anytls"}',
    );

    final controller = NodeProtocolPreferenceController(storage: storage);
    await controller.initialize();

    // Ключ сохраняется как есть (вдруг его поймёт новая версия), но тип
    // протокола из него не угадывается.
    expect(controller.preferenceFor('node-1'), isNull);
    expect(controller.channelPreferenceFor('node-1'), 'unknown');
    expect(controller.preferenceFor('node-2'), ProtocolType.anytls);
  });
}
