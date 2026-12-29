/// Хранилище правил и настроек маршрутизации Split Tunneling.
///
/// Выделено из [SplitTunnelController] для соблюдения SRP (AGENTS.md #1).
library;

import 'dart:convert';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../models/custom_rule_set.dart';
import '../models/routing_mode.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../services/regional_pack_catalog.dart';
import 'split_rule_validator.dart';

/// Иммутабельный снимок сохранённой конфигурации маршрутизации.
class StoredRoutingConfig {
  /// Создаёт снимок конфигурации.
  const StoredRoutingConfig({
    required this.mode,
    required this.regionCode,
    required this.bypassLocalNetwork,
    required this.splitDnsEnabled,
    required this.hasUserConfig,
    required this.enabledPackIds,
    required this.disabledPackIds,
    this.selectedProviderId,
    this.customRuleSets = const <CustomRuleSet>[],
  });

  final RoutingMode mode;
  final String regionCode;
  final bool bypassLocalNetwork;
  final bool splitDnsEnabled;
  final bool hasUserConfig;
  final Set<String> enabledPackIds;
  final Set<String> disabledPackIds;

  /// Идентификатор вручную выбранного провайдера (`null` — авто по активному VPN).
  final String? selectedProviderId;

  /// Пользовательские `.srs`-источники по HTTPS-ссылке.
  final List<CustomRuleSet> customRuleSets;
}

/// Итог загрузки правил: сколько записей пропущено или исправлено (B47).
class RuleLoadReport {
  /// Создаёт отчёт о загрузке.
  const RuleLoadReport({
    this.legacyGeoIp = 0,
    this.invalid = 0,
    this.sanitized = 0,
  });

  /// Устаревшие geoip-правила (кроме `private`), которые ядро не применяет.
  final int legacyGeoIp;

  /// Нечитаемые правила: пустые поля, битый regex, исключение разбора.
  final int invalid;

  /// Правила, у которых очищена неподходящая маска папки `pathRegex`.
  final int sanitized;

  /// Сколько правил не попало в список целиком.
  int get skipped => legacyGeoIp + invalid;

  /// Были ли какие-либо потери или исправления при загрузке.
  bool get hasChanges => legacyGeoIp + invalid + sanitized > 0;
}

/// Чтение и запись правил и настроек Split Tunneling в [KeyValueStorage].
class SplitTunnelStorage {
  /// Создаёт обёртку хранилища.
  const SplitTunnelStorage(this._storage);

  final KeyValueStorage _storage;

  /// Читает сохранённые правила и сообщает, что было пропущено или исправлено
  /// при загрузке (B42, B47).
  ///
  /// Устаревшие geoip-правила (кроме `private`) ядро не применяет, поэтому они
  /// пропускаются с отдельным счётчиком. Нечитаемые правила (пустые поля,
  /// битый regex, исключение разбора) тоже пропускаются, но попадают в отчёт,
  /// чтобы пользователь увидел предупреждение, а не тихую потерю.
  Future<List<SplitRule>?> loadRules({
    void Function(RuleLoadReport report)? onReport,
  }) async {
    final raw = await _storage.read(key: SplitTunnelConstants.storageKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('rules is not a list');
    final result = <SplitRule>[];
    var legacyGeoIp = 0;
    var invalid = 0;
    var sanitized = 0;
    for (final entry in decoded) {
      if (entry is! Map) {
        invalid++;
        continue;
      }
      try {
        var rule = SplitRule.fromJson(Map<String, dynamic>.from(entry));
        if (rule.id.isEmpty || rule.pattern.isEmpty) {
          invalid++;
          continue;
        }
        if (rule.hasLegacyGeoIpCountries) {
          legacyGeoIp++;
          continue;
        }
        final hadPathRegex = rule.pathRegex != null;
        if (rule.type != RuleType.process ||
            (rule.pathRegex != null &&
                !SplitRuleValidator.isValidPathRegex(rule.pathRegex!))) {
          rule = rule.copyWith(clearPathRegex: true);
          if (hadPathRegex) sanitized++;
        }
        if (rule.type == RuleType.domainRegex &&
            !SplitRuleValidator.isValidGoRegex(rule.pattern)) {
          invalid++;
          continue;
        }
        result.add(rule);
      } on Object {
        invalid++;
        continue;
      }
    }
    if (legacyGeoIp + invalid + sanitized > 0) {
      onReport?.call(
        RuleLoadReport(
          legacyGeoIp: legacyGeoIp,
          invalid: invalid,
          sanitized: sanitized,
        ),
      );
    }
    return result;
  }

  /// Читает настройки режима, региона, провайдера и пакетов (ошибки не фатальны).
  Future<StoredRoutingConfig?> loadConfig() async {
    try {
      final raw = await _storage.read(
        key: SplitTunnelConstants.configStorageKey,
      );
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      String? text(Object? value) {
        final trimmed = value is String ? value.trim() : '';
        return trimmed.isEmpty ? null : trimmed;
      }

      bool flag(Object? value, bool fallback) =>
          value is bool ? value : fallback;

      Set<String> packIds(Object? value) => {
            if (value is List)
              for (final item in value)
                if (item is String && item.isNotEmpty) item,
          };

      final rawProvider = text(decoded['selected_provider_id']);
      final customSets = <CustomRuleSet>[];
      final rawCustom = decoded['custom_rule_sets'];
      if (rawCustom is List) {
        for (final item in rawCustom) {
          if (item is! Map ||
              customSets.length >= SplitTunnelConstants.maxCustomRuleSets) {
            continue;
          }
          try {
            final parsed =
                CustomRuleSet.fromJson(Map<String, dynamic>.from(item));
            if (parsed == null) continue;
            if (customSets.any(
              (c) => c.id == parsed.id || c.url == parsed.url,
            )) {
              continue;
            }
            customSets.add(parsed);
          } on Object {
            continue;
          }
        }
      }

      return StoredRoutingConfig(
        mode: RoutingMode.fromName(text(decoded['mode'])),
        regionCode: RegionalPackCatalog.detectRegion(
          text(decoded['region']),
        ),
        bypassLocalNetwork: flag(decoded['bypass_local'], true),
        splitDnsEnabled: flag(decoded['split_dns'], true),
        hasUserConfig: flag(decoded['has_user_config'], true),
        enabledPackIds: packIds(decoded['enabled_packs']),
        disabledPackIds: packIds(decoded['disabled_packs']),
        selectedProviderId: rawProvider,
        customRuleSets: List.unmodifiable(customSets),
      );
    } catch (_) {
      return null;
    }
  }

  /// Сохраняет список правил и настройки маршрутизации.
  Future<void> save({
    required List<SplitRule> rules,
    required StoredRoutingConfig config,
  }) async {
    await _storage.write(
      key: SplitTunnelConstants.storageKey,
      value: jsonEncode([for (final rule in rules) rule.toJson()]),
    );
    await _storage.write(
      key: SplitTunnelConstants.configStorageKey,
      value: jsonEncode({
        'mode': config.mode.wireName,
        'region': config.regionCode,
        'bypass_local': config.bypassLocalNetwork,
        'split_dns': config.splitDnsEnabled,
        'has_user_config': config.hasUserConfig,
        'enabled_packs': config.enabledPackIds.toList(),
        'disabled_packs': config.disabledPackIds.toList(),
        if (config.selectedProviderId != null)
          'selected_provider_id': config.selectedProviderId,
        if (config.customRuleSets.isNotEmpty)
          'custom_rule_sets': [
            for (final item in config.customRuleSets) item.toJson(),
          ],
      }),
    );
  }
}
