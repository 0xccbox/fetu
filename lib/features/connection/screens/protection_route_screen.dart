import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/network_roaming_controller.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../servers/models/network_snapshot.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/services/isolation_policy_resolver.dart';
import '../controllers/connection_controller.dart';
import '../controllers/protection_route_controller.dart';
import '../models/connection_state.dart' as vpn;
import '../models/server_node.dart';
import '../widgets/protection_route_facts.dart';
import '../widgets/protection_route_header.dart';
import '../widgets/protection_route_timeline.dart';

/// Экран «Маршрут защиты»: наглядно показывает путь трафика от устройства
/// через туннель и сервер выхода к сайтам, а также фактический IP выхода.
///
/// Проверка внешнего адреса запускается один раз при открытии подключённого
/// экрана и по кнопке «Проверить снова»; сырой IP не логируется.
class ProtectionRouteScreen extends StatefulWidget {
  /// Создаёт экран маршрута защиты.
  const ProtectionRouteScreen({super.key});

  @override
  State<ProtectionRouteScreen> createState() => _ProtectionRouteScreenState();
}

class _ProtectionRouteScreenState extends State<ProtectionRouteScreen> {
  String _requestedExitKey = '';

  void _scheduleExitCheck(String exitKey) {
    if (exitKey.isEmpty) {
      _requestedExitKey = '';
      return;
    }
    if (_requestedExitKey == exitKey) return;
    _requestedExitKey = exitKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = context.read<ProtectionRouteController?>();
      if (controller == null) return;
      unawaited(controller.checkExit(exitKey));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final route = context.select<ConnectionController, _RouteSnapshot>(
      (connection) => _RouteSnapshot(
        state: connection.state,
        node: connection.currentNode,
        switching: connection.switchingNodeId != null,
        preparing: connection.isPreparing,
      ),
    );
    final network = context.select<NetworkRoamingController?, NetworkSnapshot?>(
      (controller) => controller?.currentSnapshot,
    );
    final settingsSnapshot = context
        .select<SettingsController?, ({bool killSwitch, bool strictIsolation})>(
      (settings) => (
        killSwitch: settings?.effectiveKillSwitchEnabled ?? false,
        strictIsolation: settings?.strictIsolationEnabled ?? false,
      ),
    );
    final savedRoutingMode =
        context.select<SplitTunnelController?, RoutingMode?>(
      (controller) => controller?.mode,
    );
    final effectiveRoutingMode = savedRoutingMode == null
        ? RoutingMode.global
        : IsolationPolicyResolver.effectiveMode(
            savedRoutingMode,
            strictIsolation: settingsSnapshot.strictIsolation,
          );
    final splitRouting = effectiveRoutingMode != RoutingMode.global;
    final latencyMs = context.select<ServerListController?, int?>(
      (servers) =>
          route.node == null ? null : servers?.latencyForNode(route.node!.id),
    );
    final exitController = context.watch<ProtectionRouteController?>();
    // Проверять выход через обычный HTTP-клиент можно только когда весь
    // трафик гарантированно идёт через VPN; в раздельном режиме запрос мог бы
    // уйти напрямую и показать адрес интернет-провайдера как выходной IP.
    final exitKey = splitRouting ? '' : route.exitKey;
    _scheduleExitCheck(exitKey);
    final exit = exitKey.isEmpty ? null : exitController?.exitFor(exitKey);
    final exitChecking =
        exitKey.isNotEmpty && (exitController?.isCheckingFor(exitKey) ?? false);
    final exitFailed =
        exitKey.isNotEmpty && (exitController?.failedFor(exitKey) ?? false);
    final exitCheckedAt =
        exitKey.isEmpty ? null : exitController?.checkedAtFor(exitKey);

    final model = ProtectionRouteTimelineModel(
      active: route.active,
      splitRouting: splitRouting,
      network: network,
      protocolName: route.node?.protocol.displayName,
      killSwitchOn: settingsSnapshot.killSwitch,
      routingMode: savedRoutingMode == null ? null : effectiveRoutingMode,
      server: route.node,
      latencyMs: latencyMs,
      exit: exit,
      exitChecking: exitChecking,
      exitFailed: exitFailed,
      exitCheckedAt: exitCheckedAt,
      onCheckExit: exitKey.isEmpty || exitController == null
          ? null
          : () => unawaited(exitController.checkExit(exitKey)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.routeTitle),
        centerTitle: false,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                ProtectionRouteHeader(
                  state: route.state,
                  node: route.node,
                  switching: route.switching,
                  preparing: route.preparing,
                ),
                const SizedBox(height: 16),
                ProtectionRouteTimeline(model: model),
                const SizedBox(height: 18),
                ProtectionRouteFacts(
                  splitRouting: route.active && splitRouting,
                ),
                if (!route.active) ...[
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 48,
                    child: FilledButton.tonalIcon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.shield_outlined, size: 18),
                      label: Text(l10n.routeSelectServerAction),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RouteSnapshot {
  const _RouteSnapshot({
    required this.state,
    required this.node,
    required this.switching,
    required this.preparing,
  });

  final vpn.ConnectionState state;
  final ServerNode? node;
  final bool switching;
  final bool preparing;

  bool get active => state == vpn.ConnectionState.connected && !switching;

  String get exitKey {
    final current = node;
    if (!active || current == null) return '';
    return '${current.id}|${current.candidateKey}|${current.protocol.name}';
  }

  @override
  bool operator ==(Object other) =>
      other is _RouteSnapshot &&
      other.state == state &&
      other.switching == switching &&
      other.preparing == preparing &&
      other.node?.id == node?.id &&
      other.node?.candidateKey == node?.candidateKey &&
      other.node?.protocol == node?.protocol &&
      other.node?.name == node?.name &&
      other.node?.countryCode == node?.countryCode;

  @override
  int get hashCode => Object.hash(
        state,
        switching,
        preparing,
        node?.id,
        node?.candidateKey,
        node?.protocol,
        node?.name,
        node?.countryCode,
      );
}
