/// Политика допустимости HTTP-зонда выходного IP при текущем маршруте.
///
/// Зонд использует обычный HTTP-клиент и подчиняется правилам `sing-box`.
/// В режимах smart/selective, а также при пользовательских исключениях запрос
/// может уйти напрямую и показать адрес интернет-провайдера. Политика
/// разрешает зонд только тогда, когда контрольные адреса гарантированно идут
/// через VPN-прокси.
library;

import 'dart:io';

import 'package:meta/meta.dart';

import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'domain_matcher.dart';

/// Итог оценки маршрута для экрана «Маршрут защиты».
@immutable
class ProbeRouteDecision {
  /// Создаёт решение политики.
  const ProbeRouteDecision({
    required this.canProbe,
    required this.hasDirectTraffic,
  });

  /// Можно ли запускать HTTP-зонд и считать его результат выходом VPN.
  final bool canProbe;

  /// Есть ли трафик, который может идти мимо VPN (исключения или режим).
  final bool hasDirectTraffic;
}

/// Чистая проверка маршрута для контрольных адресов зонда выхода.
abstract final class ProbeRoutePolicy {
  /// Домены и IP-адреса, которые использует `ExitIpProbe`.
  ///
  /// Cloudflare `/cdn-cgi/trace` отвечает как на `1.1.1.1`, так и на
  /// `cloudflare-dns.com` (IPv4 и IPv6 anycast).
  static const List<String> probeDomains = [
    'cloudflare-dns.com',
    '1.1.1.1',
  ];

  /// IP-адреса, на которые может прийти запрос зонда.
  static const List<String> probeIps = [
    '1.1.1.1',
    '1.0.0.1',
    '2606:4700:4700::1111',
    '2606:4700:4700::1001',
  ];

  /// Оценивает, безопасно ли запускать зонд выхода.
  ///
  /// [effectiveMode] уже учитывает полную защиту через
  /// `IsolationPolicyResolver.effectiveMode`. В строгой изоляции действуют
  /// только блокирующие правила, поэтому direct-исключения не учитываются.
  static ProbeRouteDecision evaluate({
    required RoutingMode effectiveMode,
    required bool strictIsolation,
    required List<SplitRule> userRules,
    List<RoutingPack> activePacks = const <RoutingPack>[],
  }) {
    final activeUserRules = strictIsolation
        ? userRules.where(
            (rule) => rule.enabled && rule.action == RuleAction.block,
          )
        : userRules.where((rule) => rule.enabled);
    final directUserRules = activeUserRules
        .where((rule) => rule.action == RuleAction.direct)
        .toList(growable: false);
    final directPackRules = strictIsolation
        ? const <SplitRule>[]
        : [
            for (final pack in activePacks)
              ...pack.inlineRules.where(
                (rule) => rule.enabled && rule.action == RuleAction.direct,
              ),
          ];
    // В глобальном режиме direct-`.srs` отфильтровываются при сборке снимка,
    // но защищаемся от любых будущих расхождений: наличие активного direct
    // rule-set считается риском прямого маршрута.
    final hasDirectRuleSet = !strictIsolation &&
        activePacks.any(
          (pack) => pack.effectiveRuleSetSources.any(
            (source) => source.action == RuleAction.direct,
          ),
        );

    final hasDirectTraffic = effectiveMode != RoutingMode.global ||
        directUserRules.isNotEmpty ||
        directPackRules.isNotEmpty ||
        hasDirectRuleSet;

    if (effectiveMode != RoutingMode.global) {
      return const ProbeRouteDecision(canProbe: false, hasDirectTraffic: true);
    }
    if (strictIsolation) {
      return const ProbeRouteDecision(canProbe: true, hasDirectTraffic: false);
    }

    final probeExposed = directUserRules.any(_couldMatchProbe) ||
        directPackRules.any(_couldMatchProbe) ||
        hasDirectRuleSet;
    return ProbeRouteDecision(
      canProbe: !probeExposed,
      hasDirectTraffic: hasDirectTraffic,
    );
  }

  static bool _couldMatchProbe(SplitRule rule) {
    switch (rule.type) {
      case RuleType.domain:
      case RuleType.domainSuffix:
      case RuleType.domainKeyword:
      case RuleType.domainRegex:
        return probeDomains.any(
          (domain) => DomainMatcher.matches(domain, rule.type, rule.pattern),
        );
      case RuleType.ipCidr:
        return SplitRule.splitPattern(rule.pattern).any(
          (cidr) => probeIps.any((ip) => _cidrContains(cidr, ip)),
        );
      case RuleType.geoip:
        return SplitRule.splitPattern(rule.pattern).any(
          (entry) => entry.toLowerCase() != 'private',
        );
      case RuleType.app:
      case RuleType.process:
        // Исключение для приложения или процесса может затронуть сам Fetu
        // или его ядро, поэтому не считаем такой маршрут гарантированным.
        return true;
    }
  }

  static bool _cidrContains(String cidr, String ip) {
    final parts = cidr.trim().split('/');
    if (parts.length > 2) return false;
    final network = InternetAddress.tryParse(parts[0].trim());
    final address = InternetAddress.tryParse(ip);
    if (network == null || address == null) return false;
    if (network.type != address.type) return false;
    final netBytes = network.rawAddress;
    final addrBytes = address.rawAddress;
    if (netBytes.length != addrBytes.length) return false;
    final maxPrefix = netBytes.length * 8;
    final prefix =
        parts.length == 1 ? maxPrefix : int.tryParse(parts[1].trim()) ?? -1;
    if (prefix < 0 || prefix > maxPrefix) return false;
    var remaining = prefix;
    for (var i = 0; i < netBytes.length && remaining > 0; i++) {
      final bits = remaining >= 8 ? 8 : remaining;
      final mask = (0xFF << (8 - bits)) & 0xFF;
      if ((netBytes[i] & mask) != (addrBytes[i] & mask)) return false;
      remaining -= bits;
    }
    return true;
  }
}
