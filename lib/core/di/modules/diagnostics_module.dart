import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';

/// Регистрирует контроллер диагностики (ФАЗА 10): снимок состояния
/// собирается здесь, в композиционном корне, — фичи не импортируют
/// чужие контроллеры (правило зависимостей).
void registerDiagnosticsServices() {
  sl.registerLazySingleton<DiagnosticsController>(
    () {
      final controller = DiagnosticsController(
        builder: DiagnosticReportBuilder(
          snapshotProvider: buildDiagnosticSnapshot,
        ),
        probe: RealDelayProbe(),
        isTunnelActive: () => sl<ConnectionController>().state.isActive,
      )..refresh();
      return controller;
    },
  );
}

/// Собирает снимок состояния приложения для диагностического отчёта.
///
/// Композиционный корень — единственное место, где контроллеры
/// разных фич читаются вместе (правило зависимостей CODEBASE_MAP).
DiagnosticSnapshot buildDiagnosticSnapshot() {
  final connection = sl<ConnectionController>();
  final splitTunnel = sl<SplitTunnelController>();
  final service = sl<VpnConnectionService>();
  final subscription =
      ProviderRouting.resolve(service.routingNode)?.subscription ??
          sl<SubscriptionController>().subscription;
  final providerName = subscription == null
      ? null
      : (subscription.branding?.appName ?? subscription.name).trim();

  return DiagnosticSnapshot(
    uiMode: sl<SettingsController>().mode,
    tunnelMode: service.mode.name,
    connectionState: connection.state,
    protocol: connection.currentNode?.protocol,
    metrics: connection.state.isActive ? connection.metrics : null,
    activeSplitRules: splitTunnel.activeRules.length,
    totalSplitRules: splitTunnel.rules.length,
    providerName: providerName,
    subscriptionExpiresAt: subscription?.expireAt,
    subscriptionNodeCount: subscription?.nodes.length,
    developerMeta: subscription?.cabinet?.developerMeta,
  );
}
