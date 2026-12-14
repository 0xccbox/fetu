import 'dart:io';

import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter/foundation.dart';

/// Регистрирует контроллер диагностики (ФАЗА 10): снимок состояния
/// собирается здесь, в композиционном корне, — фичи не импортируют
/// чужие контроллеры (правило зависимостей).
void registerDiagnosticsServices() {
  sl.registerLazySingleton<DiagnosticsController>(
    () {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(
          snapshotProvider: buildDiagnosticSnapshot,
          appVersion: AppVersionResolver.fullVersion,
        ),
        probe: RealDelayProbe(urlsProvider: resolveActiveHealthCheckUrls),
        isTunnelActive: () => sl<ConnectionController>().state.isActive,
        eventLog: CoreEventLog.instance,
        nativeCoreLogsProvider: () => sl<VpnConnectionService>().getCoreLogs(),
        snapshotDependencies: [
          if (sl.isRegistered<ConnectionController>())
            sl<ConnectionController>(),
          if (sl.isRegistered<SettingsController>()) sl<SettingsController>(),
          if (sl.isRegistered<SplitTunnelController>())
            sl<SplitTunnelController>(),
          if (sl.isRegistered<NetworkRoamingController>())
            sl<NetworkRoamingController>(),
        ],
      )..refresh();
      return controller;
    },
    dispose: (c) => c.dispose(),
  );
}

/// Собирает снимок состояния приложения для диагностического отчёта.
///
/// Композиционный корень — единственное место, где контроллеры
/// разных фич читаются вместе (правило зависимостей CODEBASE_MAP).
DiagnosticSnapshot buildDiagnosticSnapshot() {
  final connection = sl<ConnectionController>();
  final settings = sl<SettingsController>();
  final splitTunnel = sl<SplitTunnelController>();
  final service = sl<VpnConnectionService>();
  final roaming = sl.isRegistered<NetworkRoamingController>()
      ? sl<NetworkRoamingController>()
      : null;
  final subscription =
      ProviderRouting.resolve(service.routingNode)?.subscription ??
          sl<SubscriptionController>().subscription;
  final providerName = subscription == null
      ? null
      : (subscription.branding?.appName ?? subscription.name).trim();
  final strictIsolation = settings.strictIsolationEnabled;

  return DiagnosticSnapshot(
    uiMode: settings.mode,
    tunnelMode: service.mode.name,
    connectionState: connection.state,
    platformLabel: _currentPlatformLabel(),
    protocol: connection.currentNode?.protocol,
    connectionError: connection.errorCode,
    metrics: connection.state.isActive ? connection.metrics : null,
    routingMode: IsolationPolicyResolver.effectiveMode(
      splitTunnel.mode,
      strictIsolation: strictIsolation,
    ),
    activeSplitRules: IsolationPolicyResolver.effectiveActiveRules(
      splitTunnel.rules,
      strictIsolation: strictIsolation,
    ).length,
    totalSplitRules: splitTunnel.rules.length,
    networkKind: roaming?.currentSnapshot.kind,
    hasCaptivePortal: roaming?.currentSnapshot.isCaptivePortal ?? false,
    providerName: providerName,
    subscriptionExpiresAt: subscription?.expireAt,
    subscriptionNodeCount: subscription?.nodes.length,
    startupWarnings: CoreEventLog.instance.startupWarnings,
  );
}

String _currentPlatformLabel() {
  if (kIsWeb) return 'Web';
  if (Platform.isWindows) return 'Windows';
  if (Platform.isAndroid) return 'Android';
  if (Platform.isIOS) return 'iOS';
  if (Platform.isMacOS) return 'macOS';
  if (Platform.isLinux) return 'Linux';
  return Platform.operatingSystem;
}
