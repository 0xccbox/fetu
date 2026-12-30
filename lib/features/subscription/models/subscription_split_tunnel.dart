/// Split Tunneling-блок подписки (`features.split_tunnel`) и его
/// трансляция в правила ФАЗЫ 8 и пакеты маршрутизации [RoutingPack].
library;

import 'package:meta/meta.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../core/constants/subscription_constants.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/models/routing_pack.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/models/rule_type.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../../split_tunnel/services/domain_matcher.dart';

/// Правило провайдера из подписки (до нормализации).
@immutable
class SubscriptionSplitRule {
  /// Создаёт правило провайдера.
  const SubscriptionSplitRule({
    required this.type,
    required this.patterns,
    required this.action,
    this.name,
  });

  /// Сырой тип правила из контракта.
  final String type;

  /// Паттерны правила.
  final List<String> patterns;

  /// Действие.
  final RuleAction action;

  /// Человекочитаемое имя (не используется в конфиге).
  final String? name;

  /// Маппинг контрактного типа на [RuleType]; null — не поддерживается.
  static RuleType? _mapType(String raw) => switch (raw) {
        'domain_suffix' => RuleType.domainSuffix,
        'domain_keyword' => RuleType.domainKeyword,
        'domain_exact' || 'domain' => RuleType.domain,
        'ip_cidr' => RuleType.ipCidr,
        'geoip' => RuleType.geoip,
        'process' || 'package_name' => RuleType.app,
        _ => null,
      };

  /// Восстанавливает правило из JSON.
  factory SubscriptionSplitRule.fromJson(Map<String, dynamic> json) {
    final rawPatterns = json['patterns'];
    return SubscriptionSplitRule(
      type: json['type'] is String
          ? (json['type'] as String).trim().toLowerCase()
          : '',
      patterns: List.unmodifiable([
        if (rawPatterns is List)
          for (final pattern in rawPatterns)
            if (pattern is String && pattern.trim().isNotEmpty) pattern.trim(),
      ]),
      action: RuleAction.fromName(
        json['action'] is String ? json['action'] as String : null,
      ),
      name: json['name'] is String ? json['name'] as String : null,
    );
  }

  /// Сериализует правило в JSON.
  Map<String, dynamic> toJson() => {
        if (name != null) 'name': name,
        'type': type,
        'patterns': patterns,
        'action': action.name,
      };
}

/// Описание внешнего бинарного `.srs`-набора правил провайдера.
///
/// Поддерживает резервные зеркала (`backup_urls` / `mirrors`), метаданные
/// для UI (`name`, `description`, `region`) и лимиты безопасности (`max_size_kb`).
@immutable
class SubscriptionRuleSet {
  /// Создаёт описание rule-set'а.
  const SubscriptionRuleSet({
    required this.id,
    required this.url,
    required this.action,
    this.sha256,
    this.backupUrls = const <String>[],
    this.name,
    this.description,
    this.regionCode = SplitTunnelConstants.globalRegionCode,
    this.enabledByDefault = true,
    this.optional = true,
    this.maxSizeKb,
    this.updateIntervalSec,
    this.isIpOnly = false,
  });

  /// Стабильный идентификатор (используется как тег и имя кэша).
  final String id;

  /// Основной URL скачивания `.srs`-файла.
  final String url;

  /// Резервные зеркала на случай блокировки основного хоста (например GitHub).
  final List<String> backupUrls;

  /// Действие маршрутизации (`proxy` / `direct` / `block`).
  final RuleAction action;

  /// Ожидаемая контрольная сумма sha256 (если задана провайдером).
  final String? sha256;

  /// Человекочитаемое название набора (для карточки-тумблера в UI).
  final String? name;

  /// Краткое описание набора для пользователя.
  final String? description;

  /// Код региона (`RU`, `TR`, `IR`, `CN`, `GLOBAL`).
  final String regionCode;

  /// Включать ли набор по умолчанию при загрузке подписки.
  final bool enabledByDefault;

  /// Можно ли запустить туннель без этого `.srs` при ошибке сети.
  final bool optional;

  /// Лимит размера `.srs` в килобайтах (перекрывается hard-лимитом).
  final int? maxSizeKb;

  /// Рекомендуемый интервал обновления `.srs` в секундах.
  final int? updateIntervalSec;

  /// Явный признак набора, содержащего только IP/CIDR (`geoip` и т.п.).
  final bool isIpOnly;

  /// Копия набора с id [prefix]id — чтобы наборы разных провайдеров с
  /// одинаковыми id не делили кэш, тег sing-box и переключатель в UI.
  SubscriptionRuleSet withIdPrefix(String prefix) {
    if (prefix.isEmpty) return this;
    return SubscriptionRuleSet(
      id: '$prefix$id',
      url: url,
      action: action,
      sha256: sha256,
      backupUrls: backupUrls,
      name: name,
      description: description,
      regionCode: regionCode,
      enabledByDefault: enabledByDefault,
      optional: optional,
      maxSizeKb: maxSizeKb,
      updateIntervalSec: updateIntervalSec,
      isIpOnly: isIpOnly,
    );
  }

  /// Все URL-источники в порядке приоритета (основной + зеркала, без дублей).
  List<String> get allUrls {
    final seen = <String>{};
    final result = <String>[];
    for (final candidate in [url, ...backupUrls]) {
      final trimmed = candidate.trim();
      if (trimmed.isEmpty || !seen.add(trimmed)) continue;
      result.add(trimmed);
      if (result.length >= SubscriptionConstants.srsMaxMirrors) break;
    }
    return List.unmodifiable(result);
  }

  /// Восстанавливает описание из JSON.
  factory SubscriptionRuleSet.fromJson(Map<String, dynamic> json) {
    String text(Object? value) => value is String ? value.trim() : '';
    final rawMirrors = json['backup_urls'] ?? json['mirrors'];
    final backups = <String>[
      if (rawMirrors is List)
        for (final item in rawMirrors)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
    final rawRegionRaw = text(json['region']).isNotEmpty
        ? text(json['region'])
        : text(json['country_code']);
    final rawRegion = (rawRegionRaw.isEmpty
            ? SplitTunnelConstants.globalRegionCode
            : rawRegionRaw)
        .toUpperCase();
    final rawMaxKb = json['max_size_kb'];
    final rawInterval = json['update_interval_sec'];
    final actionRaw = text(json['action']).isNotEmpty
        ? text(json['action'])
        : (text(json['outbound']).isNotEmpty
            ? text(json['outbound'])
            : 'direct');
    return SubscriptionRuleSet(
      id: text(json['id']).isNotEmpty ? text(json['id']) : text(json['tag']),
      url: text(json['url']),
      backupUrls: List.unmodifiable(backups),
      action: RuleAction.fromName(actionRaw),
      sha256: text(json['sha256']).isEmpty ? null : text(json['sha256']),
      name: text(json['name']).isEmpty ? null : text(json['name']),
      description:
          text(json['description']).isEmpty ? null : text(json['description']),
      regionCode:
          rawRegion.isEmpty ? SplitTunnelConstants.globalRegionCode : rawRegion,
      enabledByDefault: json['enabled_by_default'] is bool
          ? json['enabled_by_default'] as bool
          : true,
      optional: json['optional'] is bool ? json['optional'] as bool : true,
      maxSizeKb: rawMaxKb is int && rawMaxKb > 0 ? rawMaxKb : null,
      updateIntervalSec:
          rawInterval is int && rawInterval > 0 ? rawInterval : null,
      isIpOnly: json['is_ip_only'] is bool
          ? json['is_ip_only'] as bool
          : text(json['type']).toLowerCase() == 'geoip',
    );
  }

  /// Сериализует описание в JSON.
  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'action': action.name,
        if (backupUrls.isNotEmpty) 'backup_urls': backupUrls,
        if (sha256 != null && sha256!.isNotEmpty) 'sha256': sha256,
        if (name != null && name!.isNotEmpty) 'name': name,
        if (description != null && description!.isNotEmpty)
          'description': description,
        if (regionCode != SplitTunnelConstants.globalRegionCode)
          'region': regionCode,
        if (!enabledByDefault) 'enabled_by_default': enabledByDefault,
        if (!optional) 'optional': optional,
        if (maxSizeKb != null) 'max_size_kb': maxSizeKb,
        if (updateIntervalSec != null) 'update_interval_sec': updateIntervalSec,
        if (isIpOnly) 'is_ip_only': isIpOnly,
      };
}

/// Блок `features.split_tunnel` подписки.
///
/// Провайдер может передать как простые инлайн-правила, так и `.srs`-пакеты
/// с зеркалами, рекомендуемый режим маршрутизации и регион по умолчанию.
@immutable
class SubscriptionSplitTunnel {
  /// Создаёт блок.
  const SubscriptionSplitTunnel({
    required this.enabled,
    required this.rules,
    this.ruleSets = const <SubscriptionRuleSet>[],
    this.defaultAction = RuleAction.proxy,
    this.defaultMode,
    this.regionCode,
    this.bypassLocalNetwork,
    this.splitDnsEnabled,
  });

  /// Включён ли split tunneling у провайдера.
  final bool enabled;

  /// Правила провайдера.
  final List<SubscriptionSplitRule> rules;

  /// Внешние `.srs`-наборы правил (правило 32).
  final List<SubscriptionRuleSet> ruleSets;

  /// Действие по умолчанию (`proxy` / `direct`).
  final RuleAction defaultAction;

  /// Рекомендуемый провайдером режим маршрутизации (`global`/`smart`/`selective`).
  final RoutingMode? defaultMode;

  /// Рекомендуемый провайдером код региона (`RU`, `TR`, `IR`, `GLOBAL` и т.д.).
  final String? regionCode;

  /// Подсказка провайдера по обходу локальной сети (роутер/принтеры).
  final bool? bypassLocalNetwork;

  /// Подсказка провайдера по включению Split-DNS.
  final bool? splitDnsEnabled;

  /// Восстанавливает блок из JSON.
  factory SubscriptionSplitTunnel.fromJson(Map<String, dynamic> json) {
    String text(Object? value) => value is String ? value.trim() : '';
    final rawMode = text(json['default_mode']).isNotEmpty
        ? text(json['default_mode'])
        : text(json['mode']);
    final rawRegionRaw = text(json['region']).isNotEmpty
        ? text(json['region'])
        : text(json['country_code']);
    final rawRegion = rawRegionRaw.toUpperCase();
    final rawRules = json['rules'];
    final rawSets = json['rule_sets'];
    final rules = <SubscriptionSplitRule>[];
    if (rawRules is List) {
      for (final entry in rawRules) {
        if (entry is Map) {
          try {
            rules.add(
              SubscriptionSplitRule.fromJson(Map<String, dynamic>.from(entry)),
            );
          } on Object {
            continue;
          }
        }
      }
    }
    final ruleSets = <SubscriptionRuleSet>[];
    if (rawSets is List) {
      for (final entry in rawSets) {
        if (entry is! Map) continue;
        final map = Map<String, dynamic>.from(entry);
        final id =
            text(map['id']).isNotEmpty ? text(map['id']) : text(map['tag']);
        if (id.isEmpty || text(map['url']).isEmpty) continue;
        try {
          ruleSets.add(SubscriptionRuleSet.fromJson(map));
        } on Object {
          continue;
        }
      }
    }
    return SubscriptionSplitTunnel(
      enabled: json['enabled'] is bool ? json['enabled'] as bool : false,
      defaultAction: RuleAction.fromName(
        text(json['default_action']).isNotEmpty
            ? text(json['default_action'])
            : 'proxy',
      ),
      defaultMode: rawMode.isNotEmpty ? RoutingMode.fromName(rawMode) : null,
      regionCode: rawRegion.isNotEmpty ? rawRegion : null,
      bypassLocalNetwork: json['bypass_local_network'] is bool
          ? json['bypass_local_network'] as bool
          : null,
      splitDnsEnabled:
          json['split_dns'] is bool ? json['split_dns'] as bool : null,
      rules: List.unmodifiable(rules),
      ruleSets: List.unmodifiable(ruleSets),
    );
  }

  /// Сериализует блок в JSON.
  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'default_action': defaultAction.name,
        if (defaultMode != null) 'default_mode': defaultMode!.wireName,
        if (regionCode != null) 'region': regionCode,
        if (bypassLocalNetwork != null)
          'bypass_local_network': bypassLocalNetwork,
        if (splitDnsEnabled != null) 'split_dns': splitDnsEnabled,
        'rules': [for (final rule in rules) rule.toJson()],
        if (ruleSets.isNotEmpty)
          'rule_sets': [for (final set in ruleSets) set.toJson()],
      };

  /// Транслирует инлайн-правила провайдера в [SplitRule] приложения.
  ///
  /// Id детерминированные (`provider:<type>:<pattern>`), применение
  /// идемпотентно. Неподдерживаемые типы пропускаются. Доменные
  /// паттерны нормализуются (`.ru` → `ru`).
  List<SplitRule> toSplitRules() {
    final result = <SplitRule>[];
    for (final rule in rules) {
      final type = SubscriptionSplitRule._mapType(rule.type);
      if (type == null) continue;

      if (type.isMultiValue) {
        final cleaned = <String>[];
        for (final raw in rule.patterns) {
          final value = raw.trim();
          if (value.isEmpty) continue;
          final normalized = type == RuleType.app || type == RuleType.process
              ? value
              : value.toLowerCase();
          if (!cleaned.contains(normalized)) cleaned.add(normalized);
        }
        if (cleaned.isEmpty) continue;
        result.add(
          SplitRule(
            id: 'provider:${rule.type}:${cleaned.join(',')}',
            type: type,
            pattern: cleaned.join(', '),
            action: rule.action,
            builtin: true,
          ),
        );
      } else {
        for (final pattern in rule.patterns) {
          var normalized = DomainMatcher.normalize(pattern);
          while (normalized.startsWith('*.')) {
            normalized = normalized.substring(2);
          }
          if (normalized.isEmpty) continue;
          result.add(
            SplitRule(
              id: 'provider:${rule.type}:$normalized',
              type: type,
              pattern: normalized,
              action: rule.action,
              builtin: true,
            ),
          );
        }
      }
    }
    return result;
  }

  /// Преобразует `.srs`-наборы и инлайн-правила провайдера в управляемые [RoutingPack].
  ///
  /// Каждый `.srs`-набор становится отдельным пакетом с зеркалами; инлайн-правила
  /// (если есть) объединяются в компактный пакет провайдера `provider:inline_rules`.
  ///
  /// [idPrefix] делает id пакетов уникальными между провайдерами: у основного
  /// провайдера он пустой (совместимо с сохранёнными переключателями).
  List<RoutingPack> toRoutingPacks({String idPrefix = ''}) {
    final packs = <RoutingPack>[];
    for (final original in ruleSets) {
      final set = original.withIdPrefix(idPrefix);
      if (set.id.isEmpty || set.allUrls.isEmpty) continue;
      packs.add(
        RoutingPack(
          id: 'provider:${set.id}',
          title: set.name ?? set.id,
          description: set.description,
          action: set.action,
          category: _categoryForAction(set.action, set.regionCode),
          source: RoutingPackSource.provider,
          regionCode: set.regionCode,
          ruleSetUrls: set.allUrls,
          sha256: set.sha256,
          maxSizeKb: set.maxSizeKb,
          enabledByDefault: set.enabledByDefault,
          optional: set.optional,
          isIpOnly: set.isIpOnly,
        ),
      );
    }

    final inlineRules = toSplitRules();
    if (inlineRules.isNotEmpty) {
      packs.add(
        RoutingPack(
          id: 'provider:${idPrefix}inline_rules',
          action: defaultAction,
          category: RoutingPackCategory.unblockProxy,
          source: RoutingPackSource.provider,
          regionCode: regionCode ?? SplitTunnelConstants.globalRegionCode,
          inlineRules: List.unmodifiable(inlineRules),
          enabledByDefault: enabled,
        ),
      );
    }
    return List.unmodifiable(packs);
  }

  static RoutingPackCategory _categoryForAction(
    RuleAction action,
    String regionCode,
  ) =>
      switch (action) {
        RuleAction.block => RoutingPackCategory.privacyBlock,
        RuleAction.direct => regionCode == SplitTunnelConstants.globalRegionCode
            ? RoutingPackCategory.globalService
            : RoutingPackCategory.regionalDirect,
        RuleAction.proxy => RoutingPackCategory.unblockProxy,
        RuleAction.server => RoutingPackCategory.unblockProxy,
      };
}
