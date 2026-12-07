import 'package:fetu/features/connection/models/exit_network_identity.dart';
import 'package:fetu/features/settings/models/strict_isolation_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final exit = ExitNetworkIdentity(
    ip: '185.252.10.73',
    countryCode: 'LV',
    checkedAt: DateTime(2026),
  );

  StrictIsolationStatus resolve({
    bool enabled = true,
    bool connected = true,
    bool checking = false,
    bool mismatch = false,
    EnvironmentReadiness? readiness,
  }) =>
      StrictIsolationStatus.resolve(
        enabled: enabled,
        isTunnelConnected: connected,
        isChecking: checking,
        hasMismatch: mismatch,
        readiness: readiness,
      );

  test('выключено и ожидание подключения', () {
    expect(resolve(enabled: false).kind, StrictIsolationStatusKind.off);
    expect(resolve(connected: false).kind, StrictIsolationStatusKind.waiting);
  });

  test('проверка и смена адреса имеют приоритет', () {
    expect(resolve(checking: true).kind, StrictIsolationStatusKind.checking);
    expect(
      resolve(mismatch: true, checking: true).kind,
      StrictIsolationStatusKind.mismatch,
    );
  });

  test('без выходного адреса — не удалось проверить', () {
    final s = resolve(readiness: const EnvironmentReadiness());
    expect(s.kind, StrictIsolationStatusKind.unverified);
    expect(s.canVerify, isTrue);
  });

  test('всё хорошо, нюанс устройства и дата-центр', () {
    expect(
      resolve(readiness: EnvironmentReadiness(exitIdentity: exit)).kind,
      StrictIsolationStatusKind.ok,
    );
    final device = resolve(
      readiness:
          EnvironmentReadiness(exitIdentity: exit, timezoneMatches: false),
    );
    expect(device.kind, StrictIsolationStatusKind.warning);
    expect(device.warning, StrictIsolationWarning.device);
    final dc = resolve(
      readiness: EnvironmentReadiness(
        exitIdentity: exit,
        nodeIpKind: NodeIpKind.datacenter,
      ),
    );
    expect(dc.warning, StrictIsolationWarning.datacenter);
    expect(dc.exitLabel, 'LV · 185.252.•.73');
  });
}
