import 'dart:async';
import 'dart:io';

import 'package:fetu/core/di/modules/app_reset_coordinator.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/core/storage/pending_reset_marker.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart'
    as vpn_state;
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/last_server_memory.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/services/ruleset_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_storage.dart';
import '../../mocks/mock_vpn_method_channel.dart';

void main() {
  const sampleNode = ServerNode(
    id: 'srv-1',
    name: 'Berlin',
    countryCode: 'DE',
    address: '198.51.100.1',
    protocol: ProtocolType.hysteria2,
    config: {'port': 443, 'password': 'pw'},
  );

  test(
      'полный сброс отключает VPN, удаляет кэши и возвращает настройки к первому запуску',
      () async {
    final storage = TestStorage();
    final cacheDir = await Directory.systemTemp.createTemp('fetu_reset_test_');
    addTearDown(() async {
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    });
    final cachedFile =
        File('${cacheDir.path}${Platform.pathSeparator}test.srs');
    await cachedFile.writeAsString('srs-bytes');

    final channel = MockVpnMethodChannel();
    addTearDown(channel.dispose);

    late VpnConnectionService vpn;
    final settings = SettingsController(
      service: SettingsService(storage: storage),
      onKillSwitchApplied: (v) => vpn.setKillSwitchEnabled(v),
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
    final theme = ThemeController(storage);
    await theme.initialize();
    final disclosures = DataDisclosurePreferences(storage);
    await disclosures.initialize();
    final deviceIdentity = DeviceIdentity(storage: storage);
    final protocolPrefs = NodeProtocolPreferenceController(storage: storage);
    await protocolPrefs.initialize();
    final split = SplitTunnelController(storage: storage);
    await split.initialize();
    final networkMemory = NetworkProfileMemory(storage: storage);
    final roaming = NetworkRoamingController(memory: networkMemory);
    await roaming.initialize();
    final lastServer = LastServerMemory(storage: storage);
    await lastServer.initialize();
    final ping = PingService();
    final servers = ServerListController(
      pingService: ping,
      scorer: SmartNodeScorer(pingService: ping, networkMemory: networkMemory),
      networkMemory: networkMemory,
      roamingController: roaming,
      lastServerMemory: lastServer,
    );
    final ruleSetCache = RuleSetCacheManager(
      storage: storage,
      cacheDirProvider: () async => cacheDir,
    );
    final primarySub = SubscriptionController(
      storage: storage,
      ruleSetCacheManager: ruleSetCache,
      fetcher: (_) async =>
          '{"version":2,"name":"TestSub","servers":[{"id":"srv-1","name":"Berlin","country":"DE","address":"198.51.100.1","protocols":[{"type":"hysteria2","port":443,"password":"pw"}]}]}',
    );
    final providers = ProvidersController(
      primary: primarySub,
      storage: storage,
      createExtra: (k) => SubscriptionController(
        storage: storage,
        storageKey: k,
        fetcher: (_) async => '',
      ),
    );
    final diagnostics = DiagnosticsController(
      probe: RealDelayProbe(),
      builder: DiagnosticReportBuilder(
        snapshotProvider: () => DiagnosticSnapshot(
          tunnelMode: 'mock',
          connectionState: connection.state,
          activeSplitRules: 0,
          totalSplitRules: 0,
        ),
      ),
      isTunnelActive: () => connection.state.isActive,
    );

    addTearDown(() {
      diagnostics.dispose();
      providers.dispose();
      servers.dispose();
      roaming.dispose();
      split.dispose();
      protocolPrefs.dispose();
      connection.dispose();
      settings.dispose();
      theme.dispose();
    });

    // Насыщаем все контроллеры пользовательскими настройками и активной сессией.
    await settings.setLanguage(AppLanguageMode.en);
    await settings.setKillSwitch(true);
    await settings.setDnsSettings(const DnsSettings(presetId: 'adguard'));
    await settings.setStrictIsolationEnabled(true);
    await theme.setThemeMode(AppThemeMode.light);
    await disclosures.accept(DataDisclosure.subscription);
    final firstId = await deviceIdentity.installId();
    expect(firstId, isNotEmpty);
    await protocolPrefs.setPreference('srv-1', ProtocolType.vlessReality);
    await split.setRoutingMode(RoutingMode.global);
    await split.addRule(
      type: RuleType.domain,
      pattern: 'example.org',
      action: RuleAction.direct,
    );
    await lastServer.save('srv-1');
    await primarySub.addFromUrl('https://example.com/sub');
    servers.syncWithSubscription(primarySub.subscription);
    CoreEventLog.instance
        .record('tunnel', CoreLogLevel.info, 'state=connected');

    await connection.connect(sampleNode, fallbackNodes: const [sampleNode]);
    if (vpn.currentState != vpn_state.ConnectionState.connected) {
      await vpn.stateStream.firstWhere(
        (s) => s == vpn_state.ConnectionState.connected,
      );
    }
    expect(vpn.currentState, vpn_state.ConnectionState.connected);

    var autostartDisabled = false;
    var storageCleared = false;
    final reset = AppResetCoordinator(
      settings: settings,
      theme: theme,
      connection: connection,
      vpnService: vpn,
      providers: providers,
      ruleSetCache: ruleSetCache,
      dataDisclosures: disclosures,
      deviceIdentity: deviceIdentity,
      protocolPreferences: protocolPrefs,
      splitTunnel: split,
      roaming: roaming,
      servers: servers,
      diagnostics: diagnostics,
      eventLog: CoreEventLog.instance,
      clearAllStorageOverride: () async {
        storageCleared = true;
        await storage.clear();
      },
      disableAutostartOverride: () async {
        autostartDisabled = true;
      },
    );
    addTearDown(reset.dispose);

    final ok = await reset.resetAll();

    expect(ok, isTrue);
    expect(reset.isResetting, isFalse);
    expect(storageCleared, isTrue);
    expect(autostartDisabled, isTrue);
    expect(await cachedFile.exists(), isFalse);
    expect(vpn.currentState, vpn_state.ConnectionState.disconnected);
    expect(settings.language, AppLanguageMode.system);
    expect(settings.killSwitchEnabled, isFalse);
    expect(settings.strictIsolationSettings, const StrictIsolationSettings());
    expect(theme.themeMode, AppThemeMode.dark);
    expect(disclosures.isAccepted(DataDisclosure.subscription), isFalse);
    expect(protocolPrefs.preferenceFor('srv-1'), isNull);
    expect(split.mode, RoutingMode.smart);
    expect(split.rules, isEmpty);
    expect(roaming.isSmartRoamingEnabled, isTrue);
    expect(lastServer.nodeId, isNull);
    expect(primarySub.subscription, isNull);
    expect(servers.allServers, isEmpty);
    expect(CoreEventLog.instance.entries, isEmpty);
    expect(await deviceIdentity.installId(), isNot(equals(firstId)));
  });

  test('resetAll возвращает false и сбрасывает busy-флаг при ошибке очистки',
      () async {
    final storage = TestStorage();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    final theme = ThemeController(storage);
    await theme.initialize();

    final reset = AppResetCoordinator(
      settings: settings,
      theme: theme,
      clearAllStorageOverride: () async => throw StateError('disk locked'),
    );
    addTearDown(() {
      reset.dispose();
      settings.dispose();
      theme.dispose();
    });

    final ok = await reset.resetAll();
    expect(ok, isFalse);
    expect(reset.isResetting, isFalse);
  });

  test('A24: сбой очистки хранилищ не пропускает сброс контроллеров', () async {
    final storage = TestStorage();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    await settings.setLanguage(AppLanguageMode.en);
    final theme = ThemeController(storage);
    await theme.initialize();
    await theme.setThemeMode(AppThemeMode.light);
    final disclosures = DataDisclosurePreferences(storage);
    await disclosures.initialize();
    await disclosures.accept(DataDisclosure.subscription);
    final deviceIdentity = DeviceIdentity(storage: storage);
    await deviceIdentity.installId();

    final reset = AppResetCoordinator(
      settings: settings,
      theme: theme,
      dataDisclosures: disclosures,
      deviceIdentity: deviceIdentity,
      clearAllStorageOverride: () async => throw StateError('disk locked'),
    );
    addTearDown(() {
      reset.dispose();
      settings.dispose();
      theme.dispose();
    });

    final ok = await reset.resetAll();

    expect(ok, isFalse);
    expect(reset.isResetting, isFalse);
    // Даже при сбое хранилища состояние в памяти сброшено.
    expect(settings.language, AppLanguageMode.system);
    expect(theme.themeMode, AppThemeMode.dark);
    expect(disclosures.isAccepted(DataDisclosure.subscription), isFalse);
  });

  test('A68: метка сброса остаётся при сбое и снимается после успеха',
      () async {
    final dataDir = await Directory.systemTemp.createTemp('fetu_marker_');
    addTearDown(() async {
      if (await dataDir.exists()) await dataDir.delete(recursive: true);
    });
    final marker = PendingResetMarker(
      directoryProvider: () async => dataDir,
    );
    final storage = TestStorage();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    final theme = ThemeController(storage);
    await theme.initialize();

    final failing = AppResetCoordinator(
      settings: settings,
      theme: theme,
      resetMarker: marker,
      clearAllStorageOverride: () async => throw StateError('disk locked'),
    );
    addTearDown(failing.dispose);

    expect(await failing.resetAll(), isFalse);
    expect(
      await marker.isPending(),
      isTrue,
      reason: 'при сбое метка остаётся для дозавершения',
    );

    final ok = AppResetCoordinator(
      settings: settings,
      theme: theme,
      resetMarker: marker,
      clearAllStorageOverride: () async {},
    );
    addTearDown(ok.dispose);
    expect(await ok.resetAll(), isTrue);
    expect(await marker.isPending(), isFalse);
  });

  test('C26: после dispose оставшиеся шаги сброса не выполняются', () async {
    final storage = TestStorage();
    final settings =
        SettingsController(service: SettingsService(storage: storage));
    await settings.initialize();
    await settings.setLanguage(AppLanguageMode.en);
    final theme = ThemeController(storage);
    await theme.initialize();
    await theme.setThemeMode(AppThemeMode.light);

    final gate = Completer<void>();
    final reset = AppResetCoordinator(
      settings: settings,
      theme: theme,
      clearAllStorageOverride: () async {
        await gate.future;
        throw StateError('stopped');
      },
    );

    final future = reset.resetAll();
    await Future<void>.delayed(Duration.zero);
    reset.dispose();
    gate.complete();
    final ok = await future;

    expect(ok, isFalse);
    expect(settings.language, AppLanguageMode.en);
    expect(theme.themeMode, AppThemeMode.light);
    settings.dispose();
    theme.dispose();
  });

  test('A25: неподтверждённое снятие Kill Switch не стирает данные', () async {
    final storage = TestStorage();
    final channel = _RejectDisarmChannel();
    late final VpnConnectionService vpn;
    final settings = SettingsController(
      service: SettingsService(storage: storage),
      onKillSwitchApplied: (v) async {
        await vpn.setKillSwitchEnabled(v);
      },
    );
    await settings.initialize();
    vpn = VpnConnectionService(
      mode: VpnServiceMode.real,
      channel: channel,
      killSwitchEnabled: () => settings.effectiveKillSwitchEnabled,
    );
    addTearDown(() {
      vpn.dispose();
      channel.dispose();
      settings.dispose();
    });
    await vpn.ensureInitialStateSynced();
    channel.killSwitchEnabled = true;
    await vpn.engageKillSwitch();
    expect(vpn.isKillSwitchActive, isTrue);
    await settings.setKillSwitch(true);
    final theme = ThemeController(storage);
    await theme.initialize();
    await theme.setThemeMode(AppThemeMode.light);
    var storageCleared = false;
    final reset = AppResetCoordinator(
      settings: settings,
      theme: theme,
      vpnService: vpn,
      clearAllStorageOverride: () async => storageCleared = true,
    );
    addTearDown(reset.dispose);

    final ok = await reset.resetAll();

    expect(ok, isFalse);
    // Kill Switch может всё ещё держать блокировку — данные и UI оставлены,
    // чтобы пользователь мог его снять.
    expect(storageCleared, isFalse);
    expect(theme.themeMode, AppThemeMode.light);
    expect(settings.killSwitchEnabled, isTrue);
  });
}

/// Канал, который не подтверждает снятие Kill Switch (аудит A25).
class _RejectDisarmChannel extends MockVpnMethodChannel {
  @override
  Future<bool> setKillSwitch(bool enabled) async {
    if (enabled) return super.setKillSwitch(true);
    return false;
  }
}
