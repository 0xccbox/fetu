/// Связка провайдеров подписок с маршрутизацией (DI-уровень).
///
/// Выбирает провайдера, чьи списки действуют для подключённого сервера, и
/// переносит его пакеты/`.srs` в [SplitTunnelController] перед сборкой
/// конфига туннеля и для показа в UI.
library;

import 'dart:async';

import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_routing.dart';
import 'package:fetu/features/subscription/services/routing_provider_resolver.dart';
import 'package:get_it/get_it.dart';

final GetIt _sl = GetIt.instance;

/// Состояние и операции маршрутизации «по провайдеру».
abstract final class ProviderRouting {
  /// Провайдер, который был активен для маршрутизации в прошлый раз.
  static SubscriptionController? _lastOwner;

  /// Последний известный узел подключения (для пересчёта списков в UI).
  static ServerNode? lastNode;

  /// Хук синхронизации списков в UI; задаётся при сборке DI.
  static void Function(ServerNode? node)? uiSync;

  /// Все провайдеры: основной первым.
  static List<SubscriptionController> allProviders() {
    if (_sl.isRegistered<ProvidersController>()) {
      return _sl<ProvidersController>().all;
    }
    return _sl.isRegistered<SubscriptionController>()
        ? [_sl<SubscriptionController>()]
        : const <SubscriptionController>[];
  }

  /// Провайдер, правила которого действуют для [node].
  ///
  /// Владелец узла; без узла (отключено) — последний активный, иначе основной.
  static SubscriptionController? resolve(ServerNode? node) {
    const resolver = RoutingProviderResolver(providers: allProviders);
    final active = resolver.active(node, fallback: _lastOwner);
    _lastOwner = active;
    return active;
  }

  /// Перезагружает конфиг туннеля (Zero-Drop), если [provider] сейчас активен.
  static void reloadIfActive(SubscriptionController? provider) {
    if (provider == null) return;
    final service = _sl<VpnConnectionService>();
    final active = resolve(service.routingNode);
    if (identical(active, provider)) unawaited(service.applySplitRules());
  }

  /// Домены подписок всех провайдеров: прямой обход, чтобы обновление
  /// подписки работало при включённом VPN.
  static List<String> allSubscriptionHosts() {
    final seen = <String>{};
    return [
      for (final provider in allProviders())
        for (final host in provider.subscriptionHosts)
          if (seen.add(host)) host,
    ];
  }

  /// Собирает снимок маршрутизации для провайдера подключаемого узла.
  ///
  /// Перед сборкой списки провайдера загружаются в контроллер, чтобы активные
  /// пакеты и `.srs` относились именно к нему (Zero-Drop при смене сервера).
  static RoutingSnapshot snapshotForActiveProvider() {
    final active = resolve(_sl<VpnConnectionService>().routingNode);
    final split = _sl<SplitTunnelController>();
    syncPacks(active, split);
    return split.buildRoutingSnapshot(
      fallbackRuleSets: active?.activeRuleSets ?? const <LocalRuleSetRef>[],
      bypassDomains: allSubscriptionHosts(),
    );
  }

  /// Загружает в [splitTunnelController] списки, `.srs` и подсказки провайдера
  /// [provider] (null — очищает), чтобы UI и сборка конфига видели его правила.
  static void syncPacks(
    SubscriptionController? provider,
    SplitTunnelController splitTunnelController,
  ) {
    final subscription = provider?.subscription;
    final splitBlock = subscription?.splitTunnel;
    final refs = <String, LocalRuleSetRef>{
      for (final ref in provider?.activeRuleSets ?? const <LocalRuleSetRef>[])
        'provider:${ref.tag}': ref,
    };
    splitTunnelController.syncProviderState(
      providerPacks: provider?.routingPacks ?? const <RoutingPack>[],
      providerName: subscription?.branding?.appName ?? subscription?.name,
      ruleSetRefs: refs,
      statuses: provider?.ruleSetStatuses ?? const <String, PackSyncStatus>{},
      suggestedMode: splitBlock?.defaultMode,
      suggestedRegion: splitBlock?.regionCode,
      suggestedBypassLocal: splitBlock?.bypassLocalNetwork,
      suggestedSplitDns: splitBlock?.splitDnsEnabled,
    );
  }
}
