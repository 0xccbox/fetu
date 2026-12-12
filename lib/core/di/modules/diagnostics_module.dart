import 'dart:io';

import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/services/tunnel_core_journal.dart';
import 'package:fetu/features/connection/services/tunnel_core_selector.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/diagnostics/models/diagnostic_report.dart';
import 'package:fetu/features/diagnostics/services/diagnostic_report_builder.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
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

  final journal =
      sl.isRegistered<TunnelCoreJournal>() ? sl<TunnelCoreJournal>() : null;
  final core = tunnelCoreForDiagnostics(
    realMode: service.mode == VpnServiceMode.real,
    state: connection.state,
    journal: journal,
    nextConnectionCore: () => TunnelCoreSelector.current,
  );

  return DiagnosticSnapshot(
    uiMode: sl<SettingsController>().mode,
    tunnelMode: service.mode.name,
    tunnelCore: core.core,
    tunnelCoreReason: core.reason,
    coreJournal: journal?.summary,
    connectionState: connection.state,
    platformLabel: _currentPlatformLabel(),
    protocol: connection.currentNode?.protocol,
    connectionError: connection.errorCode,
    metrics: connection.state.isActive ? connection.metrics : null,
    routingMode: splitTunnel.mode,
    activeSplitRules: splitTunnel.activeRules.length,
    totalSplitRules: splitTunnel.rules.length,
    networkKind: roaming?.currentSnapshot.kind,
    hasCaptivePortal: roaming?.currentSnapshot.isCaptivePortal ?? false,
    providerName: providerName,
    subscriptionExpiresAt: subscription?.expireAt,
    subscriptionNodeCount: subscription?.nodes.length,
    startupWarnings: CoreEventLog.instance.startupWarnings,
  );
}

/// Ядро и причина для строки «Ядро» диагностики.
///
/// Пока сессия жива (подключена или меняется) — её выбор из [journal]: ядро и
/// причина, с которыми она началась; после перезапуска приложения выбор
/// берётся из сохранённой записи. «Отключено» и «ошибка» — сессии нет:
/// прошлый выбор не выдаётся за факт, показывается то, что платформа и
/// пользователь выбрали для следующего подключения ([nextConnectionCore]).
/// Какое ядро возьмёт его маршрутизатор, заранее неизвестно — строка «Ядро»
/// об этом говорит. В режиме mock ядра нет.
///
/// Вынесено отдельно, чтобы правило проверялось тестом без всего графа DI.
@visibleForTesting
({
  TunnelCore? core,
  TunnelCoreChoiceReason? reason,
}) tunnelCoreForDiagnostics({
  required bool realMode,
  required ConnectionState state,
  required TunnelCoreJournal? journal,
  required TunnelCore Function() nextConnectionCore,
}) {
  if (!realMode) return (core: null, reason: null);
  if (state.hasSession) {
    final choice = journal?.lastChoice;
    if (choice != null) return (core: choice.core, reason: choice.reason);
  }
  return (core: nextConnectionCore(), reason: null);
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
