/// Иммутабельный снимок конфигурации маршрутизации для сетевого ядра.
///
/// Собирает трёхслойный приоритет правил:
/// 1. Пользовательские исключения (высший приоритет, не затираются подпиской).
/// 2. Активные пакеты (провайдера и глобального каталога) + `.srs` rule-sets.
/// 3. Базовый режим (`route.final`: proxy или direct) + локальная сеть + Split-DNS.
library;

import 'package:meta/meta.dart';

import '../../connection/models/local_rule_set_ref.dart';
import 'routing_mode.dart';
import 'split_rule.dart';

/// Полный снимок маршрутизации, передаваемый в `SingBoxConfigGenerator`.
@immutable
class RoutingSnapshot {
  /// Создаёт снимок маршрутизации.
  const RoutingSnapshot({
    this.mode = RoutingMode.global,
    this.bypassLocalNetwork = true,
    this.splitDnsEnabled = true,
    this.userRules = const <SplitRule>[],
    this.packRules = const <SplitRule>[],
    this.ruleSets = const <LocalRuleSetRef>[],
    this.bypassDomains = const <String>[],
  });

  /// Выбранный пользователем режим маршрутизации.
  final RoutingMode mode;

  /// Автоматически пускать приватные/локальные подсети (роутер, принтеры, умный дом) напрямую.
  final bool bypassLocalNetwork;

  /// Разделять DNS: direct-домены и direct-наборы резолвить через локальный DNS,
  /// остальное — через защищённый DoH внутри туннеля.
  final bool splitDnsEnabled;

  /// Слой 1 (высший приоритет): личные правила пользователя.
  final List<SplitRule> userRules;

  /// Слой 2: активные инлайн-правила включённых пакетов (каталог + провайдер).
  final List<SplitRule> packRules;

  /// Слой 2 (бинарный): локальные `.srs`-наборы включённых пакетов и подписки.
  final List<LocalRuleSetRef> ruleSets;

  /// Служебные домены подписки, которые всегда идут напрямую (`direct`)
  /// независимо от режима маршрутизации, чтобы обновление подписки не
  /// ломалось при проблемах с туннелем.
  final List<String> bypassDomains;

  /// Итоговый упорядоченный список активных инлайн-правил (Слой 1 → Слой 2).
  ///
  /// В режиме [RoutingMode.global] применяются только явные пользовательские
  /// правила и блокировки (реклама/трекеры), чтобы не нарушать приватность
  /// «весь трафик через VPN».
  List<SplitRule> get effectiveInlineRules => List.unmodifiable([
        for (final rule in userRules)
          if (rule.enabled) rule,
        for (final rule in packRules)
          if (rule.enabled) rule,
      ]);
}
