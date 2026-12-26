import 'dart:convert';

import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/exit_network_identity.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/environment_readiness_checker.dart';
import 'package:fetu/features/connection/services/exit_ip_probe.dart';
import 'package:fetu/features/connection/services/singbox_config_generator.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/protocol_health_monitor.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';
import '../../../mocks/mock_vpn_method_channel.dart';

void main() {
  const deHy2 = ServerNode(
    id: 'de-1',
    name: 'Berlin-01',
    countryCode: 'DE',
    address: '198.51.100.10',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );
  const deVless = ServerNode(
    id: 'de-1',
    name: 'Berlin-01',
    countryCode: 'DE',
    address: '198.51.100.10',
    protocol: ProtocolType.vlessReality,
    config: {
      'port': 443,
      'uuid': '00000000-0000-0000-0000-000000000000',
      'reality': {'public_key': 'pub', 'short_id': '12'},
    },
  );
  const usHy2 = ServerNode(
    id: 'us-1',
    name: 'NewYork-01',
    countryCode: 'US',
    address: '198.51.100.20',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );

  group('StrictIsolationSettings & IsolationPolicyResolver', () {
    test('сериализует настройки и не портит сохранённые правила при выключении',
        () {
      const original = StrictIsolationSettings(
        enabled: true,
        blockLan: false,
        pinExitIp: true,
      );
      final restored = StrictIsolationSettings.fromJsonString(
        original.toJsonString(),
      );
      expect(restored, original);

      const base = RoutingSnapshot(
        mode: RoutingMode.smart,
        bypassLocalNetwork: true,
        splitDnsEnabled: true,
        ipv6Enabled: true,
        bypassDomains: ['sub.example.com'],
        captiveBypassDomains: ['captive.apple.com'],
        userRules: [
          SplitRule(
            id: 'u1',
            type: RuleType.domainSuffix,
            pattern: 'bank.ru',
            action: RuleAction.direct,
          ),
          SplitRule(
            id: 'u2',
            type: RuleType.app,
            pattern: 'com.bank.app',
            action: RuleAction.direct,
          ),
          SplitRule(
            id: 'u3',
            type: RuleType.domainSuffix,
            pattern: 'ads.example',
            action: RuleAction.block,
          ),
        ],
        packRules: [
          SplitRule(
            id: 'p1',
            type: RuleType.domainSuffix,
            pattern: 'ru',
            action: RuleAction.direct,
            builtin: true,
          ),
          SplitRule(
            id: 'p2',
            type: RuleType.domainSuffix,
            pattern: 'tracker.example',
            action: RuleAction.block,
            builtin: true,
          ),
        ],
        ruleSets: [
          LocalRuleSetRef(
            tag: 'geo-ru',
            path: '/tmp/ru.srs',
            action: RuleAction.direct,
          ),
          LocalRuleSetRef(
            tag: 'ads',
            path: '/tmp/ads.srs',
            action: RuleAction.block,
          ),
        ],
      );

      // При выключении — всё исходное сохраняется.
      expect(
        identical(
          IsolationPolicyResolver.apply(base, const StrictIsolationSettings()),
          base,
        ),
        isTrue,
      );

      // При включении — остаётся только Global, block-правила, remote-dns и защита от утечек.
      final strict = IsolationPolicyResolver.apply(
        base,
        const StrictIsolationSettings(enabled: true, blockLan: true),
      );
      expect(strict.mode, RoutingMode.global);
      expect(strict.bypassLocalNetwork, isFalse);
      expect(strict.splitDnsEnabled, isFalse);
      expect(strict.ipv6Enabled, isFalse);
      expect(strict.blockStun, isTrue);
      expect(strict.blockStunPorts, isTrue);
      expect(strict.strictIsolation, isTrue);
      expect(strict.bypassDomains, isEmpty);
      expect(strict.captiveBypassDomains, isEmpty);
      expect(strict.userRules.map((r) => r.id), ['u3']);
      expect(strict.packRules.map((r) => r.id), ['p2']);
      expect(strict.ruleSets.map((r) => r.tag), ['ads']);

      final decoded = jsonDecode(
        SingBoxConfigGenerator.generate(
          deHy2,
          routing: strict,
          ruleSets: const [
            LocalRuleSetRef(
              tag: 'extra-ru-direct',
              path: 'ru.srs',
              action: RuleAction.direct,
            ),
            LocalRuleSetRef(
              tag: 'extra-ads-block',
              path: 'ads.srs',
              action: RuleAction.block,
            ),
          ],
        ),
      ) as Map<String, dynamic>;
      final route = decoded['route'] as Map<String, dynamic>;
      final rules =
          (route['rules'] as List<dynamic>).cast<Map<String, dynamic>>();
      final ruleSetDefs =
          (route['rule_set'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(ruleSetDefs.any((r) => r['tag'] == 'extra-ru-direct'), isFalse);
      expect(ruleSetDefs.any((r) => r['tag'] == 'extra-ads-block'), isTrue);
      final dns = decoded['dns'] as Map<String, dynamic>;

      expect(route['final'], 'proxy');
      expect(dns['strategy'], 'ipv4_only');
      expect(
        (dns['rules'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .any((r) => r['server'] == 'bootstrap-dns'),
        isFalse,
      );
      expect(
        rules.any((r) => r['protocol'] == 'stun' && r['action'] == 'reject'),
        isTrue,
      );
      expect(
        rules.any(
          (r) =>
              r['network'] == 'udp' &&
              (r['port'] as List?)?.contains(3478) == true &&
              r['action'] == 'reject',
        ),
        isTrue,
      );
      expect(
        rules.any(
          (r) =>
              r['network'] == 'udp' &&
              (r['port_range'] as List?)?.contains('19302:19305') == true &&
              r['action'] == 'reject',
        ),
        isTrue,
      );
      expect(
        rules.any(
          (r) =>
              (r['ip_cidr'] as List?)?.contains('::/0') == true &&
              r['action'] == 'reject',
        ),
        isTrue,
      );
      expect(
        rules.any(
          (r) => r['ip_is_private'] == true && r['action'] == 'reject',
        ),
        isTrue,
      );
    });
  });

  group('ExitIpProbe & EnvironmentReadinessChecker', () {
    test('разбирает trace-ответ с резервом на второй URL и отбрасывает мусор',
        () async {
      var calls = 0;
      final probe = ExitIpProbe(
        traceFetcher: (url, _) async {
          calls++;
          if (calls == 1) return null;
          return 'fl=12f\nh=cloudflare-dns.com\nip=203.0.113.42\nloc=de\n';
        },
      );
      final identity = await probe.probe();
      expect(calls, 2);
      expect(identity, isNotNull);
      expect(identity!.ip, '203.0.113.42');
      expect(identity.countryCode, 'DE');
      expect(identity.maskedIp, '203.0.•.42');

      expect(ExitIpProbe.parseTraceResponse('ip=1.2.3.4\nloc=XX\n'), isNull);
      expect(ExitIpProbe.parseTraceResponse('ip=1.2.3.4\nloc=T1\n'), isNull);
      expect(
        ExitIpProbe.parseTraceResponse('ip=example.com\nloc=DE\n'),
        isNull,
      );
      expect(ExitIpProbe.parseTraceResponse('invalid'), isNull);
      final v6 = ExitIpProbe.parseTraceResponse('ip=2001:db8::1\nloc=de\n');
      expect(v6, isNotNull);
      expect(v6!.countryCode, 'DE');
    });

    test('определяет совпадение/расхождение часового пояса, языка и ipType',
        () {
      final subNode = SubscriptionNode.fromJson(const {
        'id': 'de-1',
        'name': 'Berlin',
        'country': 'DE',
        'ip_type': 'datacenter',
        'domains': [
          {'address': '198.51.100.10', 'priority': 1, 'status': 'active'},
        ],
        'protocols': [],
      });

      final mismatch = EnvironmentReadinessChecker.evaluate(
        settings: const StrictIsolationSettings(enabled: true),
        serverCountryCode: 'DE',
        subscriptionNode: subNode,
        deviceTimezoneOffsetMinutes: 300, // UTC+5 vs DE (+60/+120)
        deviceLanguageCode: 'ru',
      );
      expect(mismatch.timezoneMatches, isFalse);
      expect(mismatch.languageMatches, isFalse);
      expect(mismatch.nodeIpKind, NodeIpKind.datacenter);
      expect(mismatch.hasEnvironmentWarnings, isTrue);
      expect(mismatch.formattedUtcOffset, 'UTC+5');

      final residentialNode = SubscriptionNode.fromJson(const {
        'id': 'de-2',
        'name': 'Berlin Home',
        'country': 'DE',
        'badges': ['residential'],
        'domains': [
          {'address': '198.51.100.11', 'priority': 1, 'status': 'active'},
        ],
        'protocols': [],
      });
      final clean = EnvironmentReadinessChecker.evaluate(
        settings: const StrictIsolationSettings(enabled: true),
        serverCountryCode: 'DE',
        subscriptionNode: residentialNode,
        deviceTimezoneOffsetMinutes: 120, // UTC+2 (CEST)
        deviceLanguageCode: 'de',
      );
      expect(clean.timezoneMatches, isTrue);
      expect(clean.languageMatches, isTrue);
      expect(clean.nodeIpKind, NodeIpKind.residential);
      expect(clean.isFullyReady, isTrue);

      final nonDcBadgeNode = SubscriptionNode.fromJson(const {
        'id': 'de-3',
        'name': 'Broadcast',
        'country': 'DE',
        'badges': ['broadcast', 'edtech'],
        'domains': [
          {'address': '198.51.100.12', 'priority': 1, 'status': 'active'},
        ],
        'protocols': [],
      });
      expect(
        EnvironmentReadinessChecker.resolveNodeIpKind(nonDcBadgeNode),
        NodeIpKind.unknown,
      );
      final disconnected = EnvironmentReadinessChecker.evaluate(
        settings: const StrictIsolationSettings(enabled: true),
      );
      expect(disconnected.isFullyReady, isFalse);
    });
  });

  group('StrictIsolationCoordinator, Failover & IP Pinning', () {
    late MockVpnMethodChannel channel;
    late TestStorage storage;

    setUp(() {
      channel = MockVpnMethodChannel();
      storage = TestStorage();
    });
    tearDown(() => channel.dispose());

    test(
        'закрепляет IP, держит Kill Switch при смене выхода и восстанавливает по подтверждению',
        () async {
      var traceText = 'ip=203.0.113.10\nloc=DE\n';
      late VpnConnectionService vpn;
      late StrictIsolationCoordinator coordinator;

      final settings = SettingsController(
        service: SettingsService(storage: storage),
        onKillSwitchApplied: (enabled) => vpn.setKillSwitchEnabled(enabled),
        onStrictIsolationApplied: (s) => coordinator.applySettings(s),
      );
      await settings.initialize();

      const currentSnapshot = RoutingSnapshot(
        mode: RoutingMode.smart,
        bypassLocalNetwork: true,
        splitDnsEnabled: true,
      );
      vpn = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        routingSnapshotProvider: () => IsolationPolicyResolver.apply(
          currentSnapshot,
          settings.strictIsolationSettings,
        ),
        killSwitchEnabled: () => settings.effectiveKillSwitchEnabled,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      final connection = ConnectionController(vpn);
      addTearDown(connection.dispose);

      var relaySwitches = 0;
      final failover = FailoverOrchestrator(
        healthMonitor: ProtocolHealthMonitor(
          healthProbe: (_) async => true,
          canaryProbe: (_, __) async => true,
        ),
        onSwitchProtocol: (proto) => vpn.switchProtocol(proto),
        onSwitchBackupRelay: () async {
          relaySwitches++;
          return true;
        },
      );
      addTearDown(failover.dispose);

      coordinator = StrictIsolationCoordinator(
        settings: settings,
        vpnService: vpn,
        connection: connection,
        failover: failover,
        exitProbe: ExitIpProbe(traceFetcher: (_, __) async => traceText),
      )..start();
      addTearDown(coordinator.dispose);

      // 1. Включаем строгую изоляцию до старта: Kill Switch не режет офлайн-сеть,
      // но effectiveKillSwitchEnabled и strictSameExitOnly уже активны.
      await settings.setStrictIsolationEnabled(true);
      expect(settings.effectiveKillSwitchEnabled, isTrue);
      expect(channel.killSwitchEnabled, isFalse);
      expect(failover.strictSameExitOnly, isTrue);

      // 2. Подключаемся к DE → закрепляется 203.0.113.10 (DE).
      await connection.connect(deHy2, fallbackNodes: const [deHy2, deVless]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vpn.currentState, ConnectionState.connected);
      expect(coordinator.pinnedExit?.ip, '203.0.113.10');
      expect(coordinator.pinnedExit?.countryCode, 'DE');
      expect(channel.killSwitchEnabled, isTrue);

      // 3. Failover остаётся на том же узле (релейный хоп запрещён).
      await failover.start(
        deHy2,
        ProtocolType.hysteria2,
        availableProtocols: const [ProtocolType.hysteria2],
        startHealthTimer: false,
      );
      final recovered = await failover.recoverFromTrafficFailure();
      expect(recovered, isFalse);
      expect(relaySwitches, 0);

      // 4. Неожиданная смена выходного IP/страны → Kill Switch hold + ipMismatch.
      traceText = 'ip=198.51.100.99\nloc=NL\n';
      await coordinator.verifyExitIp();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(vpn.currentState, ConnectionState.error);
      expect(vpn.isKillSwitchActive, isTrue);
      expect(connection.errorCode, ConnectionError.killSwitchActive);
      expect(coordinator.ipMismatch?.previous.countryCode, 'DE');
      expect(coordinator.ipMismatch?.current.countryCode, 'NL');

      // 5. Пользователь подтверждает новый адрес → переподключение с новым якорем.
      await coordinator.confirmNewExitAndReconnect();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(vpn.currentState, ConnectionState.connected);
      expect(coordinator.ipMismatch, isNull);
      expect(coordinator.pinnedExit?.ip, '198.51.100.99');
      expect(coordinator.pinnedExit?.countryCode, 'NL');

      // 6. Осознанный выбор другого узла пользователем сбрасывает старый якорь без ложной тревоги.
      traceText = 'ip=192.0.2.77\nloc=US\n';
      await connection.switchNode(usHy2, fallbackNodes: const [usHy2]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vpn.currentState, ConnectionState.connected);
      expect(coordinator.ipMismatch, isNull);
      expect(coordinator.pinnedExit?.countryCode, 'US');

      // 7. Смена только pinExitIp не дёргает resetConnections/reload,
      // а повторное включение с тем же конфигом сбрасывает старые соединения.
      final reloadsAtStart = channel.reloadCalls;
      final resetsAtStart = channel.resetConnectionsCalls;
      await coordinator.setPinExitIp(false);
      expect(channel.reloadCalls, reloadsAtStart);
      expect(channel.resetConnectionsCalls, resetsAtStart);

      final reloadsBefore = channel.reloadCalls;
      await settings.setStrictIsolationEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(channel.killSwitchEnabled, isFalse);
      expect(channel.reloadCalls, greaterThan(reloadsBefore));
      await vpn.applyStrictIsolation(enabled: true);
      expect(channel.resetConnectionsCalls, greaterThanOrEqualTo(1));

      // 8. Ошибка применения политики откатывает флаг в SettingsController.
      final failingSettings = SettingsController(
        service: SettingsService(storage: TestStorage()),
        onStrictIsolationApplied: (_) => throw StateError('reload_failed'),
      );
      await failingSettings.initialize();
      await failingSettings.setStrictIsolationEnabled(true);
      expect(failingSettings.strictIsolationEnabled, isFalse);
      expect(failingSettings.errorMessage, isNotNull);

      // 9. Выключение строгой изоляции в удержании Kill Switch разблокирует сеть.
      await settings.setStrictIsolationEnabled(true);
      await settings.setStrictIsolationSettings(
        settings.strictIsolationSettings.copyWith(pinExitIp: true),
      );
      traceText = 'ip=203.0.113.55\nloc=DE\n';
      await coordinator.verifyExitIp();
      traceText = 'ip=198.51.100.77\nloc=FR\n';
      await coordinator.verifyExitIp();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(vpn.currentState, ConnectionState.error);
      expect(vpn.isKillSwitchActive, isTrue);
      expect(coordinator.ipMismatch, isNotNull);

      await settings.setStrictIsolationEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(channel.killSwitchEnabled, isFalse);
      expect(vpn.currentState, ConnectionState.disconnected);
      expect(coordinator.ipMismatch, isNull);
    });

    test(
        'blockLanAlways и pinExitIpAlways работают вне «Максимума» и не ломают старый JSON',
        () async {
      // Старый JSON без новых полей — оба флага false, чтобы ничего внезапно не сломалось.
      final legacy = StrictIsolationSettings.fromJsonString(
        '{"enabled":false,"blockLan":true,"pinExitIp":true}',
      );
      expect(legacy.blockLanAlways, isFalse);
      expect(legacy.pinExitIpAlways, isFalse);
      expect(legacy.effectiveBlockLan, isFalse);
      expect(legacy.effectivePinExitIp, isFalse);

      // В обычном режиме blockLanAlways закрывает LAN раньше пользовательских direct-правил.
      const base = RoutingSnapshot(
        mode: RoutingMode.smart,
        bypassLocalNetwork: true,
        splitDnsEnabled: true,
        userRules: [
          SplitRule(
            id: 'u1',
            type: RuleType.domainSuffix,
            pattern: 'bank.ru',
            action: RuleAction.direct,
          ),
          SplitRule(
            id: 'u_lan',
            type: RuleType.ipCidr,
            pattern: '192.168.1.1/32',
            action: RuleAction.direct,
          ),
        ],
      );
      final lanBlocked = IsolationPolicyResolver.apply(
        base,
        legacy.copyWith(blockLanAlways: true),
      );
      expect(lanBlocked.mode, RoutingMode.smart);
      expect(lanBlocked.strictIsolation, isFalse);
      expect(lanBlocked.splitDnsEnabled, isTrue);
      expect(lanBlocked.bypassLocalNetwork, isFalse);
      expect(lanBlocked.blockLocalNetwork, isTrue);
      expect(lanBlocked.userRules.map((r) => r.id), ['u1', 'u_lan']);

      final decoded = jsonDecode(
        SingBoxConfigGenerator.generate(deHy2, routing: lanBlocked),
      ) as Map<String, dynamic>;
      final rules =
          ((decoded['route'] as Map<String, dynamic>)['rules'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final rejectIdx = rules.indexWhere(
        (r) => r['ip_is_private'] == true && r['action'] == 'reject',
      );
      final userLanIdx = rules.indexWhere(
        (r) =>
            (r['ip_cidr'] as List?)?.contains('192.168.1.1/32') == true &&
            r['outbound'] == 'direct',
      );
      expect(rejectIdx, greaterThanOrEqualTo(0));
      expect(userLanIdx, greaterThan(rejectIdx));
      expect(
        rules.any(
          (r) => r['ip_is_private'] == true && r['outbound'] == 'direct',
        ),
        isFalse,
      );

      // Вход и выход из «Максимума» сохраняют выбор пользователя для обычного режима.
      var traceText = 'ip=203.0.113.10\nloc=DE\n';
      final channel = MockVpnMethodChannel();
      late VpnConnectionService vpn;
      late StrictIsolationCoordinator coordinator;
      late SettingsController settings;
      settings = SettingsController(
        service: SettingsService(storage: TestStorage()),
        onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
        onStrictIsolationApplied: (s) => coordinator.applySettings(s),
        killSwitchSupported: () => vpn.isKillSwitchSupported,
      );
      await settings.initialize();
      vpn = VpnConnectionService(
        mode: VpnServiceMode.real,
        channel: channel,
        killSwitchEnabled: () => settings.effectiveKillSwitchEnabled,
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (_) async => true,
          attempts: 1,
          retryDelay: Duration.zero,
        ),
        latencyFirstDelay: const Duration(hours: 1),
      );
      final connection = ConnectionController(vpn);
      final failover = FailoverOrchestrator(
        healthMonitor: ProtocolHealthMonitor(
          healthProbe: (_) async => true,
          canaryProbe: (_, __) async => true,
        ),
      );
      coordinator = StrictIsolationCoordinator(
        settings: settings,
        vpnService: vpn,
        connection: connection,
        failover: failover,
        exitProbe: ExitIpProbe(traceFetcher: (_, __) async => traceText),
      )..start();
      addTearDown(() {
        coordinator.dispose();
        connection.dispose();
        channel.dispose();
      });

      await connection.connect(deHy2, fallbackNodes: const [deHy2]);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      await coordinator.setPinExitIp(true);
      await coordinator.setBlockLan(true);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(settings.strictIsolationEnabled, isFalse);
      expect(settings.strictIsolationSettings.pinExitIpAlways, isTrue);
      expect(settings.strictIsolationSettings.blockLanAlways, isTrue);
      expect(failover.strictSameExitOnly, isTrue);
      expect(coordinator.pinnedExit?.countryCode, 'DE');

      // Вход и выход из «Максимума» не затирают обычные настройки,
      // а выключение pinExitIp в «Максимуме» снимает ограничение failover.
      await settings.setStrictIsolationEnabled(true);
      await coordinator.setBlockLan(false);
      await coordinator.setPinExitIp(false);
      expect(failover.strictSameExitOnly, isFalse);
      await settings.setStrictIsolationEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(settings.strictIsolationSettings.blockLan, isFalse);
      expect(settings.strictIsolationSettings.blockLanAlways, isTrue);
      expect(settings.strictIsolationSettings.pinExitIpAlways, isTrue);
      expect(coordinator.pinnedExit?.countryCode, 'DE');

      // Смена IP вне «Максимума» при включённом слежении ставит удержание.
      traceText = 'ip=198.51.100.77\nloc=NL\n';
      await coordinator.verifyExitIp();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(coordinator.ipMismatch?.current.countryCode, 'NL');
      expect(vpn.currentState, ConnectionState.error);
      expect(vpn.isKillSwitchActive, isTrue);

      // Смена blockLanAlways во время удержания НЕ открывает сеть.
      await coordinator.setBlockLan(false);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(vpn.currentState, ConnectionState.error);
      expect(vpn.isKillSwitchActive, isTrue);
      expect(coordinator.ipMismatch, isNotNull);

      // Выключение слежения за IP во время удержания чисто снимает паузу.
      await coordinator.setPinExitIp(false);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(coordinator.ipMismatch, isNull);
      expect(vpn.currentState, ConnectionState.disconnected);
      expect(vpn.isKillSwitchActive, isFalse);
    });
  });
}
