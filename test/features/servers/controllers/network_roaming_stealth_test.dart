import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  test('сотовый стелс следует настройке, по умолчанию включён', () {
    var stealth = true;
    final roaming = NetworkRoamingController(
      memory: NetworkProfileMemory(storage: TestStorage()),
      cellularStealthOnly: () => stealth,
    );

    expect(roaming.forceCellularStealth, isTrue);
    stealth = false;
    expect(roaming.forceCellularStealth, isFalse);
    roaming.dispose();
  });

  test('без настройки остаётся прежнее поведение — стелс включён', () {
    final roaming = NetworkRoamingController(
      memory: NetworkProfileMemory(storage: TestStorage()),
    );

    expect(roaming.forceCellularStealth, isTrue);
    roaming.dispose();
  });
}
