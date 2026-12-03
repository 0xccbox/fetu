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

  test('игнорирует неизвестные протоколы и битые записи', () async {
    final storage = TestStorage();
    await storage.write(
      key: SettingsConstants.nodeProtocolChoiceStorageKey,
      value: '{"node-1":"unknown","node-2":"anytls"}',
    );

    final controller = NodeProtocolPreferenceController(storage: storage);
    await controller.initialize();

    expect(controller.preferenceFor('node-1'), isNull);
    expect(controller.preferenceFor('node-2'), ProtocolType.anytls);
  });
}
