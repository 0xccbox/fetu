import 'dart:async';

import 'package:fetu/core/di/modules/network_restriction_coordinator.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/models/network_kind.dart';
import 'package:fetu/features/servers/models/network_profile.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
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
  final bootstrapChanged = snapshot.kind != NetworkKind.none
      ? await ProviderRouting.refreshBootstrapDns(snapshot)
      : false;

  var forceCellular = false;
  if (sl.isRegistered<NetworkRoamingController>()) {
    final roaming = sl<NetworkRoamingController>();
    await roaming.updateSnapshot(snapshot);
    forceCellular = roaming.forceCellularStealth && snapshot.kind.isCellular;
  }

  final service = sl.isRegistered<VpnConnectionService>()
      ? sl<VpnConnectionService>()
      : null;
  var matchedHint = ProviderRouting.hintFor(service?.routingNode, snapshot);
  if (sl.isRegistered<NetworkRestrictionCoordinator>()) {
    final restriction = await sl<NetworkRestrictionCoordinator>().preflight(
      cacheKey: snapshot.fingerprint,
    );
    if (restriction == NetworkRestriction.dpiFiltering) {
      matchedHint = (matchedHint ?? const NetworkHintRule()).copyWith(
        tlsFragment: true,
        recordFragment: true,
      );
    }
  }
  final effectiveProtocol = matchedHint?.recommendedProtocol ?? targetProtocol;
  final effectiveMtu = NetworkProfile.normalizeMtu(
    matchedHint?.mtu ?? suggestedMtu ?? snapshot.suggestedMtu,
  );

  // Сначала обновляем MTU (в т.ч. сброс к default/null даже при выключенном роуминге),
  // чтобы последующий reload или переключение протокола не держали устаревший MTU.
  var mtuChanged = false;
  var hintChanged = false;
  if (service != null) {
    service.updateLatencyInterval(snapshot.suggestedLatencyInterval);
    mtuChanged = effectiveMtu != service.currentTunMtu;
    service.setTunMtu(effectiveMtu);
    hintChanged = service.setNetworkHint(matchedHint);
  }
  // На сотовой сети UDP-подсказка не должна обходить принудительный TCP.
  final preferredProtocol = forceCellular && (effectiveProtocol?.isUdp ?? false)
      ? null
      : effectiveProtocol;

  final channelBefore = service?.currentNode?.candidateKey;
  if (sl.isRegistered<FailoverOrchestrator>()) {
    await sl<FailoverOrchestrator>().handleNetworkChange(
      preferredProtocol: preferredProtocol,
      forceTcp: forceCellular,
    );
  }

  if (service != null) {
    final channelSwitched = channelBefore != null &&
        service.currentNode?.candidateKey != channelBefore;
    if (!channelSwitched &&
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
    } else if (!channelSwitched && mtuChanged) {
      await service.applySplitRules(forceReload: bootstrapChanged);
    } else if (!channelSwitched && hintChanged) {
      await service.applySplitRules(forceReload: true);
    } else if (!channelSwitched && bootstrapChanged) {
      await service.applySplitRules(forceReload: true);
    }
  }
  if (snapshot.kind != NetworkKind.none &&
      sl.isRegistered<StrictIsolationCoordinator>() &&
      sl<StrictIsolationCoordinator>().isEnabled) {
    unawaited(sl<StrictIsolationCoordinator>().verifyExitIp());
  }
}
