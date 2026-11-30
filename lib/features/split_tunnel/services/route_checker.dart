/// Диагностика маршрута для конкретного сайта («Куда пойдёт сайт?»).
///
/// Симулирует трёхслойный приоритет правил:
/// 1. Личные исключения пользователя (высший приоритет).
/// 2. Активные пакеты (провайдер + регион + глобальные).
/// 3. Базовый режим маршрутизации (`global` / `smart` / `selective`).
library;

import '../models/route_check_result.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/split_rule.dart';
import 'domain_matcher.dart';
import 'smart_service_catalog.dart';

/// Чистый движок проверки маршрута по текущему состоянию Split Tunneling.
class RouteChecker {
  const RouteChecker._();

  /// Проверяет, куда пойдёт [rawInput] (URL или домен) при текущих настройках.
  ///
  /// Возвращает null, если ввод не содержит корректного домена.
  static RouteCheckResult? check({
    required String rawInput,
    required RoutingMode mode,
    required List<SplitRule> userRules,
    required List<RoutingPack> activePacks,
  }) {
    final domain = SmartServiceCatalog.extractCleanDomain(rawInput);
    if (domain == null) return null;

    final service = SmartServiceCatalog.findByDomain(domain);

    // Слой 1: личные правила пользователя.
    for (final rule in userRules) {
      if (!rule.enabled || !rule.type.isDomainBased) continue;
      if (DomainMatcher.matches(domain, rule.type, rule.pattern)) {
        return RouteCheckResult(
          domain: domain,
          action: rule.action,
          source: RouteMatchSource.userRule,
          matchedRule: rule,
          recognizedServiceId: service?.id,
          recognizedServiceName: service?.name,
          serviceDomains: service?.domains ?? const <String>[],
        );
      }
    }

    // Слой 2: активные пакеты (с учётом режима).
    for (final pack in activePacks) {
      for (final rule in pack.inlineRules) {
        if (!rule.enabled || !rule.type.isDomainBased) continue;
        if (DomainMatcher.matches(domain, rule.type, rule.pattern)) {
          return RouteCheckResult(
            domain: domain,
            action: rule.action,
            source: RouteMatchSource.packRule,
            matchedRule: rule,
            matchedPackId: pack.id,
            matchedPackTitle: pack.title,
            recognizedServiceId: service?.id,
            recognizedServiceName: service?.name,
            serviceDomains: service?.domains ?? const <String>[],
          );
        }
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
}
