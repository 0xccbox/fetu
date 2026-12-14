/// Хранилище правил и настроек маршрутизации Split Tunneling.
///
/// Выделено из [SplitTunnelController] для соблюдения SRP (AGENTS.md #1).
library;

import 'dart:convert';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../models/custom_rule_set.dart';
import '../models/routing_mode.dart';
import '../models/split_rule.dart';
import '../services/regional_pack_catalog.dart';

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

/// Чтение и запись правил и настроек Split Tunneling в [KeyValueStorage].
class SplitTunnelStorage {
  /// Создаёт обёртку хранилища.
  const SplitTunnelStorage(this._storage);

  final KeyValueStorage _storage;

  /// Читает сохранённые правила; бросает исключение при повреждённом JSON.
  Future<List<SplitRule>?> loadRules() async {
    final raw = await _storage.read(key: SplitTunnelConstants.storageKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return [
      for (final entry in decoded)
        if (entry is Map<String, dynamic>) SplitRule.fromJson(entry),
    ].where((rule) => rule.id.isNotEmpty && rule.pattern.isNotEmpty).toList();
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

      final rawProvider = (decoded['selected_provider_id'] as String?)?.trim();
      final customSets = <CustomRuleSet>[];
      for (final item in (decoded['custom_rule_sets'] as List? ?? const [])) {
        if (item is Map<String, dynamic>) {
          final parsed = CustomRuleSet.fromJson(item);
          if (parsed != null) customSets.add(parsed);
        }
      }

      return StoredRoutingConfig(
        mode: RoutingMode.fromName(decoded['mode'] as String?),
        regionCode: RegionalPackCatalog.detectRegion(
          decoded['region'] as String?,
        ),
        bypassLocalNetwork: decoded['bypass_local'] as bool? ?? true,
        splitDnsEnabled: decoded['split_dns'] as bool? ?? true,
        hasUserConfig: decoded['has_user_config'] as bool? ?? true,
        enabledPackIds: {
          for (final item in (decoded['enabled_packs'] as List? ?? const []))
            if (item is String && item.isNotEmpty) item,
        },
        disabledPackIds: {
          for (final item in (decoded['disabled_packs'] as List? ?? const []))
            if (item is String && item.isNotEmpty) item,
        },
        selectedProviderId:
            (rawProvider == null || rawProvider.isEmpty) ? null : rawProvider,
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
