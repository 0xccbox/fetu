import 'dart:async';

import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:flutter/foundation.dart';

/// Реакция на смену сети (Wi-Fi ↔ сотовая): подсказка провайдера, MTU,
/// интервал замеров и при необходимости живое переключение канала.
Future<void> handleNetworkHandover(
  NetworkSnapshot snapshot, {
  ProtocolType? targetProtocol,
  int? suggestedMtu,
}) async {
  if (snapshot.kind != NetworkKind.none &&
      sl.isRegistered<ProvidersController>()) {
    unawaited(sl<ProvidersController>().checkAutoUpdatesIfDue());
  }

  if (sl.isRegistered<NetworkRoamingController>()) {
    unawaited(sl<NetworkRoamingController>().updateSnapshot(snapshot));
    if (!sl<NetworkRoamingController>().isSmartRoamingEnabled) return;
  }

  final service = sl.isRegistered<VpnConnectionService>()
      ? sl<VpnConnectionService>()
      : null;
  final activeSub =
      ProviderRouting.resolve(service?.routingNode)?.subscription ??
          (sl.isRegistered<SubscriptionController>()
              ? sl<SubscriptionController>().subscription
              : null);
  final hints = activeSub?.networkHints;
  final matchedHint = hints?.findBestHint(snapshot);
  final effectiveProtocol = matchedHint?.recommendedProtocol ?? targetProtocol;
  final effectiveMtu = matchedHint?.mtu ?? suggestedMtu;

  final forceCellular = sl.isRegistered<NetworkRoamingController>() &&
      sl<NetworkRoamingController>().forceCellularStealth &&
      snapshot.kind.isCellular;
  // На сотовой сети UDP-подсказка не должна обходить принудительный TCP.
  final preferredProtocol = forceCellular && (effectiveProtocol?.isUdp ?? false)
      ? null
      : effectiveProtocol;

  // Сначала обновляем MTU и интервал замеров, чтобы возможный switchProtocol
  // внутри FailoverOrchestrator сразу собрал конфиг с новым MTU (без двойного reload).
  var mtuChanged = false;
  if (service != null) {
    service.updateLatencyInterval(snapshot.suggestedLatencyInterval);
    mtuChanged = effectiveMtu != null && effectiveMtu != service.currentTunMtu;
    if (effectiveMtu != null) service.setTunMtu(effectiveMtu);
  }

  final protocolBefore = service?.currentNode?.protocol;
  if (sl.isRegistered<FailoverOrchestrator>()) {
    await sl<FailoverOrchestrator>().handleNetworkChange(
      preferredProtocol: preferredProtocol,
      forceTcp: forceCellular,
    );
  }

  if (service != null) {
    final protocolSwitched = protocolBefore != null &&
        service.currentNode?.protocol != protocolBefore;
    if (!protocolSwitched &&
        preferredProtocol != null &&
        preferredProtocol != service.currentNode?.protocol) {
      try {
        await service.switchProtocol(preferredProtocol);
      } catch (error) {
        if (kDebugMode) {
          debugPrint(
            '[NetworkHandover] protocol switch skipped: ${error.runtimeType}',
          );
        }
      }
    } else if (!protocolSwitched && mtuChanged) {
      await service.applySplitRules();
    }
  }
}
