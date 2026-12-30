/// Связка провайдеров подписок с маршрутизацией (DI-уровень).
///
/// Выбирает провайдера, чьи списки действуют (вручную закреплённого
/// пользователем или автоматически по подключённому серверу), и переносит
/// профили провайдеров + `.srs` в [SplitTunnelController].
library;

import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/pinned_exit_resolver.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/models/pinned_exit.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/bootstrap_dns_selector.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/servers/models/network_snapshot.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/models/strict_isolation_settings.dart';
import 'package:fetu/features/settings/services/dns_resolution_service.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/provider_routing_profile.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/routing_snapshot.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/isolation_policy_resolver.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_routing.dart';
import 'package:fetu/features/subscription/models/subscription_network_hints.dart';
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

  /// Один цикл ожидания failover перед обновлением его кандидатов.
  static Future<void>? _failoverRefresh;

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

  /// Провайдер-владелец узла [node] (без учёта ручного закрепления маршрутов).
  static SubscriptionController? ownerOf(ServerNode? node) =>
      const RoutingProviderResolver(providers: allProviders).ownerOfNode(node);

  /// Провайдер, правила которого действуют для [node].
  ///
  /// Если пользователь вручную закрепил провайдера в [SplitTunnelController]
  /// и подписка действительна — используется он; иначе владелец узла,
  /// последний активный или основной.
  static SubscriptionController? resolve(ServerNode? node) {
    final manualId = _sl.isRegistered<SplitTunnelController>()
        ? _sl<SplitTunnelController>().selectedProviderId
        : null;
    if (manualId != null) {
      for (final provider in allProviders()) {
        if (provider.storageKey == manualId &&
            provider.subscription != null &&
            !provider.isExpired) {
          _lastOwner = provider;
          return provider;
        }
      }
    }
    const resolver = RoutingProviderResolver(providers: allProviders);
    final active = resolver.active(node, fallback: _lastOwner);
    _lastOwner = active;
    return active;
  }

  /// Подбирает достижимый шифрованный bootstrap-DNS для текущей сети.
  ///
  /// Возвращает `true`, если выбранный резолвер изменился и запущенный
  /// конфиг нужно перезагрузить.
  static Future<bool> refreshBootstrapDns(NetworkSnapshot? snapshot) async {
    if (!_sl.isRegistered<VpnConnectionService>()) return false;
    final active = resolve(_sl<VpnConnectionService>().routingNode);
    final settings = _sl.isRegistered<SettingsController>()
        ? _sl<SettingsController>()
        : null;
    final resolved = DnsResolutionService.resolve(
      settings: settings?.dnsSettings ?? const DnsSettings(),
      subscriptionDns: active?.subscription?.dns,
    );
    final selector = BootstrapDnsSelector.instance;
    final before = selector.selected;
    final after = await selector.refresh(
      [
        resolved.primary,
        resolved.fallback,
        DnsEndpoint.defaultPrimary,
        DnsEndpoint.defaultFallback,
      ],
      cacheKey: snapshot?.fingerprint ?? 'default',
    );
    return before?.rawAddress != after?.rawAddress ||
        before?.bootstrapIp != after?.bootstrapIp;
  }

  /// Подсказка сети активного провайдера для [node] и текущей сети.
  static NetworkHintRule? hintFor(ServerNode? node, NetworkSnapshot snapshot) {
    final active = resolve(node);
    final subscription = active?.subscription ??
        (_sl.isRegistered<SubscriptionController>()
            ? _sl<SubscriptionController>().subscription
            : null);
    return subscription?.networkHints?.findBestHint(snapshot);
  }

  /// Перезагружает конфиг туннеля (Zero-Drop), если [provider] сейчас активен.
  static void reloadIfActive(SubscriptionController? provider) {
    if (provider == null) return;
    final service = _sl<VpnConnectionService>();
    final active = resolve(service.routingNode);
    if (identical(active, provider)) unawaited(service.applySplitRules());
  }

  /// Синхронизирует активный туннель с обновлённой подпиской владельца узла.
  ///
  /// Узел и реле обновляются строго из подписки **владельца** запущенного
  /// сервера ([ownerOf]), чтобы ручной выбор маршрутов другого провайдера
  /// никогда не подменял сам VPN-сервер.
  static void syncSubscriptionWithTunnel(SubscriptionController? nodeOwner) {
    if (!_sl.isRegistered<VpnConnectionService>()) return;
    final service = _sl<VpnConnectionService>();
    final running = service.currentNode;
    final subscription = nodeOwner?.subscription;
    if (service.currentState != ConnectionState.connected ||
        running == null ||
        subscription == null) {
      unawaited(service.applySplitRules());
      _notifyStrictCoordinator();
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
      preferredChannelKey: running.effectiveChannelKey,
      preferredEntryId: running.entryId,
    );
    if (candidates.isEmpty) {
      unawaited(service.applySplitRules());
      _notifyStrictCoordinator();
      return;
    }
    final currentRelay = service.currentRelayNode;
    final relays = [
      for (final relay in subscription.resolveRelayCandidates(refreshed))
        if (relay.isAutoSelectable ||
            (currentRelay != null &&
                !currentRelay.isAutoSelectable &&
                relay.id == currentRelay.id))
          relay,
    ];
    unawaited(
      service
          .syncSubscriptionUpdate(
        updatedNode: candidates.first,
        updatedCandidates: candidates,
        updatedRelays: relays,
      )
          .whenComplete(() {
        _notifyStrictCoordinator();
        _refreshFailoverFromService();
      }),
    );
  }

  /// После обновления подписки у orchestrator могли остаться старые двери.
  ///
  /// Не перезапускает монитор (иначе сбросилась бы пауза сети и мог бы
  /// продолжиться старый failover) — ждёт его завершения и обновляет сессию.
  static void _refreshFailoverFromService() {
    if (_failoverRefresh != null) return;
    final refresh = _refreshFailoverWhenIdle();
    _failoverRefresh = refresh;
    unawaited(
      refresh.whenComplete(() {
        if (identical(_failoverRefresh, refresh)) _failoverRefresh = null;
      }),
    );
  }

  static Future<void> _refreshFailoverWhenIdle() async {
    while (true) {
      if (!_sl.isRegistered<FailoverOrchestrator>() ||
          !_sl.isRegistered<VpnConnectionService>()) {
        return;
      }
      final failover = _sl<FailoverOrchestrator>();
      if (failover.isFailoverInProgress) {
        await Future<void>.delayed(FailoverConstants.failoverIdlePollInterval);
        continue;
      }
      final service = _sl<VpnConnectionService>();
      final node = service.currentNode;
      if (service.currentState != ConnectionState.connected || node == null) {
        return;
      }
      if (failover.refreshSessionIfIdle(
        node: node,
        availableProtocols: service.availableProtocols,
        availableCandidates: service.availableChannels,
      )) {
        return;
      }
    }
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

  /// Собирает снимок маршрутизации для активного провайдера.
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
    final pinnedExits = _resolvePinnedExits(split.rules);
    return IsolationPolicyResolver.apply(
      baseSnapshot.copyWith(
        bootstrapDns: BootstrapDnsSelector.instance.selected,
        pinnedExits: pinnedExits,
      ),
      strictSettings,
    );
  }

  /// Разрешает закреплённые выходы из правил в узлы текущих подписок.
  static List<PinnedExit> _resolvePinnedExits(List<SplitRule> rules) {
    final ids = PinnedExitResolver.pinnedIdsFromRules(rules).toList();
    if (ids.isEmpty) return const <PinnedExit>[];
    try {
      return PinnedExitResolver.fromGetIt(_sl).resolveExits(ids);
    } on Object {
      return const <PinnedExit>[];
    }
  }

  /// Загружает в [splitTunnelController] профили всех провайдеров,
  /// списки и `.srs` активного провайдера для UI и сборки конфига.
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

    final all = allProviders();
    final connectedOwner = ownerOf(lastNode);
    final profiles = <ProviderRoutingProfile>[];
    for (var i = 0; i < all.length; i++) {
      final item = all[i];
      final sub = item.subscription;
      if (sub == null || item.isExpired) continue;
      final label = _displayNameOf(item, i) ?? '';
      profiles.add(
        ProviderRoutingProfile(
          id: item.storageKey,
          name: label,
          packs: item.routingPacks,
          statuses: item.ruleSetStatuses,
          isPrimary: i == 0,
          isConnectedOwner: identical(item, connectedOwner),
          isActiveForRouting: identical(item, provider),
        ),
      );
    }

    splitTunnelController.syncProviderState(
      providerPacks: provider?.routingPacks ?? const <RoutingPack>[],
      providerName: _displayNameOf(provider, 0),
      ruleSetRefs: refs,
      statuses: provider?.ruleSetStatuses ?? const <String, PackSyncStatus>{},
      providerProfiles: profiles,
      activeProviderId: provider?.storageKey,
      connectedProviderId: connectedOwner?.storageKey,
      suggestedMode: splitBlock?.defaultMode,
      suggestedRegion: splitBlock?.regionCode,
      suggestedBypassLocal: splitBlock?.bypassLocalNetwork,
      suggestedSplitDns: splitBlock?.splitDnsEnabled,
    );
  }

  static String? _displayNameOf(
    SubscriptionController? controller,
    int index,
  ) {
    final sub = controller?.subscription;
    if (sub == null) return null;
    final brand = sub.branding?.appName?.trim();
    if (brand != null && brand.isNotEmpty) return brand;
    final title = sub.name.trim();
    if (title.isNotEmpty && title.toLowerCase() != 'fetu subscription') {
      return title;
    }
    final hosts = controller?.subscriptionHosts ?? const <String>[];
    if (hosts.isNotEmpty) return hosts.first;
    return index == 0 ? null : '#${index + 1}';
  }
}
