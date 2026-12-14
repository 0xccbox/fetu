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

import 'package:meta/meta.dart';

import '../../../core/constants/strict_isolation_constants.dart';
import '../../settings/models/dns_settings.dart';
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

  /// Подмена флага Android только для кросс-платформенных тестов правил `package_name`.
  @visibleForTesting
  static bool? isAndroidOverrideForTesting;

  static const String _primaryEvalTimeout = '3s';

  /// Системные правила маршрутизации (инвариант, нельзя менять порядок).
  static const List<Map<String, dynamic>> _baseRouteRules = [
    {'action': 'sniff'},
    {'protocol': 'dns', 'action': 'hijack-dns'},
    {
      'ip_cidr': ['224.0.0.0/4', 'ff00::/8'],
      'action': 'reject',
    },
  ];

  /// Блокировка WebRTC / STUN, чтобы трафик не светил реальный IP мимо прокси.
  static const Map<String, dynamic> _stunRejectRule = {
    'protocol': 'stun',
    'action': 'reject',
  };

  /// Усиленная блокировка стандартных UDP-портов STUN/TURN в строгой изоляции.
  static const List<Map<String, dynamic>> _stunPortRejectRules = [
    {
      'network': 'udp',
      'port': StrictIsolationConstants.stunTurnPorts,
      'action': 'reject',
    },
    {
      'network': 'udp',
      'port_range': StrictIsolationConstants.stunTurnPortRanges,
      'action': 'reject',
    },
  ];

  /// Строит секцию `dns` с основным и резервным резолвером и Split-DNS.
  static Map<String, dynamic> buildDnsConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
  }) {
    final splitDns = routing?.splitDnsEnabled ?? false;
    final mode = routing?.mode ?? RoutingMode.global;
    final allRuleSets = _mergeRuleSets(routing, ruleSets);
    final bypassDomains = _normalizedBypassDomains(routing);
    final servers = _buildDnsServers(routing);
    final hasFallback =
        servers.any((server) => server['tag'] == 'remote-dns-fallback');
    final strategy =
        (routing?.ipv6Enabled ?? false) ? 'prefer_ipv4' : 'ipv4_only';

    if (!splitDns) {
      final dnsRules = <Map<String, dynamic>>[
        if (bypassDomains.isNotEmpty)
          {
            'domain_suffix': bypassDomains,
            'server': 'bootstrap-dns',
          },
      ];
      if (hasFallback) {
        _appendDefaultFallbackTail(dnsRules);
      }
      return {
        'servers': servers,
        if (dnsRules.isNotEmpty) 'rules': dnsRules,
        'final': hasFallback ? 'remote-dns-fallback' : 'remote-dns',
        'strategy': strategy,
      };
    }

    final isSelective = mode == RoutingMode.selective;
    // В selective-режиме трафик по умолчанию direct → локальный DNS,
    // а proxy-правила строго резолвятся через remote-dns (+ резерв) внутри туннеля.
    // В smart/global-режиме по умолчанию remote-dns (+ резерв), а direct-правила → bootstrap-dns.
    final defaultServer = isSelective
        ? 'bootstrap-dns'
        : (hasFallback ? 'remote-dns-fallback' : 'remote-dns');
    final dnsRules = <Map<String, dynamic>>[];
    var evalSeq = 0;

    // В selective-режиме сначала перехватываем заблокированные домены до обращения
    // к локальному DNS, чтобы имена трекеров не утекали к провайдеру (правило 18).
    if (isSelective) {
      final blockDomainRules = [
        ...(routing?.userRules ?? const <SplitRule>[]),
        ...(routing?.packRules ?? const <SplitRule>[]),
        ...splitRules,
      ].where(
        (r) =>
            r.enabled && r.type.isDomainBased && r.action == RuleAction.block,
      );
      for (final rawRule
          in RuleEngine.buildRouteRulesCapped(blockDomainRules.toList())) {
        final matcher = Map<String, dynamic>.from(rawRule)
          ..remove('outbound')
          ..remove('action');
        dnsRules.add({
          ...matcher,
          'action': 'predefined',
          'rcode': 'NXDOMAIN',
        });
      }
    }

    // Сохраняем 3-слойный приоритет и в DNS: пользовательское proxy-исключение
    // поверх direct-пакета обязано резолвиться через remote-dns без утечек.
    final userDomainRules = (routing?.userRules ?? const <SplitRule>[])
        .where(
          (r) =>
              r.enabled && r.type.isDomainBased && r.action != RuleAction.block,
        )
        .toList();
    for (final rule in userDomainRules) {
      final rawList = RuleEngine.buildRouteRulesCapped([rule]);
      if (rawList.isEmpty) continue;
      final matcher = Map<String, dynamic>.from(rawList.first)
        ..remove('outbound')
        ..remove('action');
      if (rule.action == RuleAction.proxy) {
        if (hasFallback) {
          _appendScopedRemoteWithFallback(
            dnsRules,
            matcher,
            'eval_${evalSeq++}',
          );
        } else {
          dnsRules.add({...matcher, 'server': 'remote-dns'});
        }
      } else {
        dnsRules.add({...matcher, 'server': 'bootstrap-dns'});
      }
    }

    if (bypassDomains.isNotEmpty) {
      dnsRules.add({
        'domain_suffix': bypassDomains,
        'server': 'bootstrap-dns',
      });
    }

    final targetAction = isSelective ? RuleAction.proxy : RuleAction.direct;
    final packDomainRules = [
      ...(routing?.packRules ?? const <SplitRule>[]),
      ...splitRules,
    ]
        .where(
          (r) => r.enabled && r.type.isDomainBased && r.action == targetAction,
        )
        .toList();
    for (final rawRule in RuleEngine.buildRouteRulesCapped(packDomainRules)) {
      final matcher = Map<String, dynamic>.from(rawRule)
        ..remove('outbound')
        ..remove('action');
      if (isSelective) {
        if (hasFallback) {
          _appendScopedRemoteWithFallback(
            dnsRules,
            matcher,
            'eval_${evalSeq++}',
          );
        } else {
          dnsRules.add({...matcher, 'server': 'remote-dns'});
        }
      } else {
        dnsRules.add({...matcher, 'server': 'bootstrap-dns'});
      }
    }

    for (final ref in allRuleSets) {
      if (ref.action != targetAction) continue;
      // sing-box 1.14 при использовании evaluate/respond запрещает IP-only rule_set
      // внутри dns.rules (`OptionLegacyDNSAddressFilter`).
      if (_isIpOnlyRuleSet(ref)) continue;
      final matcher = <String, dynamic>{'rule_set': ref.tag};
      if (isSelective) {
        if (hasFallback) {
          _appendScopedRemoteWithFallback(
            dnsRules,
            matcher,
            'eval_${evalSeq++}',
          );
        } else {
          dnsRules.add({...matcher, 'server': 'remote-dns'});
        }
      } else {
        dnsRules.add({...matcher, 'server': 'bootstrap-dns'});
      }
    }

    if (!isSelective && hasFallback) {
      _appendDefaultFallbackTail(dnsRules);
    }

    return {
      'servers': servers,
      if (dnsRules.isNotEmpty) 'rules': dnsRules,
      'final': defaultServer,
      'strategy': strategy,
    };
  }

  static bool _isIpOnlyRuleSet(LocalRuleSetRef ref) {
    if (ref.isIpOnly) return true;
    final lower = ref.tag.toLowerCase();
    return lower.contains('geoip') ||
        lower.contains('cidr') ||
        lower.startsWith('ip-') ||
        lower.startsWith('ip_') ||
        lower.contains('-ip') ||
        lower.contains('_ip');
  }

  /// Собирает серверы DNS без `'detour': 'direct'` (инвариант #8).
  static List<Map<String, dynamic>> _buildDnsServers(RoutingSnapshot? routing) {
    final primary = routing?.primaryDns ?? DnsEndpoint.defaultPrimary;
    final fallbackCandidate = routing?.fallbackDns ??
        (primary.rawAddress == DnsEndpoint.defaultFallback.rawAddress
            ? DnsEndpoint.defaultPrimary
            : DnsEndpoint.defaultFallback);
    final hasDistinctFallback =
        fallbackCandidate.rawAddress != primary.rawAddress;
    final primaryMap = primary.toSingBoxServer(tag: 'remote-dns');
    final fallbackMap = hasDistinctFallback
        ? fallbackCandidate.toSingBoxServer(tag: 'remote-dns-fallback')
        : null;
    final needsTunnelResolver =
        primaryMap['domain_resolver'] == DnsEndpoint.encryptedResolverTag ||
            fallbackMap?['domain_resolver'] == DnsEndpoint.encryptedResolverTag;
    final resolverBase = primary.displayHost.contains('cloudflare')
        ? const DnsEndpoint(
            rawAddress: 'https://dns.quad9.net/dns-query',
            bootstrapIp: '9.9.9.9',
          )
        : DnsEndpoint.defaultPrimary;
    return [
      primaryMap,
      if (fallbackMap != null) fallbackMap,
      if (needsTunnelResolver)
        resolverBase.toSingBoxServer(tag: DnsEndpoint.encryptedResolverTag),
      const {
        'type': 'local',
        'tag': 'bootstrap-dns',
      },
    ];
  }

  /// Переключает несовпавшие запросы с основного DNS на резерв при сбое/таймауте.
  static void _appendDefaultFallbackTail(List<Map<String, dynamic>> rules) {
    rules.add({
      'action': 'evaluate',
      'server': 'remote-dns',
      'tag': 'eval_default',
      'timeout': _primaryEvalTimeout,
    });
    rules.add({
      'match_response': 'eval_default',
      'response_rcode': 'NOERROR',
      'action': 'respond',
    });
    rules.add({
      'match_response': 'eval_default',
      'response_rcode': 'NXDOMAIN',
      'action': 'respond',
    });
  }

  /// Пробует `remote-dns` для конкретного [matcher], а при ошибке уходит на резерв.
  static void _appendScopedRemoteWithFallback(
    List<Map<String, dynamic>> rules,
    Map<String, dynamic> matcher,
    String evalTag,
  ) {
    rules.add({
      ...matcher,
      'action': 'evaluate',
      'server': 'remote-dns',
      'tag': evalTag,
      'timeout': _primaryEvalTimeout,
    });
    rules.add({
      'match_response': evalTag,
      'response_rcode': 'NOERROR',
      'action': 'respond',
    });
    rules.add({
      'match_response': evalTag,
      'response_rcode': 'NXDOMAIN',
      'action': 'respond',
    });
    rules.add({
      ...matcher,
      'action': 'route',
      'server': 'remote-dns-fallback',
    });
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
    final effectiveExtra = (routing?.strictIsolation ?? false)
        ? [
            for (final r in extraInline)
              if (r.action == RuleAction.block) r,
          ]
        : extraInline;

    final bypassDomains = _normalizedBypassDomains(routing);

    final blockStun = routing?.blockStun ?? true;
    final blockStunPorts = routing?.blockStunPorts ?? false;
    final strictIsolation = routing?.strictIsolation ?? false;
    final ipv6Enabled = routing?.ipv6Enabled ?? false;

    final rules = <Map<String, dynamic>>[
      ..._baseRouteRules,
      if (blockStun) _stunRejectRule,
      if (blockStunPorts) ..._stunPortRejectRules,
      if (strictIsolation && !ipv6Enabled)
        const {
          'ip_cidr': ['::/0'],
          'action': 'reject',
        },
      // Слой 1 (высший приоритет): личные правила пользователя.
      ...RuleEngine.buildRouteRulesCapped(userRules),
      // Домены подписки всегда идут напрямую, чтобы обновление не ломалось через туннель.
      if (bypassDomains.isNotEmpty)
        {
          'domain_suffix': bypassDomains,
          'outbound': 'direct',
        },
      // Автозащита локальной сети (роутер, принтеры, умный дом, AirPlay/Cast).
      if (bypassLocal)
        const {'ip_is_private': true, 'outbound': 'direct'}
      else if (strictIsolation)
        const {'ip_is_private': true, 'action': 'reject'},
      // Слой 2: активные пакеты и дополнительные инлайн-правила.
      ...RuleEngine.buildRouteRulesCapped([...packRules, ...effectiveExtra]),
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
      (isAndroidOverrideForTesting ?? Platform.isAndroid)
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
    final strictIsolation = routing?.strictIsolation ?? false;
    final merged = <LocalRuleSetRef>[];
    final seenTags = <String>{};
    for (final ref in [
      if (routing != null) ...routing.ruleSets,
      ...extra,
    ]) {
      if (strictIsolation && ref.action != RuleAction.block) continue;
      if (ref.tag.isEmpty || ref.path.isEmpty) continue;
      if (seenTags.add(ref.tag)) {
        merged.add(ref);
      }
    }
    return merged;
  }

  static List<String> _normalizedBypassDomains(RoutingSnapshot? routing) {
    final raw = <String>[
      ...?routing?.bypassDomains,
      ...?routing?.captiveBypassDomains,
    ];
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
