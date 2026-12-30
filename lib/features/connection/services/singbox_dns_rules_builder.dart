/// Построитель DNS-секции sing-box 1.12+ с поддержкой Split-DNS и
/// закреплённых выходов (`PinnedExit`).
library;

import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/rule_type.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../../split_tunnel/services/rule_engine.dart';
import '../models/local_rule_set_ref.dart';
import '../models/pinned_exit.dart';
import 'singbox_dns_servers_builder.dart';
import 'singbox_routing_rules.dart';

/// Чистый построитель DNS-секции: основной/резервный резолверы и Split-DNS.
class SingBoxDnsRulesBuilder {
  const SingBoxDnsRulesBuilder._();

  static const String _primaryEvalTimeout = '3s';

  /// Строит секцию `dns` с основным и резервным резолвером и Split-DNS.
  static Map<String, dynamic> buildDnsConfig({
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    List<PinnedExit> pinnedExits = const <PinnedExit>[],
    String? mainNodeId,
    required bool android,
    required bool desktop,
  }) {
    final splitDns = routing?.splitDnsEnabled ?? false;
    final strictIsolation = routing?.strictIsolation ?? false;
    final mode = routing?.mode ?? RoutingMode.global;
    final allRuleSets = SingBoxRoutingRules.mergeRuleSets(routing, ruleSets);
    final bypassDomains = RuleEngine.normalizedBypassDomains(routing);
    final usableExits = strictIsolation
        ? const <PinnedExit>[]
        : PinnedExit.supported(pinnedExits);
    final exitTags = PinnedExit.tags(
      mainNodeId: strictIsolation ? null : mainNodeId,
      exits: usableExits,
    );
    final servers = SingBoxDnsServersBuilder.build(
      routing,
      pinnedExits: usableExits,
    );
    // DNS-сервер для закреплённого выхода добавляется только тогда, когда
    // его адрес не требует резолва через основной `proxy`.
    final exitDnsTags = {
      for (final exit in usableExits)
        if (servers.any((server) => server['tag'] == exit.dnsTag))
          exit.serverId: exit.dnsTag,
    };
    final hasFallback =
        servers.any((server) => server['tag'] == 'remote-dns-fallback');
    final strategy =
        (routing?.ipv6Enabled ?? false) ? 'prefer_ipv4' : 'ipv4_only';

    final userRules = SingBoxRoutingRules.effectiveRules(
      SingBoxRoutingRules.platformSupportedRules(
        routing != null ? routing.userRules : splitRules,
        android: android,
        desktop: desktop,
      ),
      strictIsolation: strictIsolation,
    );
    final packRules = SingBoxRoutingRules.platformSupportedRules(
      routing != null ? routing.packRules : const <SplitRule>[],
      android: android,
      desktop: desktop,
    );
    final effectiveExtra = SingBoxRoutingRules.extraUserRules(
      routing: routing,
      splitRules: splitRules,
      userRules: userRules,
      packRules: packRules,
      strictIsolation: strictIsolation,
      android: android,
      desktop: desktop,
    );
    final layer2BlockRules = [
      ...packRules,
      ...effectiveExtra,
    ].where((r) => _isDnsCandidate(r) && r.action == RuleAction.block).toList();

    Map<String, dynamic> pinnedDnsRule(
      Map<String, dynamic> matcher,
      SplitRule rule,
    ) {
      final tag = exitTags[rule.exitServerId?.trim() ?? ''];
      if (tag == 'proxy') {
        return {...matcher, 'server': 'remote-dns'};
      }
      final dnsTag = exitDnsTags[rule.exitServerId?.trim() ?? ''];
      if (tag != null && dnsTag != null) {
        return {...matcher, 'server': dnsTag};
      }
      // Выход недоступен: имя не разрешается и не уходит в основной DNS.
      return {...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'};
    }

    if (!splitDns) {
      final dnsRules = <Map<String, dynamic>>[
        if (bypassDomains.isNotEmpty)
          {'domain_suffix': bypassDomains, 'server': 'bootstrap-dns'},
        for (final rule in userRules)
          if (_isDnsCandidate(rule) && rule.action == RuleAction.block)
            for (final matcher in _dnsMatchers(rule))
              {...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'},
        for (final rule in userRules)
          if (_isDnsCandidate(rule) && rule.action == RuleAction.server)
            for (final matcher in _dnsMatchers(rule))
              pinnedDnsRule(matcher, rule),
        for (final matcher in _dnsMatchersList(layer2BlockRules))
          {...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'},
        for (final ref in allRuleSets)
          if (ref.action == RuleAction.block &&
              !SingBoxRoutingRules.isIpOnlyRuleSet(ref))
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

    void addRoutedMatcher(
      Map<String, dynamic> matcher,
      RuleAction action, {
      SplitRule? rule,
    }) {
      if (action == RuleAction.block) {
        dnsRules.add({...matcher, 'action': 'predefined', 'rcode': 'NXDOMAIN'});
      } else if (action == RuleAction.server && rule != null) {
        final pinned = pinnedDnsRule(matcher, rule);
        if (pinned['action'] == 'predefined') {
          dnsRules.add(pinned);
        } else if (pinned['server'] == 'remote-dns' && hasFallback) {
          _appendScopedRemoteWithFallback(
            dnsRules,
            matcher,
            'eval_${evalSeq++}',
          );
        } else {
          dnsRules.add(pinned);
        }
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
        addRoutedMatcher(matcher, rule.action, rule: rule);
      }
    }

    // Слой 2: блокировки (реклама/трекеры) обязаны гаситься NXDOMAIN до direct-баз.
    for (final matcher in _dnsMatchersList(layer2BlockRules)) {
      addRoutedMatcher(matcher, RuleAction.block);
    }
    for (final ref in allRuleSets) {
      if (ref.action == RuleAction.block &&
          !SingBoxRoutingRules.isIpOnlyRuleSet(ref)) {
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
      if (ref.action != targetAction ||
          SingBoxRoutingRules.isIpOnlyRuleSet(ref)) {
        continue;
      }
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
}
