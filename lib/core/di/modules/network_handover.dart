import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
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
import 'package:fetu/features/servers/services/ping_service.dart';
import 'package:fetu/features/servers/services/smart_node_scorer.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';

Future<void>? _handoverInFlight;
String? _lastClearedFingerprint;

/// Реакция на смену сети (Wi-Fi ↔ сотовая): подсказка провайдера, MTU,
/// интервал замеров и при необходимости живое переключение канала.
///
/// На живом туннеле протокол НЕ меняется только из-за перехода Wi-Fi → сотовая
/// (решение владельца): настройка `cellularStealthOnly` действует при новом
/// подключении и выборе сервера, а работающий канал перебиндило ядро нативно.
/// Меняем параметры одним проходом через очередь операций и только если итоговый
/// JSON конфигурации действительно отличается от применённого.
Future<void> handleNetworkHandover(
  NetworkSnapshot snapshot, {
  ProtocolType? targetProtocol,
  int? suggestedMtu,
}) async {
  if (snapshot.kind == NetworkKind.none) return;
  final previous = _handoverInFlight;
  final completer = Completer<void>();
  _handoverInFlight = completer.future;
  try {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {}
    }
    await _runHandover(
      snapshot,
      targetProtocol: targetProtocol,
      suggestedMtu: suggestedMtu,
    );
    completer.complete();
  } catch (error, stackTrace) {
    completer.completeError(error, stackTrace);
    rethrow;
  } finally {
    if (identical(_handoverInFlight, completer.future)) {
      _handoverInFlight = null;
    }
  }
}

Future<void> _runHandover(
  NetworkSnapshot snapshot, {
  ProtocolType? targetProtocol,
  int? suggestedMtu,
}) async {
  if (sl.isRegistered<ProvidersController>()) {
    unawaited(sl<ProvidersController>().checkAutoUpdatesIfDue());
  }
  if (_lastClearedFingerprint != snapshot.fingerprint) {
    _lastClearedFingerprint = snapshot.fingerprint;
    if (sl.isRegistered<PingService>()) {
      sl<PingService>().clearCache();
    }
    if (sl.isRegistered<SmartNodeScorer>()) {
      sl<SmartNodeScorer>().clearApiCache();
    }
  }
  if (sl.isRegistered<NetworkRoamingController>()) {
    unawaited(sl<NetworkRoamingController>().updateSnapshot(snapshot));
  }

  final service = sl.isRegistered<VpnConnectionService>()
      ? sl<VpnConnectionService>()
      : null;
  if (service == null) return;
  if (sl.isRegistered<FailoverOrchestrator>()) {
    sl<FailoverOrchestrator>().notifyPhysicalPathChanged();
  }

  // Bootstrap-DNS и проверка ограничений идут параллельно с жёстким бюджетом —
  // смена сети не должна ждать последовательно по 6–10 секунд на каждый зонд.
  var matchedHint = ProviderRouting.hintFor(service.routingNode, snapshot);
  // Bootstrap-DNS обновляется фоном для следующих переключений: сам переход сети
  // уже перебиндило ядро (`resetNetwork` / `rebindStaleEndpoints`), и менять ради
  // него конфиг или MTU перезагрузкой туннеля на живом пути нельзя (только если
  // явный хинт провайдера требует сменить протокол канала — решение владельца).
  unawaited(
    ProviderRouting.refreshBootstrapDns(snapshot)
        .timeout(
          FailoverConstants.networkHandoverDnsTimeout,
          onTimeout: () => false,
        )
        .catchError((_) => false),
  );
  final preflightFuture = sl.isRegistered<NetworkRestrictionCoordinator>()
      ? sl<NetworkRestrictionCoordinator>()
          .preflight(cacheKey: snapshot.fingerprint)
          .timeout(
            FailoverConstants.networkHandoverPreflightTimeout,
            onTimeout: () => NetworkRestriction.unknown,
          )
          .catchError((_) => NetworkRestriction.unknown)
      : Future<NetworkRestriction>.value(NetworkRestriction.none);

  final restriction = await preflightFuture;
  if (restriction == NetworkRestriction.dpiFiltering) {
    matchedHint = (matchedHint ?? const NetworkHintRule()).copyWith(
      tlsFragment: true,
      recordFragment: true,
    );
  }

  final effectiveProtocol = matchedHint?.recommendedProtocol ?? targetProtocol;
  final effectiveMtu = NetworkProfile.normalizeMtu(
    matchedHint?.mtu ?? suggestedMtu ?? snapshot.suggestedMtu,
  );
  // На живом туннеле не меняем MTU ради дефолтного значения сети (1500 ↔ 1360)
  // и не перетираем текущий DPI/стелс-хинт таймаутом `unknown`: ядро уже
  // перебиндило сокеты нативно, а смена этих полей в JSON вызывает reloadConfig.
  final isLive = service.currentState.isActive;
  final updateTunMtuNow = !isLive || matchedHint?.mtu != null;
  final updateHintNow = !isLive || restriction != NetworkRestriction.unknown;

  service.updateLatencyInterval(snapshot.suggestedLatencyInterval);
  if (updateTunMtuNow) {
    service.setTunMtu(effectiveMtu);
  }
  if (updateHintNow) {
    service.setNetworkHint(matchedHint);
  }

  final current = service.currentNode;
  final shouldSwitchChannel = effectiveProtocol != null &&
      current != null &&
      effectiveProtocol != current.protocol;

  var switchedViaOrchestrator = false;
  if (shouldSwitchChannel && sl.isRegistered<FailoverOrchestrator>()) {
    await sl<FailoverOrchestrator>().handleNetworkChange(
      preferredProtocol: effectiveProtocol,
    );
    switchedViaOrchestrator = true;
  }

  if (!switchedViaOrchestrator) {
    // Не forceReload: `applyRulesIfChanged` сам сравнит итоговый JSON конфига и
    // не тронет ядро, если ни MTU, ни hint, ни bootstrap-DNS не изменились.
    await service.applySplitRules(forceReload: false);
  }
  if (sl.isRegistered<StrictIsolationCoordinator>() &&
      sl<StrictIsolationCoordinator>().isEnabled) {
    unawaited(sl<StrictIsolationCoordinator>().verifyExitIp());
  }
}
