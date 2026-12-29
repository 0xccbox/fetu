/// Валидация и нормализация правил Split Tunneling.
///
/// Выделен из [SplitTunnelController] для соблюдения принципа SRP (AGENTS.md #1).
library;

import 'dart:io' show InternetAddress, InternetAddressType;

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import 'domain_matcher.dart';
import 'split_rule_budget.dart';

/// Чистый валидатор паттернов правил раздельного туннелирования.
class SplitRuleValidator {
  const SplitRuleValidator._();

  /// Валидирует паттерн правила; возвращает код ошибки или null.
  static SplitTunnelError? validate({
    required RuleType type,
    required String pattern,
    required List<SplitRule> existingRules,
    String? ignoreRuleId,
    String? pathRegex,
    bool willBeEnabled = true,
  }) {
    final value = pattern.trim();

    if (value.length < SplitTunnelConstants.minPatternLength) {
      return SplitTunnelError.patternTooShort;
    }
    if (type != RuleType.process &&
        value.length > SplitTunnelConstants.maxPatternLength) {
      return SplitTunnelError.patternTooLong;
    }

    if (type.isDomainBased && DomainMatcher.normalize(value).isEmpty) {
      return SplitTunnelError.patternEmpty;
    }

    final typeError = _validateByType(type, value);
    if (typeError != null) return typeError;

    if (type == RuleType.process && pathRegex != null && pathRegex.isNotEmpty) {
      final pathError = _validatePathRegex(pathRegex);
      if (pathError != null) return pathError;
    }

    final normalized = normalizePattern(type, value);
    final duplicate = existingRules.any(
      (rule) =>
          rule.id != ignoreRuleId &&
          rule.type == type &&
          _samePattern(type, rule.pattern, normalized),
    );
    if (duplicate) {
      return SplitTunnelError.duplicate;
    }

    // Бюджет — по JSON-записям пользовательских правил (не по числу правил и
    // без встроенных правил пресетов/провайдера), аудит A16 и B44.
    if (willBeEnabled) {
      final others = [
        for (final rule in existingRules)
          if (rule.id != ignoreRuleId) rule,
      ];
      final candidate = SplitRule(
        id: ignoreRuleId ?? '__new__',
        type: type,
        pattern: normalized,
        action: RuleAction.proxy,
        pathRegex: pathRegex,
      );
      if (!SplitRuleBudget.userFits(others, [candidate])) {
        return SplitTunnelError.limitReached;
      }
    }
    return null;
  }

  /// Нормализует паттерн правила в канонический вид.
  static String normalizePattern(RuleType type, String pattern) {
    final trimmed = pattern.trim();
    if (type == RuleType.domainRegex) return trimmed;
    if (type.isDomainBased) return DomainMatcher.normalize(trimmed);
    if (type == RuleType.process) {
      return SplitRule.splitProcessNames(trimmed).join(', ');
    }
    if (type == RuleType.geoip || type == RuleType.ipCidr) {
      return _splitValues(trimmed).map((v) => v.toLowerCase()).join(', ');
    }
    return _splitValues(trimmed).join(', ');
  }

  /// Debug-текст ошибки по умолчанию (для логов и обратной совместимости тестов).
  static String defaultDebugMessage(SplitTunnelError code) => switch (code) {
        SplitTunnelError.loadFailed => 'Не удалось загрузить правила',
        SplitTunnelError.saveFailed => 'Не удалось сохранить правила',
        SplitTunnelError.ruleNotFound => 'Правило не найдено',
        SplitTunnelError.presetUnknown => 'Неизвестный набор правил',
        SplitTunnelError.noProviderRules => 'В подписке нет применимых правил',
        SplitTunnelError.limitReached =>
          'Достигнут лимит правил (${SplitTunnelConstants.maxInlineRules})',
        SplitTunnelError.patternTooShort =>
          'Паттерн слишком короткий (минимум ${SplitTunnelConstants.minPatternLength} символа)',
        SplitTunnelError.patternTooLong =>
          'Паттерн слишком длинный (максимум ${SplitTunnelConstants.maxPatternLength} символов)',
        SplitTunnelError.patternEmpty => 'Паттерн пуст после нормализации',
        SplitTunnelError.duplicate => 'Такое правило уже существует',
        SplitTunnelError.invalidRegex => 'Некорректное регулярное выражение',
        SplitTunnelError.invalidDomain => 'Ожидается домен, например vk.com',
        SplitTunnelError.invalidKeyword =>
          'Ключевое слово: буквы, цифры, точки и дефисы',
        SplitTunnelError.invalidGeoip =>
          'Допустимо только private. Для стран нужен набор .srs',
        SplitTunnelError.invalidPackage =>
          'Ожидается имя пакета, например com.example.app',
        SplitTunnelError.invalidProcess =>
          'Ожидается имя процесса, например steam.exe',
        SplitTunnelError.invalidPathPattern =>
          'Некорректная маска папки программы',
        SplitTunnelError.invalidCidr =>
          'Некорректный IP/CIDR (пример: 192.168.1.0/24)',
        SplitTunnelError.reloadFailed =>
          'Правила сохранены, но reload не удался',
        SplitTunnelError.rulesUnsupportedByCore =>
          'Правила сохранены, но текущее ядро их не принимает',
      };

  static final RegExp _domainPattern = RegExp(
    r'^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?'
    r'(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*$',
  );

  static final RegExp _keywordPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9.-]*$');
  static final RegExp _packagePattern =
      RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$');

  static List<String> _splitValues(String pattern) =>
      SplitRule.splitPattern(pattern);

  static SplitTunnelError? _validateByType(RuleType type, String value) {
    switch (type) {
      case RuleType.domainRegex:
        return isValidGoRegex(value) ? null : SplitTunnelError.invalidRegex;
      case RuleType.domain:
      case RuleType.domainSuffix:
        final normalized = DomainMatcher.normalize(value);
        return _domainPattern.hasMatch(normalized)
            ? null
            : SplitTunnelError.invalidDomain;
      case RuleType.domainKeyword:
        final normalized = DomainMatcher.normalize(value);
        return _keywordPattern.hasMatch(normalized)
            ? null
            : SplitTunnelError.invalidKeyword;
      case RuleType.geoip:
        return value.toLowerCase() == 'private'
            ? null
            : SplitTunnelError.invalidGeoip;
      case RuleType.app:
        final packages = _splitValues(value);
        return packages.isNotEmpty && packages.every(_packagePattern.hasMatch)
            ? null
            : SplitTunnelError.invalidPackage;
      case RuleType.process:
        final names = SplitRule.splitProcessNames(value);
        if (names.isEmpty) return SplitTunnelError.patternEmpty;
        if (names.any((name) => !_isValidProcessName(name))) {
          return SplitTunnelError.invalidProcess;
        }
        if (names.join(', ').length > SplitTunnelConstants.maxPatternLength) {
          return SplitTunnelError.patternTooLong;
        }
        return null;
      case RuleType.ipCidr:
        final entries = _splitValues(value);
        return entries.isNotEmpty && entries.every(_isValidIpOrCidr)
            ? null
            : SplitTunnelError.invalidCidr;
    }
  }

  static bool _isValidProcessName(String name) {
    if (name.isEmpty ||
        name.length > SplitTunnelConstants.maxProcessNameLength) {
      return false;
    }
    if (name == '.' || name == '..') return false;
    for (final unit in name.codeUnits) {
      if (unit < 0x20 || unit == 0x7f) return false;
    }
    return !name.contains('/') && !name.contains(r'\') && !name.contains(',');
  }

  static SplitTunnelError? _validatePathRegex(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return SplitTunnelError.patternEmpty;
    if (value.length > SplitTunnelConstants.maxPathRegexLength) {
      return SplitTunnelError.patternTooLong;
    }
    return isValidGoRegex(value) ? null : SplitTunnelError.invalidPathPattern;
  }

  /// Проверяет, что маска папки безопасна и синтаксически понятна ядру (Go RE2).
  static bool isValidPathRegex(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return false;
    if (value.length > SplitTunnelConstants.maxPathRegexLength) return false;
    return isValidGoRegex(value);
  }

  /// Проверяет регулярное выражение на совместимость с Go RE2 (sing-box).
  ///
  /// Dart RegExp принимает lookaround и обратные ссылки, которых в RE2 нет:
  /// такое правило прошло бы валидацию, но уронило сборку конфига ядра.
  static bool isValidGoRegex(String value) {
    if (value.contains('(?=') ||
        value.contains('(?!') ||
        value.contains('(?<=') ||
        value.contains('(?<!') ||
        value.contains('(?P=') ||
        _hasBackreference(value)) {
      return false;
    }
    try {
      RegExp(_regexForDartCheck(value));
      return true;
    } on FormatException {
      return false;
    }
  }

  /// Переводит допустимые Go-конструкции в вид, понятный Dart RegExp,
  /// только для синтаксической проверки шаблона.
  static String _regexForDartCheck(String value) {
    final out = StringBuffer();
    var i = 0;
    while (i < value.length) {
      final ch = value[i];
      if (ch == r'\' && i + 1 < value.length) {
        out.write(ch);
        out.write(value[i + 1]);
        i += 2;
        continue;
      }
      if (ch == '(' && i + 1 < value.length && value[i + 1] == '?') {
        final j = i + 2;
        if (j + 1 < value.length && value[j] == 'P' && value[j + 1] == '<') {
          final close = value.indexOf('>', j + 2);
          if (close != -1) {
            out.write('(?:');
            i = close + 1;
            continue;
          }
        }
        if (j + 1 < value.length &&
            value[j] == '<' &&
            RegExp(r'[A-Za-z_]').hasMatch(value[j + 1])) {
          final close = value.indexOf('>', j + 2);
          if (close != -1) {
            out.write('(?:');
            i = close + 1;
            continue;
          }
        }
        final flagMatch = RegExp(r'[imsU]+').matchAsPrefix(value, j);
        if (flagMatch != null) {
          final after = flagMatch.end;
          if (after < value.length && value[after] == ')') {
            i = after + 1;
            continue;
          }
          if (after < value.length && value[after] == ':') {
            out.write('(?:');
            i = after + 1;
            continue;
          }
        }
      }
      out.write(ch);
      i++;
    }
    return out.toString();
  }

  static bool _hasBackreference(String value) {
    for (var i = 0; i < value.length - 1; i++) {
      if (value.codeUnitAt(i) != 0x5c) continue; // '\'
      final next = value.codeUnitAt(i + 1);
      if (next == 0x5c) {
        i++; // экранированный обратный слэш
        continue;
      }
      if (next >= 0x31 && next <= 0x39) return true; // \1..\9
      if (next == 0x6b &&
          i + 2 < value.length &&
          value.codeUnitAt(i + 2) == 0x3c) {
        return true; // \k<name>
      }
    }
    return false;
  }

  static bool _samePattern(RuleType type, String a, String b) {
    if (a == b) return true;
    switch (type) {
      case RuleType.domainRegex:
        return a == b;
      case RuleType.domain:
      case RuleType.domainSuffix:
      case RuleType.domainKeyword:
      case RuleType.geoip:
        return a.toLowerCase() == b.toLowerCase();
      case RuleType.ipCidr:
      case RuleType.app:
      case RuleType.process:
        final left = _canonicalValues(type, a);
        final right = _canonicalValues(type, b);
        if (left.length != right.length) return false;
        for (var i = 0; i < left.length; i++) {
          if (left[i] != right[i]) return false;
        }
        return true;
    }
  }

  static List<String> _canonicalValues(RuleType type, String pattern) {
    final values = type == RuleType.process
        ? SplitRule.splitProcessNames(pattern)
        : _splitValues(pattern);
    final normalized = [
      for (final value in values)
        type == RuleType.app || type == RuleType.process
            ? value.trim()
            : value.trim().toLowerCase(),
    ];
    if (type == RuleType.process) {
      return [for (final v in normalized) v.toLowerCase()]..sort();
    }
    normalized.sort();
    return normalized;
  }

  /// Проверяет отдельное значение IP/CIDR (используется движком правил).
  static bool isValidIpOrCidrValue(String entry) =>
      _isValidIpOrCidr(entry.trim());

  static bool _isValidIpOrCidr(String entry) {
    final parts = entry.split('/');
    if (parts.length > 2) return false;
    final address = InternetAddress.tryParse(parts[0]);
    if (address == null) return false;
    if (parts.length == 1) return true;
    if (!RegExp(r'^\d{1,3}$').hasMatch(parts[1])) return false;
    final prefix = int.tryParse(parts[1]);
    if (prefix == null || prefix < 0) return false;
    final maxBits = address.type == InternetAddressType.IPv4 ? 32 : 128;
    return prefix <= maxBits;
  }
}
