/// Диагностика маршрута для конкретного сайта, URL или IP («Куда пойдёт?»).
///
/// Симулирует фактический порядок правил в конфигурации sing-box:
/// 1. Служебный bypass доменов подписки/captive (всегда напрямую).
/// 2. Личные исключения пользователя (высший приоритет).
/// 3. Локальная сеть (для IP) и активные пакеты в порядке `block → proxy → direct`
///    с тем же бюджетом инлайн-правил, что и в снимке маршрутизации.
/// 4. Базовый режим маршрутизации (`global` / `smart` / `selective`).
library;

import 'dart:io' show InternetAddress;

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/route_check_result.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'domain_matcher.dart';
import 'ip_matcher.dart';
import 'routing_snapshot_builder.dart';
import 'rule_engine.dart';
import 'smart_service_catalog.dart';

/// Чистый движок проверки маршрута по текущему состоянию Split Tunneling.
class RouteChecker {
  const RouteChecker._();

  /// Проверяет, куда пойдёт [rawInput] (URL, домен или IP) при текущих
  /// настройках. Возвращает `null`, если ввод не содержит корректного домена
  /// или IP-адреса.
  static RouteCheckResult? check({
    required String rawInput,
    required RoutingMode mode,
    required List<SplitRule> userRules,
    required List<RoutingPack> activePacks,
    List<String> bypassDomains = const <String>[],
    List<String> captiveBypassDomains = const <String>[],
    bool bypassLocalNetwork = false,
  }) {
    final domain = SmartServiceCatalog.extractCleanDomain(rawInput);
    if (domain != null) {
      return _checkDomain(
        domain: domain,
        mode: mode,
        userRules: userRules,
        activePacks: activePacks,
        bypassDomains: bypassDomains,
        captiveBypassDomains: captiveBypassDomains,
      );
    }
    final address = IpMatcher.parseAddressInput(rawInput);
    if (address != null) {
      return _checkIp(
        address: address,
        mode: mode,
        userRules: userRules,
        activePacks: activePacks,
        bypassLocalNetwork: bypassLocalNetwork,
      );
    }
    return null;
  }

  static RouteCheckResult? _checkDomain({
    required String domain,
    required RoutingMode mode,
    required List<SplitRule> userRules,
    required List<RoutingPack> activePacks,
    required List<String> bypassDomains,
    required List<String> captiveBypassDomains,
  }) {
    final service = SmartServiceCatalog.findByDomain(domain);
    if (_matchesAnySuffix(domain, bypassDomains) ||
        _matchesAnySuffix(domain, captiveBypassDomains)) {
      return RouteCheckResult(
        domain: domain,
        action: RuleAction.direct,
        source: RouteMatchSource.bypass,
        recognizedServiceId: service?.id,
        recognizedServiceName: service?.name,
        serviceDomains: service?.domains ?? const <String>[],
      );
    }

    // Слой 1: личные правила пользователя.
    for (final rule in userRules) {
      if (!rule.enabled || !rule.type.isDomainBased) continue;
      if (DomainMatcher.matches(domain, rule.type, rule.pattern)) {
        return RouteCheckResult(
          domain: domain,
          // Закреплённый сервер действует только для приложений/программ.
          // Для сайта ядро закрывает такой трафик, значит и здесь блокировка.
          action:
              rule.action == RuleAction.server ? RuleAction.block : rule.action,
          source: RouteMatchSource.userRule,
          matchedRule: rule,
          recognizedServiceId: service?.id,
          recognizedServiceName: service?.name,
          serviceDomains: service?.domains ?? const <String>[],
        );
      }
    }

    // Слой 2: инлайн-правила пакетов в том же порядке, что и в конфиге.
    for (final item in _packRulesInOrder(
      activePacks: activePacks,
      mode: mode,
      userRules: userRules,
    )) {
      final rule = item.rule;
      if (!rule.type.isDomainBased) continue;
      if (DomainMatcher.matches(domain, rule.type, rule.pattern)) {
        return RouteCheckResult(
          domain: domain,
          action:
              rule.action == RuleAction.server ? RuleAction.block : rule.action,
          source: RouteMatchSource.packRule,
          matchedRule: rule,
          matchedPackId: item.pack.id,
          matchedPackTitle: item.pack.title,
          recognizedServiceId: service?.id,
          recognizedServiceName: service?.name,
          serviceDomains: service?.domains ?? const <String>[],
        );
      }
    }

    // Слой 3: базовый режим маршрутизации.
    return RouteCheckResult(
      domain: domain,
      action: mode.defaultAction,
      source: RouteMatchSource.defaultMode,
      recognizedServiceId: service?.id,
      recognizedServiceName: service?.name,
      serviceDomains: service?.domains ?? const <String>[],
    );
  }

  static RouteCheckResult? _checkIp({
    required InternetAddress address,
    required RoutingMode mode,
    required List<SplitRule> userRules,
    required List<RoutingPack> activePacks,
    required bool bypassLocalNetwork,
  }) {
    final canonical = address.address;
    final isPrivate = IpMatcher.isPrivate(address);

    // Базовые системные правила ядра (`224.0.0.0/4`, `ff00::/8` → reject)
    // стоят раньше любых пользовательских правил.
    if (IpMatcher.isMulticast(address)) {
      return RouteCheckResult(
        domain: canonical,
        action: RuleAction.block,
        source: RouteMatchSource.system,
      );
    }

    // Слой 1: личные IP/CIDR/GeoIP-правила в порядке списка.
    for (final rule in userRules) {
      if (!rule.enabled) continue;
      if (_matchesIpRule(rule, address, isPrivate)) {
        return RouteCheckResult(
          domain: canonical,
          action:
              rule.action == RuleAction.server ? RuleAction.block : rule.action,
          source: RouteMatchSource.userRule,
          matchedRule: rule,
        );
      }
    }

    // Локальная сеть добавляется после пользовательских правил.
    if (bypassLocalNetwork && isPrivate) {
      return RouteCheckResult(
        domain: canonical,
        action: RuleAction.direct,
        source: RouteMatchSource.bypass,
      );
    }

    // Слой 2: IP-правила активных пакетов.
    for (final item in _packRulesInOrder(
      activePacks: activePacks,
      mode: mode,
      userRules: userRules,
    )) {
      if (_matchesIpRule(item.rule, address, isPrivate)) {
        return RouteCheckResult(
          domain: canonical,
          action: item.rule.action == RuleAction.server
              ? RuleAction.block
              : item.rule.action,
          source: RouteMatchSource.packRule,
          matchedRule: item.rule,
          matchedPackId: item.pack.id,
          matchedPackTitle: item.pack.title,
        );
      }
    }

    return RouteCheckResult(
      domain: canonical,
      action: mode.defaultAction,
      source: RouteMatchSource.defaultMode,
    );
  }

  static bool _matchesAnySuffix(String domain, List<String> patterns) {
    for (final raw in patterns) {
      final pattern = DomainMatcher.normalize(raw);
      if (pattern.isEmpty) continue;
      if (DomainMatcher.matchesSuffix(domain, pattern)) return true;
    }
    return false;
  }

  static bool _matchesIpRule(
    SplitRule rule,
    InternetAddress address,
    bool isPrivate,
  ) {
    final values = SplitRule.splitPattern(rule.pattern);
    if (values.isEmpty) return false;
    switch (rule.type) {
      case RuleType.ipCidr:
        return values.any(
          (cidr) => IpMatcher.matchesCidrAddress(address, cidr),
        );
      case RuleType.geoip:
        return isPrivate &&
            values.any((code) => code.trim().toLowerCase() == 'private');
      default:
        return false;
    }
  }

  /// Повторяет сбор Слоя 2 из [RoutingSnapshotBuilder]: стабильный порядок
  /// пакетов по действию пакета, затем правил по действию правила и тот же
  /// бюджет инлайн-правил.
  static List<({RoutingPack pack, SplitRule rule})> _packRulesInOrder({
    required List<RoutingPack> activePacks,
    required RoutingMode mode,
    required List<SplitRule> userRules,
  }) {
    // Тот же бюджет, что у сборщика снимка: по JSON-записям (A16).
    final budget =
        SplitTunnelConstants.maxInlineRules - RuleEngine.entryCount(userRules);
    if (budget <= 0) return const <({RoutingPack pack, SplitRule rule})>[];

    final indexedPacks = [
      for (var i = 0; i < activePacks.length; i++)
        (index: i, pack: activePacks[i]),
    ];
    indexedPacks.sort((a, b) {
      final rank = _packRank(a.pack).compareTo(_packRank(b.pack));
      return rank != 0 ? rank : a.index.compareTo(b.index);
    });

    final collected = <({RoutingPack pack, SplitRule rule})>[];
    var used = 0;
    for (final item in indexedPacks) {
      if (used >= budget) break;
      for (final rule in item.pack.inlineRules) {
        if (used >= budget) break;
        if (!rule.enabled) continue;
        if (!RoutingSnapshotBuilder.isActionEffectiveInMode(
          rule.action,
          mode,
        )) {
          continue;
        }
        final entries = RuleEngine.entryCount([rule]);
        if (used + entries > budget) continue;
        collected.add((pack: item.pack, rule: rule));
        used += entries;
      }
    }

    final indexedRules = [
      for (var i = 0; i < collected.length; i++) (index: i, item: collected[i]),
    ];
    indexedRules.sort((a, b) {
      final rank = _actionRank(a.item.rule.action)
          .compareTo(_actionRank(b.item.rule.action));
      return rank != 0 ? rank : a.index.compareTo(b.index);
    });
    return [
      for (final entry in indexedRules) entry.item,
    ];
  }

  /// Пакеты в builder сортируются по действию пакета, а не по действию правила.
  static int _packRank(RoutingPack pack) => _actionRank(pack.action);

  static int _actionRank(RuleAction action) => switch (action) {
        RuleAction.block => 0,
        RuleAction.proxy => 1,
        RuleAction.server => 1,
        RuleAction.direct => 2,
      };
}
