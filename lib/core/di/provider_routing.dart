/// Связка провайдеров подписок с маршрутизацией (DI-уровень).
///
/// Выбирает провайдера, чьи списки действуют для подключённого сервера, и
/// переносит его пакеты/`.srs` в [SplitTunnelController] перед сборкой
/// конфига туннеля и для показа в UI.
library;

import 'dart:async';

import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/settings/services/dns_resolution_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_routing.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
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

  /// Домены Captive Portal для временного прямого обхода (если портал обнаружен).
  static List<String> Function()? captiveBypassDomainsProvider;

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

  /// Синхронизирует активный туннель с обновлённой подпиской [active].
  ///
  /// Если активный узел и маршрутизация не изменились — ядро не перезапускается.
  /// Если узел удалён из подписки — сессия сохраняется без разрыва.
  static void syncSubscriptionWithTunnel(SubscriptionController? active) {
    if (!_sl.isRegistered<VpnConnectionService>()) return;
    final service = _sl<VpnConnectionService>();
    final running = service.currentNode;
    final subscription = active?.subscription;
    if (service.currentState != ConnectionState.connected ||
        running == null ||
        subscription == null) {
      unawaited(service.applySplitRules());
      if (_sl.isRegistered<StrictIsolationCoordinator>()) {
        _sl<StrictIsolationCoordinator>().onSubscriptionUpdated();
      }
      return;
    }

    final refreshed = _findUniqueNodeById(subscription.nodes, running.id);
    if (refreshed == null) {
      unawaited(service.applySplitRules());
      _notifyStrictCoordinator();
      return;
    }
    final candidates = refreshed.toProtocolCandidates(
      preferred: running.protocol,
    );
    if (candidates.isEmpty) {
      unawaited(service.applySplitRules());
      _notifyStrictCoordinator();
      return;
    }
    final relays = subscription.resolveRelayCandidates(refreshed);
    unawaited(
      service
          .syncSubscriptionUpdate(
            updatedNode: candidates.first,
            updatedCandidates: candidates,
            updatedRelays: relays,
          )
          .whenComplete(_notifyStrictCoordinator),
    );
  }

  static void _notifyStrictCoordinator() {
    if (_sl.isRegistered<StrictIsolationCoordinator>()) {
      _sl<StrictIsolationCoordinator>().onSubscriptionUpdated();
    }
  }

  static SubscriptionNode? _findUniqueNodeById(
    List<SubscriptionNode> nodes,
    String id,
  ) {
    SubscriptionNode? match;
    for (final node in nodes) {
      if (node.id != id) continue;
      if (match != null) return null;
      match = node;
    }
    return match;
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
    final settings = _sl.isRegistered<SettingsController>()
        ? _sl<SettingsController>()
        : null;
    final dnsSettings = settings?.dnsSettings ?? const DnsSettings();
    final ipv6Enabled = settings?.ipv6Enabled ?? false;
    final strictSettings =
        settings?.strictIsolationSettings ?? const StrictIsolationSettings();
    final resolvedDns = DnsResolutionService.resolve(
      settings: dnsSettings,
      subscriptionDns: active?.subscription?.dns,
    );
    final baseSnapshot = split.buildRoutingSnapshot(
      fallbackRuleSets: active?.activeRuleSets ?? const <LocalRuleSetRef>[],
      bypassDomains: allSubscriptionHosts(),
      captiveBypassDomains:
          captiveBypassDomainsProvider?.call() ?? const <String>[],
      primaryDns: resolvedDns.primary,
      fallbackDns: resolvedDns.fallback,
      ipv6Enabled: ipv6Enabled,
    );
    return IsolationPolicyResolver.apply(baseSnapshot, strictSettings);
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
