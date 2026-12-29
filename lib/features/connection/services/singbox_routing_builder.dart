/// Построитель секций `dns` и `route` конфигурации sing-box 1.12+.
///
/// - 3-слойный приоритет: пользователь → сеть → пакеты/.srs → `route.final`;
/// - Split-DNS: `direct` — локальный `bootstrap-dns`, `proxy` — DoH `remote-dns`.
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
import 'singbox_bootstrap_resolver.dart';
import 'singbox_layer_order.dart';

/// Чистый построитель DNS и Route секций sing-box 1.12+.
class SingBoxRoutingBuilder {
  const SingBoxRoutingBuilder._();

  /// Подмена флага Android только для кросс-платформенных тестов правил `package_name`.
  @visibleForTesting
  static bool? isAndroidOverrideForTesting;

  /// Подмена флага desktop только для кросс-платформенных тестов правил процессов.
  @visibleForTesting
  static bool? isDesktopOverrideForTesting;

  static bool get _isAndroid =>
      isAndroidOverrideForTesting ?? Platform.isAndroid;

  static bool get _isDesktop {
    final override = isDesktopOverrideForTesting;
    if (override != null) return override;
    if (isAndroidOverrideForTesting == true) return false;
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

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

  /// Блокировка STUN там, где маршрут по умолчанию уходит мимо VPN.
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
  ///
  /// На Android [RuleType.app] (`package_name`) также учитывается на этапе DNS
  /// (работает для приложений с собственными сокетами; приложения на системном
  /// `netd` на ряде сборок ОС атрибутируются UID 0).
  static Map<String, dynamic> buildDnsConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
  }) {
    final splitDns = routing?.splitDnsEnabled ?? false;
    final strictIsolation = routing?.strictIsolation ?? false;
    final mode = routing?.mode ?? RoutingMode.global;
    final allRuleSets = _mergeRuleSets(routing, ruleSets);
    final bypassDomains = _normalizedBypassDomains(routing);
    final servers = _buildDnsServers(routing);
    final hasFallback =
        servers.any((server) => server['tag'] == 'remote-dns-fallback');
    final strategy =
        (routing?.ipv6Enabled ?? false) ? 'prefer_ipv4' : 'ipv4_only';

    final userRules = _platformSupportedRules(
      routing != null ? routing.userRules : splitRules,
    );
    final packRules = _platformSupportedRules(
      routing != null ? routing.packRules : const <SplitRule>[],
    );
    final extraInline = routing != null && splitRules.isNotEmpty
        ? _dedupeExtraRules(splitRules, userRules, packRules)
        : const <SplitRule>[];
    final effectiveExtra = strictIsolation
        ? [
            for (final r in extraInline)
              if (r.action == RuleAction.block) r,
          ]
        : extraInline;

    final layer2BlockRules = [
      ...packRules,
      ...effectiveExtra,
    ].where((r) => _isDnsCandidate(r) && r.action == RuleAction.block).toList();

    if (!splitDns) {
      final dnsRules = <Map<String, dynamic>>[
        if (bypassDomains.isNotEmpty)
          {'domain_suffix': bypassDomains, 'server': 'bootstrap-dns'},
        for (final rule in userRules)
          if (_isDnsCandidate(rule) && rule.action == RuleAction.block)
            for (final matcher in _dnsMatchers(rule))
              {...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'},
        for (final matcher in _dnsMatchersList(layer2BlockRules))
          {...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'},
        for (final ref in allRuleSets)
          if (ref.action == RuleAction.block && !_isIpOnlyRuleSet(ref))
            {'rule_set': ref.tag, 'action': 'predefined', 'rcode': 'NXDOMAIN'},
      ];
      if (hasFallback) _appendDefaultFallbackTail(dnsRules);
      return {
        'servers': servers,
        if (dnsRules.isNotEmpty) 'rules': dnsRules,
        'final': hasFallback ? 'remote-dns-fallback' : 'remote-dns',
        'strategy': strategy,
      };
    }

    final isSelective = mode == RoutingMode.selective;
    final defaultServer = isSelective
        ? 'bootstrap-dns'
        : (hasFallback ? 'remote-dns-fallback' : 'remote-dns');
    final dnsRules = <Map<String, dynamic>>[];
    var evalSeq = 0;

    void addRoutedMatcher(Map<String, dynamic> matcher, RuleAction action) {
      if (action == RuleAction.block) {
        dnsRules.add({...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'});
      } else if (action == RuleAction.proxy) {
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

    // Домены подписки и captive portal идут напрямую всегда.
    if (bypassDomains.isNotEmpty) {
      dnsRules.add({'domain_suffix': bypassDomains, 'server': 'bootstrap-dns'});
    }

    // Слой 1 (высший приоритет): пользовательские правила идут до любых пакетов.
    for (final rule in userRules) {
      if (!_isDnsCandidate(rule)) continue;
      for (final matcher in _dnsMatchers(rule)) {
        addRoutedMatcher(matcher, rule.action);
      }
    }

    // Слой 2: блокировки (реклама/трекеры) обязаны гаситься NXDOMAIN до direct-баз.
    for (final matcher in _dnsMatchersList(layer2BlockRules)) {
      addRoutedMatcher(matcher, RuleAction.block);
    }
    for (final ref in allRuleSets) {
      if (ref.action == RuleAction.block && !_isIpOnlyRuleSet(ref)) {
        addRoutedMatcher({'rule_set': ref.tag}, RuleAction.block);
      }
    }

    final targetAction = isSelective ? RuleAction.proxy : RuleAction.direct;
    final layer2TargetRules = [
      ...packRules,
      ...effectiveExtra,
    ].where((r) => _isDnsCandidate(r) && r.action == targetAction).toList();
    for (final matcher in _dnsMatchersList(layer2TargetRules)) {
      addRoutedMatcher(matcher, targetAction);
    }
    for (final ref in allRuleSets) {
      if (ref.action != targetAction || _isIpOnlyRuleSet(ref)) continue;
      addRoutedMatcher({'rule_set': ref.tag}, targetAction);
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

  static bool _isDnsCandidate(SplitRule r) =>
      r.enabled &&
      (r.type.isDomainBased ||
          r.type == RuleType.app ||
          r.type == RuleType.process);

  static Iterable<Map<String, dynamic>> _dnsMatchers(SplitRule rule) =>
      _dnsMatchersList([rule]);

  static List<Map<String, dynamic>> _dnsMatchersList(List<SplitRule> rules) => [
        for (final rawRule in RuleEngine.buildRouteRulesCapped(rules))
          Map<String, dynamic>.from(rawRule)
            ..remove('outbound')
            ..remove('action'),
      ];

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
    final hasDistinctFallback = fallbackCandidate != primary;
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
      if (SingBoxBootstrapResolver.buildServer(routing)
          case final bootstrapDoh?)
        bootstrapDoh,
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
    List<Map<String, dynamic>> moduleBypassRules = const [],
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
    // STUN отсекаем только в selective и строгой изоляции: в global/smart
    // он идёт через туннель и нужен звонкам Telegram (tgcalls v2).
    final rejectStun =
        blockStun && (strictIsolation || mode == RoutingMode.selective);
    // Слой 2: инлайн-правила и .srs сортируются вместе block → proxy → direct.
    final layer2Inline = SingBoxLayerOrder.byAction(
      [...packRules, ...effectiveExtra],
      (rule) => rule.action,
    );
    final layer2InlineJson = RuleEngine.buildRouteRulesCapped(layer2Inline);
    final orderedRefs = SingBoxLayerOrder.byAction(
      allRuleSets,
      (ref) => ref.action,
    );
    final layer2Rules = <Map<String, dynamic>>[];
    for (final rank in const [0, 1, 2]) {
      layer2Rules.addAll(
        layer2InlineJson
            .where((rule) => SingBoxLayerOrder.jsonRuleRank(rule) == rank),
      );
      for (final ref in orderedRefs) {
        if (SingBoxLayerOrder.actionRank(ref.action) != rank) continue;
        layer2Rules.add({
          'rule_set': ref.tag,
          if (ref.action == RuleAction.block)
            'action': 'reject'
          else
            'outbound': ref.action.outboundTag,
        });
      }
    }
    final rules = <Map<String, dynamic>>[
      // Sniff → bypass модулей → hijack-dns/multicast: DNS StormDNS идёт напрямую.
      _baseRouteRules.first,
      ...moduleBypassRules,
      ..._baseRouteRules.skip(1),
      if (rejectStun) _stunRejectRule,
      if (blockStunPorts) ..._stunPortRejectRules,
      if (strictIsolation && !ipv6Enabled)
        const {
          'ip_cidr': ['::/0'],
          'action': 'reject',
        },
      // Домены подписки идут напрямую, чтобы обновление не ломалось через туннель.
      if (bypassDomains.isNotEmpty)
        {'domain_suffix': bypassDomains, 'outbound': 'direct'},
      if (!bypassLocal &&
          (strictIsolation || (routing?.blockLocalNetwork ?? false)))
        const {'ip_is_private': true, 'action': 'reject'},
      // Слой 1 (высший приоритет): личные правила пользователя.
      ...RuleEngine.buildRouteRulesCapped(userRules),
      if (bypassLocal) const {'ip_is_private': true, 'outbound': 'direct'},
      ...layer2Rules,
    ];
    return {
      'rules': rules,
      if (orderedRefs.isNotEmpty)
        'rule_set': [
          for (final ref in orderedRefs)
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
      'default_domain_resolver': SingBoxBootstrapResolver.resolverTag(routing),
    };
  }

  static List<SplitRule> _platformSupportedRules(List<SplitRule> rules) {
    final android = _isAndroid;
    final desktop = _isDesktop;
    return [
      for (final rule in rules)
        if (rule.type == RuleType.app
            ? android
            : rule.type == RuleType.process
                ? desktop
                : true)
          rule,
    ];
  }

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
