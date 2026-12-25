/// Специфичность доменных и IP-правил пользователя.
///
/// Первое совпадение выигрывает, поэтому более узкое правило должно стоять
/// раньше более широкого: иначе добавленное исключение (`music.yandex.ru`)
/// молча перекрывается родителем (`yandex.ru`) или ключевым словом (`yandex`).
/// Модуль не меняет порядок уже существующих правил относительно друг друга —
/// только выбирает позицию для нового или обновлённого правила.
library;

import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'domain_matcher.dart';
import 'ip_matcher.dart';

/// Вставка и замена правил с учётом специфичности матчеров.
abstract final class SplitRulePlacement {
  /// Вставляет [rule] перед первым более широким включённым правилом.
  ///
  /// Если перекрытий нет, правило добавляется в конец списка.
  static void insertInPlace(List<SplitRule> rules, SplitRule rule) {
    var index = rules.length;
    for (var i = 0; i < rules.length; i++) {
      if (isBroaderMatcher(rules[i], rule)) {
        index = i;
        break;
      }
    }
    rules.insert(index, rule);
  }

  /// Возвращает новый список с вставленным [rule].
  static List<SplitRule> insert(List<SplitRule> rules, SplitRule rule) {
    final next = List<SplitRule>.from(rules);
    insertInPlace(next, rule);
    return next;
  }

  /// Заменяет правило [replaceId] на [replacement].
  ///
  /// Позиция сохраняется, если только более широкое правило выше исходного
  /// не затеняет новый матчер. Типы, для которых специфичность не доказана
  /// (regex, app, process), никогда не опускаются в конец списка.
  static List<SplitRule> replace(
    List<SplitRule> rules,
    String replaceId,
    SplitRule replacement,
  ) {
    var oldIndex = -1;
    for (var i = 0; i < rules.length; i++) {
      if (rules[i].id == replaceId) {
        oldIndex = i;
        break;
      }
    }
    if (oldIndex == -1) return insert(rules, replacement);
    final previous = rules[oldIndex];
    if (previous.type == replacement.type &&
        previous.pattern == replacement.pattern) {
      return [
        for (final rule in rules) rule.id == replaceId ? replacement : rule,
      ];
    }
    final next = <SplitRule>[
      for (var i = 0; i < rules.length; i++)
        if (i != oldIndex) rules[i],
    ];
    var insertAt = oldIndex > next.length ? next.length : oldIndex;
    for (var i = 0; i < insertAt; i++) {
      if (isBroaderMatcher(next[i], replacement)) {
        insertAt = i;
        break;
      }
    }
    final lastCovered = _lastCoveredBelow(next, insertAt, replacement);
    if (lastCovered >= 0) insertAt = lastCovered + 1;
    next.insert(insertAt, replacement);
    return next;
  }

  static int _lastCoveredBelow(
    List<SplitRule> rules,
    int from,
    SplitRule replacement,
  ) {
    var lastCovered = -1;
    for (var i = from; i < rules.length; i++) {
      if (isBroaderMatcher(replacement, rules[i])) lastCovered = i;
    }
    return lastCovered;
  }

  /// Перекрывает ли [existing] более узкое [candidate] (и стоит раньше).
  ///
  /// Учитываются только случаи, которые можно доказать без исполнения
  /// регулярных выражений: суффиксы, точные домены, ключевые слова и CIDR.
  /// Regex и смешанные типы намеренно не анализируются.
  static bool isBroaderMatcher(SplitRule existing, SplitRule candidate) {
    if (!existing.enabled) return false;
    if (existing.type == RuleType.ipCidr && candidate.type == RuleType.ipCidr) {
      return _ipCidrCovers(existing.pattern, candidate.pattern);
    }
    if (!_domainType(existing.type) || !_domainType(candidate.type)) {
      return false;
    }
    final existingPattern = _domainPattern(existing.pattern);
    final candidatePattern = _domainPattern(candidate.pattern);
    if (existingPattern.isEmpty || candidatePattern.isEmpty) return false;

    switch (existing.type) {
      case RuleType.domainSuffix:
        return _suffixCovers(
          existingPattern,
          candidate.type,
          candidatePattern,
        );
      case RuleType.domainKeyword:
        return _keywordCovers(
          existingPattern,
          candidate.type,
          candidatePattern,
        );
      case RuleType.domain:
      case RuleType.domainRegex:
        return false;
      default:
        return false;
    }
  }

  static bool _domainType(RuleType type) =>
      type == RuleType.domain ||
      type == RuleType.domainSuffix ||
      type == RuleType.domainKeyword ||
      type == RuleType.domainRegex;

  static String _domainPattern(String raw) => DomainMatcher.normalize(raw);

  static String _stripWildcard(String pattern) =>
      pattern.startsWith('*.') ? pattern.substring(2) : pattern;

  static bool _suffixCovers(
    String existingPattern,
    RuleType candidateType,
    String candidatePattern,
  ) {
    final existingWildcard = existingPattern.startsWith('*.');
    final base = _stripWildcard(existingPattern);
    final candidate = _stripWildcard(candidatePattern);
    if (base.isEmpty || candidate.isEmpty) return false;
    switch (candidateType) {
      case RuleType.domain:
        if (candidate.endsWith('.$base')) return true;
        // Точный домен перекрывается и обычным суффиксом с тем же именем,
        // но не wildcard-суффиксом, который сам домен не покрывает.
        return !existingWildcard && candidate == base;
      case RuleType.domainSuffix:
        // Равные суффиксы — дубликат, а не «шире»; вложенный дочерний —
        // уже. Wildcard `*.base` уже обычного `base` и должен идти раньше.
        if (candidate == base) {
          return candidatePattern.startsWith('*.') && !existingWildcard;
        }
        return candidate.endsWith('.$base');
      case RuleType.domainKeyword:
      case RuleType.domainRegex:
        return false;
      default:
        return false;
    }
  }

  static bool _keywordCovers(
    String keyword,
    RuleType candidateType,
    String candidatePattern,
  ) {
    final candidate = _stripWildcard(candidatePattern);
    switch (candidateType) {
      case RuleType.domain:
      case RuleType.domainSuffix:
        return candidate.contains(keyword);
      case RuleType.domainKeyword:
        return candidate != keyword && candidate.contains(keyword);
      case RuleType.domainRegex:
        return false;
      default:
        return false;
    }
  }

  static bool _ipCidrCovers(String existingPattern, String candidatePattern) {
    final existingValues = SplitRule.splitPattern(existingPattern);
    final candidateValues = SplitRule.splitPattern(candidatePattern);
    if (existingValues.isEmpty || candidateValues.isEmpty) return false;
    for (final candidate in candidateValues) {
      // Равный CIDR уже имеет существующий приоритет: новое правило с тем же
      // матчером не должно перекрывать личное правило при импорте.
      if (existingValues.any(
        (existing) => IpMatcher.cidrEquals(existing, candidate),
      )) {
        return false;
      }
      final strictlyBroader = existingValues.any(
        (existing) => IpMatcher.cidrStrictlyContainsCidr(existing, candidate),
      );
      if (!strictlyBroader) return false;
    }
    return true;
  }
}
