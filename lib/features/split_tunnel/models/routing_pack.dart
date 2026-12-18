/// Иммутабельная модель пакета маршрутизации (Fetu Routing Pack).
///
/// Объединяет метаданные для пользователя (название, регион, категория)
/// и технические источники для ядра: список зеркал `.srs` (правило 32)
/// и/или компактные инлайн-правила.
library;

import 'package:meta/meta.dart';

import 'rule_action.dart';
import 'rule_set_source_spec.dart';
import 'split_rule.dart';

/// Происхождение пакета маршрутизации.
enum RoutingPackSource {
  /// Встроенный / глобальный каталог Fetu (работает с любой подпиской).
  catalog,

  /// Пакет, переданный VPN-провайдером внутри подписки.
  provider,

  /// Пользовательский `.srs`-источник по HTTPS-ссылке.
  custom,
}

/// Категория пакета для группировки в UI.
enum RoutingPackCategory {
  /// Местные ресурсы выбранной страны (банки, госсервисы, маркетплейсы).
  regionalDirect,

  /// Недоступные напрямую ресурсы / реестр провайдера.
  unblockProxy,

  /// Глобальные сервисы (AI, стриминг, соцсети).
  globalService,

  /// Защита и приватность (реклама, трекеры, фишинг).
  privacyBlock,
}

/// Статус кэша `.srs` для пакета (для отображения в интерфейсе).
enum PackSyncStatus {
  /// Пакет не требует скачивания (только инлайн-правила).
  inlineOnly,

  /// Ожидает загрузки (при необходимости докачается через VPN).
  pending,

  /// Актуальный `.srs` готов на диске.
  ready,

  /// Используется Last-Known-Good кэш после сетевого сбоя.
  lkgFallback,

  /// Не удалось скачать (нет ни сети, ни кэша).
  failed,
}

/// Иммутабельный пакет правил маршрутизации.
@immutable
class RoutingPack {
  /// Создаёт пакет маршрутизации.
  const RoutingPack({
    required this.id,
    required this.action,
    required this.category,
    required this.source,
    this.regionCode = 'GLOBAL',
    this.title,
    this.description,
    this.ruleSetUrls = const <String>[],
    this.ruleSetSources = const <RuleSetSourceSpec>[],
    this.sha256,
    this.maxSizeKb,
    this.inlineRules = const <SplitRule>[],
    this.enabledByDefault = false,
    this.optional = true,
    this.isIpOnly = false,
  });

  /// Стабильный идентификатор (например, `pack:region:RU` или `provider:antizapret`).
  final String id;

  /// Действие маршрутизации для совпавшего трафика.
  final RuleAction action;

  /// Категория пакета.
  final RoutingPackCategory category;

  /// Источник пакета (каталог Fetu, подписка провайдера или свой URL).
  final RoutingPackSource source;

  /// Код региона (`RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE` или `GLOBAL`).
  final String regionCode;

  /// Пользовательское название от провайдера (если null — UI берёт из l10n по [id]).
  final String? title;

  /// Краткое описание от провайдера (если null — UI берёт из l10n по [id]).
  final String? description;

  /// Упорядоченный список URL-зеркал для скачивания одного `.srs` (основной + backup_urls).
  final List<String> ruleSetUrls;

  /// Список отдельных `.srs`-геофайлов, входящих в этот логический пакет.
  final List<RuleSetSourceSpec> ruleSetSources;

  /// Ожидаемый sha256 для `.srs` (опционально).
  final String? sha256;

  /// Индивидуальный лимит размера `.srs` в КБ (ограничивается hard-лимитом).
  final int? maxSizeKb;

  /// Компактные инлайн-правила пакета (fallback офлайн или лёгкий набор).
  final List<SplitRule> inlineRules;

  /// Рекомендован ли к включению по умолчанию.
  final bool enabledByDefault;

  /// Можно ли безопасно запустить туннель без этого `.srs` при ошибке сети.
  final bool optional;

  /// Содержит ли `.srs`-набор пакета только IP/CIDR-правила.
  final bool isIpOnly;

  /// Все `.srs`-источники пакета (учитывает и [ruleSetSources], и одиночный [ruleSetUrls]).
  List<RuleSetSourceSpec> get effectiveRuleSetSources {
    if (ruleSetSources.isNotEmpty) return ruleSetSources;
    if (ruleSetUrls.isEmpty) return const <RuleSetSourceSpec>[];
    return [
      RuleSetSourceSpec(
        id: id,
        packId: id,
        urls: ruleSetUrls,
        action: action,
        sha256: sha256,
        maxSizeKb: maxSizeKb,
        isIpOnly: isIpOnly,
      ),
    ];
  }

  /// Использует ли пакет хотя бы один внешний бинарный `.srs`-набор.
  bool get hasRemoteRuleSet =>
      ruleSetUrls.isNotEmpty || ruleSetSources.isNotEmpty;

  /// Является ли пакет привязанным к конкретной стране.
  bool get isRegional => regionCode != 'GLOBAL';

  /// Тег для `route.rule_set` в конфигурации sing-box.
  String get ruleSetTag => id.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
}
