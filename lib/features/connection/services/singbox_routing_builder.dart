/// Построитель секций `dns` и `route` конфигурации sing-box 1.12+.
///
/// Реализует:
/// - 3-слойный приоритет маршрутизации (Слой 1: пользователь → локальная сеть →
///   Слой 2: пакеты и `.srs` rule_set → Слой 3: `route.final` по [RoutingMode]);
/// - Умный Split-DNS: `direct`-домены/наборы резолвятся через локальный
///   `bootstrap-dns`, `proxy`-домены — через защищённый DoH `remote-dns`
///   внутри туннеля (инвариант #8: без `'detour': 'direct'`).
library;

import 'dart:io' show Platform;

import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/rule_type.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../../split_tunnel/services/domain_matcher.dart';
import '../../split_tunnel/services/rule_engine.dart';
import '../models/local_rule_set_ref.dart';

/// Чистый построитель DNS и Route секций sing-box 1.12+.
class SingBoxRoutingBuilder {
  const SingBoxRoutingBuilder._();

  /// Базовые серверы DNS (инвариант #8: без `'detour': 'direct'`).
  static const List<Map<String, dynamic>> _dnsServers = [
    {
      'type': 'https',
      'tag': 'remote-dns',
      'server': '1.1.1.1',
      'detour': 'proxy',
    },
    {
      'type': 'local',
      'tag': 'bootstrap-dns',
    },
  ];

  /// Системные правила маршрутизации (инвариант, нельзя менять порядок).
  static const List<Map<String, dynamic>> _baseRouteRules = [
    {'action': 'sniff'},
    {'protocol': 'dns', 'action': 'hijack-dns'},
    {
      'ip_cidr': ['224.0.0.0/4', 'ff00::/8'],
      'action': 'reject',
    },
  ];

  /// Строит секцию `dns` с поддержкой Split-DNS.
  static Map<String, dynamic> buildDnsConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
  }) {
    final splitDns = routing?.splitDnsEnabled ?? false;
    final mode = routing?.mode ?? RoutingMode.global;
    final allRuleSets = _mergeRuleSets(routing, ruleSets);
    final bypassDomains = _normalizedBypassDomains(routing);

    if (!splitDns) {
      return {
        'servers': _dnsServers,
        if (bypassDomains.isNotEmpty)
          'rules': [
            {
              'domain_suffix': bypassDomains,
              'server': 'bootstrap-dns',
            },
          ],
        'final': 'remote-dns',
        'strategy': 'ipv4_only',
      };
    }

    final isSelective = mode == RoutingMode.selective;
    // В selective-режиме трафик по умолчанию direct → локальный DNS,
    // а proxy-правила строго резолвятся через remote-dns внутри туннеля.
    // В smart/global-режиме по умолчанию remote-dns, а direct-правила → bootstrap-dns.
    final defaultServer = isSelective ? 'bootstrap-dns' : 'remote-dns';
    final dnsRules = <Map<String, dynamic>>[];

    // Сохраняем 3-слойный приоритет и в DNS: пользовательское proxy-исключение
    // поверх direct-пакета обязано резолвиться через remote-dns без утечек.
    final userDomainRules = (routing?.userRules ?? const <SplitRule>[])
        .where(
          (r) =>
              r.enabled && r.type.isDomainBased && r.action != RuleAction.block,
        )
        .toList();
    for (final rule in userDomainRules) {
      final server =
          rule.action == RuleAction.proxy ? 'remote-dns' : 'bootstrap-dns';
      final rawList = RuleEngine.buildRouteRules([rule]);
      if (rawList.isEmpty) continue;
      final dnsRule = Map<String, dynamic>.from(rawList.first)
        ..remove('outbound')
        ..remove('action');
      dnsRule['server'] = server;
      dnsRules.add(dnsRule);
    }

    if (bypassDomains.isNotEmpty) {
      dnsRules.add({
        'domain_suffix': bypassDomains,
        'server': 'bootstrap-dns',
      });
    }

    final targetAction = isSelective ? RuleAction.proxy : RuleAction.direct;
    final targetServer = isSelective ? 'remote-dns' : 'bootstrap-dns';
    final packDomainRules = [
      ...(routing?.packRules ?? const <SplitRule>[]),
      ...splitRules,
    ]
        .where(
          (r) => r.enabled && r.type.isDomainBased && r.action == targetAction,
        )
        .toList();
    for (final rawRule in RuleEngine.buildRouteRules(packDomainRules)) {
      final dnsRule = Map<String, dynamic>.from(rawRule)
        ..remove('outbound')
        ..remove('action');
      dnsRule['server'] = targetServer;
      dnsRules.add(dnsRule);
    }

    for (final ref in allRuleSets) {
      if (ref.action != targetAction) continue;
      dnsRules.add({
        'rule_set': ref.tag,
        'server': targetServer,
      });
    }

    return {
      'servers': _dnsServers,
      if (dnsRules.isNotEmpty) 'rules': dnsRules,
      'final': defaultServer,
      'strategy': 'ipv4_only',
    };
  }

  /// Строит секцию `route` с 3-слойным приоритетом и `.srs` rule_set.
  static Map<String, dynamic> buildRouteConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
  }) {
    final mode = routing?.mode ?? RoutingMode.global;
    final bypassLocal = routing?.bypassLocalNetwork ?? false;
    final userRules = _platformSupportedRules(
      routing != null ? routing.userRules : splitRules,
    );
    final packRules = _platformSupportedRules(
      routing != null ? routing.packRules : const <SplitRule>[],
    );
    final allRuleSets = _mergeRuleSets(routing, ruleSets);

    // Если переданы и routing, и дополнительные splitRules — дописываем без дублей.
    final extraInline = routing != null && splitRules.isNotEmpty
        ? _dedupeExtraRules(splitRules, userRules, packRules)
        : const <SplitRule>[];

    final bypassDomains = _normalizedBypassDomains(routing);

    final rules = <Map<String, dynamic>>[
      ..._baseRouteRules,
      // Слой 1 (высший приоритет): личные правила пользователя.
      ...RuleEngine.buildRouteRules(userRules),
      // Домены подписки всегда идут напрямую, чтобы обновление не ломалось через туннель.
      if (bypassDomains.isNotEmpty)
        {
          'domain_suffix': bypassDomains,
          'outbound': 'direct',
        },
      // Автозащита локальной сети (роутер, принтеры, умный дом, AirPlay/Cast).
      if (bypassLocal) const {'ip_is_private': true, 'outbound': 'direct'},
      // Слой 2: активные пакеты и дополнительные инлайн-правила.
      ...RuleEngine.buildRouteRules([...packRules, ...extraInline]),
      // Слой 2 (бинарный): локальные `.srs`-наборы.
      for (final ref in allRuleSets)
        {
          'rule_set': ref.tag,
          if (ref.action == RuleAction.block)
            'action': 'reject'
          else
            'outbound': ref.action.outboundTag,
        },
    ];

    return {
      'rules': rules,
      if (allRuleSets.isNotEmpty)
        'rule_set': [
          for (final ref in allRuleSets)
            {
              'type': 'local',
              'tag': ref.tag,
              'format': 'binary',
              'path': ref.path,
            },
        ],
      // Слой 3: действие по умолчанию зависит от выбранного RoutingMode.
      'final': mode.finalOutboundTag,
      'auto_detect_interface': true,
      'default_domain_resolver': 'bootstrap-dns',
    };
  }

  static List<SplitRule> _platformSupportedRules(List<SplitRule> rules) =>
      Platform.isAndroid
          ? rules
          : rules.where((rule) => rule.type != RuleType.app).toList();

  static List<SplitRule> _dedupeExtraRules(
    List<SplitRule> extra,
    List<SplitRule> userRules,
    List<SplitRule> packRules,
  ) {
    final seen = {
      for (final r in userRules) r.id,
      for (final r in packRules) r.id,
    };
    return _platformSupportedRules([
      for (final r in extra)
        if (seen.add(r.id)) r,
    ]);
  }

  static List<LocalRuleSetRef> _mergeRuleSets(
    RoutingSnapshot? routing,
    List<LocalRuleSetRef> extra,
  ) {
    final merged = <LocalRuleSetRef>[];
    final seenTags = <String>{};
    for (final ref in [
      if (routing != null) ...routing.ruleSets,
      ...extra,
    ]) {
      if (ref.tag.isEmpty || ref.path.isEmpty) continue;
      if (seenTags.add(ref.tag)) {
        merged.add(ref);
      }
    }
    return merged;
  }

  static List<String> _normalizedBypassDomains(RoutingSnapshot? routing) {
    final raw = routing?.bypassDomains ?? const <String>[];
    if (raw.isEmpty) return const <String>[];
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      final normalized = DomainMatcher.normalize(item);
      if (normalized.isNotEmpty && seen.add(normalized)) {
        result.add(normalized);
      }
    }
    return result;
  }
}
