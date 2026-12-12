/// Валидация и нормализация правил Split Tunneling.
///
/// Выделен из [SplitTunnelController] для соблюдения принципа SRP (AGENTS.md #1).
library;

import 'dart:io' show InternetAddress, InternetAddressType;

import '../../../core/constants/split_tunnel_constants.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../models/split_tunnel_error.dart';
import 'domain_matcher.dart';

/// Чистый валидатор паттернов правил раздельного туннелирования.
class SplitRuleValidator {
  const SplitRuleValidator._();

  /// Валидирует паттерн правила; возвращает код ошибки или null.
  static SplitTunnelError? validate({
    required RuleType type,
    required String pattern,
    required List<SplitRule> existingRules,
    String? ignoreRuleId,
  }) {
    final value = pattern.trim();

    if (value.length < SplitTunnelConstants.minPatternLength) {
      return SplitTunnelError.patternTooShort;
    }
    if (value.length > SplitTunnelConstants.maxPatternLength) {
      return SplitTunnelError.patternTooLong;
    }

    if (type.isDomainBased && DomainMatcher.normalize(value).isEmpty) {
      return SplitTunnelError.patternEmpty;
    }

    final typeError = _validateByType(type, value);
    if (typeError != null) return typeError;

    final normalized = normalizePattern(type, value);
    final duplicate = existingRules.any(
      (rule) =>
          rule.id != ignoreRuleId &&
          rule.type == type &&
          rule.pattern == normalized,
    );
    if (duplicate) {
      return SplitTunnelError.duplicate;
    }

    final activeCount = existingRules
        .where((rule) => rule.id != ignoreRuleId && rule.enabled)
        .length;
    if (activeCount >= SplitTunnelConstants.maxInlineRules) {
      return SplitTunnelError.limitReached;
    }
    return null;
  }

  /// Нормализует паттерн правила в канонический вид.
  static String normalizePattern(RuleType type, String pattern) {
    final trimmed = pattern.trim();
    if (type == RuleType.domainRegex) return trimmed;
    if (type.isDomainBased) return DomainMatcher.normalize(trimmed);
    if (type == RuleType.geoip) {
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
        SplitTunnelError.invalidCidr =>
          'Некорректный IP/CIDR (пример: 192.168.1.0/24)',
        SplitTunnelError.reloadFailed =>
          'Правила сохранены, но reload не удался',
        SplitTunnelError.rulesAfterReconnect =>
          'Правила сохранены и заработают после переподключения',
        SplitTunnelError.rulesUnsupportedByCore =>
          'Правила сохранены, но ядро, выбранное вручную, их не принимает',
      };

  static final RegExp _domainPattern = RegExp(
    r'^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?'
    r'(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*$',
  );

  static final RegExp _keywordPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9.-]*$');
  static final RegExp _packagePattern =
      RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$');

  static List<String> _splitValues(String pattern) =>
      pattern.split(RegExp(r'[,\s]+')).where((v) => v.isNotEmpty).toList();

  static SplitTunnelError? _validateByType(RuleType type, String value) {
    switch (type) {
      case RuleType.domainRegex:
        try {
          RegExp(value);
          return null;
        } on FormatException {
          return SplitTunnelError.invalidRegex;
        }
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
      case RuleType.ipCidr:
        final entries = _splitValues(value);
        return entries.isNotEmpty && entries.every(_isValidIpOrCidr)
            ? null
            : SplitTunnelError.invalidCidr;
    }
  }

  static bool _isValidIpOrCidr(String entry) {
    final parts = entry.split('/');
    if (parts.length > 2) return false;
    final address = InternetAddress.tryParse(parts[0]);
    if (address == null) return false;
    if (parts.length == 1) return true;
    final prefix = int.tryParse(parts[1]);
    if (prefix == null || prefix < 0) return false;
    final maxBits = address.type == InternetAddressType.IPv4 ? 32 : 128;
    return prefix <= maxBits;
  }
}
