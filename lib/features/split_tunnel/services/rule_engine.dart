/// Движок правил раздельного туннелирования.
///
/// Отвечает за локальное разрешение действия по правилам
/// (первое совпадение выигрывает) и за трансляцию активных
/// правил в JSON-секцию route.rules конфигурации sing-box.
library;

import 'package:flutter/foundation.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/routing_snapshot.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'domain_matcher.dart';
import 'split_rule_validator.dart';

/// Исключение: превышен лимит инлайн-правил (AGENTS.md, правило 32).
class SplitRuleLimitException implements Exception {
  /// Лимит, который был превышен.
  final int limit;

  const SplitRuleLimitException(this.limit);

  @override
  String toString() =>
      'SplitRuleLimitException: превышен лимит инлайн-правил ($limit); '
      'большие списки подключаются .srs-наборами (ФАЗА 9)';
}

/// Движок применения правил к трафику.
class RuleEngine {
  const RuleEngine();

  /// Действие по умолчанию, если ни одно правило не совпало.
  ///
  /// Соответствует `route.final = 'proxy'`: весь неопознанный
  /// трафик идёт через VPN (защита от утечек, AGENTS.md правило 18).
  static const RuleAction defaultAction = RuleAction.proxy;

  /// Разрешает действие для [domain] по списку [rules].
  ///
  /// Правила проверяются сверху вниз, побеждает первое совпадение.
  /// Выключенные правила и не-доменные типы (ip_cidr/geoip/app)
  /// пропускаются — их матчит сам sing-box.
  RuleAction resolveActionForDomain(String domain, List<SplitRule> rules) {
    for (final rule in rules) {
      if (!rule.enabled || !rule.type.isDomainBased) continue;
      if (DomainMatcher.matches(domain, rule.type, rule.pattern)) {
        return rule.action;
      }
    }
    return defaultAction;
  }

  /// Транслирует активные правила в route.rules для sing-box.
  ///
  /// Правила сохраняют порядок первого совпадения. Значения CIDR и имена
  /// пакетов разбиваются на списки. sing-box 1.12 поддерживает прежний
  /// GeoIP `private` через `ip_is_private`; для стран нужны `.srs`-наборы.
  ///
  /// Throws: [SplitRuleLimitException] если активных правил больше
  /// [SplitTunnelConstants.maxInlineRules].
  static List<Map<String, dynamic>> buildRouteRules(
    List<SplitRule> rules, {
    Map<String, String> exitTags = const <String, String>{},
  }) {
    final active = rules.where((r) => r.enabled).toList();
    if (active.length > SplitTunnelConstants.maxInlineRules) {
      throw const SplitRuleLimitException(SplitTunnelConstants.maxInlineRules);
    }
    final result = <Map<String, dynamic>>[];
    for (final rule in active) {
      final json = _rulesToJson(rule, exitTags: exitTags);
      if (result.length + json.length > SplitTunnelConstants.maxInlineRules) {
        throw const SplitRuleLimitException(
          SplitTunnelConstants.maxInlineRules,
        );
      }
      result.addAll(json);
    }
    return result;
  }

  /// Сколько JSON-записей дадут включённые [rules] (process-правило с
  /// `pathRegex` даёт две записи: по имени и по пути).
  static int entryCount(Iterable<SplitRule> rules) {
    var count = 0;
    for (final rule in rules) {
      if (!rule.enabled) continue;
      count += _rulesToJson(rule).length;
    }
    return count;
  }

  /// Как [buildRouteRules], но при превышении лимита не бросает исключение:
  /// избыточные правила провайдера не должны ломать подключение (аудит M-9).
  ///
  /// Порядок первого совпадения сохраняется. Перед добавлением каждое
  /// правило пытается склеиться с предыдущим совместимым (тот же матчер и
  /// действие) — это уменьшает размер конфига и не тратит лимит. Если места
  /// в лимите всё же нет, правило отбрасывается, а факт отбрасывания
  /// фиксируется в debug-логе (а не молчаливым `break`, который терял и все
  /// последующие правила).
  static List<Map<String, dynamic>> buildRouteRulesCapped(
    List<SplitRule> rules, {
    void Function(int dropped)? onDropped,
    int? maxEntries,
    Map<String, String> exitTags = const <String, String>{},
  }) {
    final limit = maxEntries ?? SplitTunnelConstants.maxInlineRules;
    final result = <Map<String, dynamic>>[];
    var dropped = 0;
    for (final rule in rules) {
      if (!rule.enabled) continue;
      final json = _rulesToJson(rule, exitTags: exitTags);
      if (json.isEmpty) continue;
      for (final item in json) {
        if (_appendCoalesced(result, item, limit)) continue;
        dropped++;
      }
    }
    if (dropped > 0) {
      onDropped?.call(dropped);
      if (kDebugMode) {
        debugPrint(
          '[RuleEngine] inline rules capped: dropped $dropped (limit $limit)',
        );
      }
    }
    return result;
  }

  /// Добавляет правило [rule], склеивая его с последним при совместимости.
  ///
  /// Возвращает `false`, если правило не поместилось в лимит.
  static bool _appendCoalesced(
    List<Map<String, dynamic>> result,
    Map<String, dynamic> rule,
    int limit,
  ) {
    if (result.isEmpty) {
      if (result.length >= limit) return false;
      result.add(rule);
      return true;
    }
    final previous = result.last;
    final key = _coalescableMatcherKey(rule);
    if (key == null ||
        key != _coalescableMatcherKey(previous) ||
        previous['action'] != rule['action'] ||
        previous['outbound'] != rule['outbound']) {
      if (result.length >= limit) return false;
      result.add(rule);
      return true;
    }
    final merged = <String>[];
    final seen = <String>{};
    for (final source in [previous[key], rule[key]]) {
      if (source is! List) continue;
      for (final value in source) {
        final text = value.toString();
        if (seen.add(text)) merged.add(text);
      }
    }
    result[result.length - 1] = {
      ...previous,
      key: List<String>.unmodifiable(merged),
    };
    return true;
  }

  /// Единственный ключ-матчер со списком значений (или null, если правило
  /// содержит несколько условий/несписочное значение и склеивать его нельзя).
  static String? _coalescableMatcherKey(Map<String, dynamic> rule) {
    String? matcherKey;
    for (final entry in rule.entries) {
      if (entry.key == 'action' || entry.key == 'outbound') continue;
      if (matcherKey != null || entry.value is! List) return null;
      matcherKey = entry.key;
    }
    return matcherKey;
  }

  /// Транслирует одно логическое правило в один или два route rule.
  ///
  /// Правило программы на компьютере с маской папки даёт два правила:
  /// по именам процессов и по пути исполняемого файла (`process_path_regex`).
  /// Правило «через сервер» получает `outbound: srv_<id>`, только если выход
  /// реально доступен; иначе трафик закрывается (`reject`) без подмены.
  static List<Map<String, dynamic>> _rulesToJson(
    SplitRule rule, {
    Map<String, String> exitTags = const <String, String>{},
  }) {
    final isProcess = rule.type == RuleType.process;
    final rawValues = isProcess
        ? SplitRule.splitProcessNames(rule.pattern)
        : rule.type.isMultiValue
            ? [
                for (final v in SplitRule.splitPattern(rule.pattern))
                  _normalizeMultiValue(rule.type, v),
              ]
            : [_patternValue(rule)];
    final values = [
      for (final value in rawValues)
        if (_isValueValid(rule.type, value)) value,
    ];
    final isLegacyGeoIp = rule.type == RuleType.geoip;
    // Географические страны поддерживаются только отдельными rule_set.
    if (isLegacyGeoIp && !values.contains('private')) return const [];
    final action = _outboundFor(rule, exitTags);
    final result = <Map<String, dynamic>>[];
    if (isLegacyGeoIp || values.isNotEmpty) {
      result.add({
        if (isLegacyGeoIp)
          'ip_is_private': true
        else
          rule.type.singBoxKey: values,
        ...action,
      });
    }
    final pathRegex = rule.pathRegex?.trim() ?? '';
    if (isProcess &&
        pathRegex.isNotEmpty &&
        SplitRuleValidator.isValidPathRegex(pathRegex)) {
      result.add({
        'process_path_regex': [pathRegex],
        ...action,
      });
    }
    return result;
  }

  /// Куда направить правило: reject для block и для недоступного выхода.
  ///
  /// «Через сервер» допустим только для приложений и программ: домены и
  /// адреса не привязаны к приложению, поэтому такое правило не должно
  /// молча уводить чужой трафик на закреплённый выход.
  ///
  /// [exitTags] — доступные id узлов и их теги outbound (`srv_...` или `proxy`
  /// для основного сервера). Неизвестный id → `reject`, без подмены.
  static Map<String, dynamic> _outboundFor(
    SplitRule rule,
    Map<String, String> exitTags,
  ) {
    switch (rule.action) {
      case RuleAction.block:
        return const {'action': 'reject'};
      case RuleAction.server:
        final supportsServer =
            rule.type == RuleType.app || rule.type == RuleType.process;
        final exitId = rule.exitServerId?.trim() ?? '';
        final tag = exitId.isEmpty ? null : exitTags[exitId];
        if (!supportsServer || tag == null || tag.isEmpty) {
          return const {'action': 'reject'};
        }
        return {'outbound': tag};
      case RuleAction.proxy:
      case RuleAction.direct:
        return {'outbound': rule.action.outboundTag};
    }
  }

  static bool _isValueValid(RuleType type, String value) {
    if (value.isEmpty) return false;
    switch (type) {
      case RuleType.ipCidr:
        return SplitRuleValidator.isValidIpOrCidrValue(value);
      case RuleType.domainRegex:
        return SplitRuleValidator.isValidGoRegex(value);
      case RuleType.domain:
      case RuleType.domainSuffix:
      case RuleType.domainKeyword:
      case RuleType.geoip:
      case RuleType.app:
      case RuleType.process:
        return true;
    }
  }

  /// Нормализация многозначного значения.
  ///
  /// Имена Android-пакетов и процессов компьютера регистрозависимы —
  /// не приводятся к нижнему регистру; GeoIP-коды, наоборот, всегда нижние.
  static String _normalizeMultiValue(RuleType type, String value) =>
      type == RuleType.app || type == RuleType.process
          ? value.trim()
          : value.trim().toLowerCase();

  /// Значение паттерна для однозначных типов.
  ///
  /// Regex не нормализуется регистром (иначе сломаются `[A-Z]`-классы),
  /// доменные типы приводятся к каноническому виду.
  static String _patternValue(SplitRule rule) {
    final pattern = rule.pattern.trim();
    return rule.type == RuleType.domainRegex
        ? pattern
        : DomainMatcher.normalize(pattern);
  }

  /// Собирает inline-правила Слоя 1 и Слоя 2 с ОДНИМ общим бюджетом JSON-записей
  /// (аудит A15/A16): иначе каждый слой мог занять весь лимит отдельно.
  static ({
    List<Map<String, dynamic>> layer1,
    List<Map<String, dynamic>> layer2
  }) buildInlineLayers(
    List<SplitRule> layer1Rules,
    List<SplitRule> layer2Rules, {
    int? maxEntries,
    Map<String, String> exitTags = const <String, String>{},
  }) {
    final limit = maxEntries ?? SplitTunnelConstants.maxInlineRules;
    final layer1 = buildRouteRulesCapped(
      layer1Rules,
      maxEntries: limit,
      exitTags: exitTags,
    );
    final remaining = limit - layer1.length;
    final layer2 = buildRouteRulesCapped(
      layer2Rules,
      maxEntries: remaining < 0 ? 0 : remaining,
      exitTags: exitTags,
    );
    return (layer1: layer1, layer2: layer2);
  }

  /// Нормализует и дедуплицирует домены обхода из снимка маршрутизации.
  static List<String> normalizedBypassDomains(RoutingSnapshot? routing) {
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
