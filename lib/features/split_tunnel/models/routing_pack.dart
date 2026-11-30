/// Иммутабельная модель пакета маршрутизации (Fetu Routing Pack).
///
/// Объединяет метаданные для пользователя (название, регион, категория)
/// и технические источники для ядра: список зеркал `.srs` (правило 32)
/// и/или компактные инлайн-правила.
library;

import 'package:meta/meta.dart';

import 'rule_action.dart';
import 'split_rule.dart';

/// Происхождение пакета маршрутизации.
enum RoutingPackSource {
  /// Встроенный / глобальный каталог Fetu (работает с любой подпиской).
  catalog,

  /// Пакет, переданный VPN-провайдером внутри подписки.
  provider,
}

/// Категория пакета для группировки в UI.
enum RoutingPackCategory {
  /// Местные ресурсы выбранной страны (банки, госсервисы, маркетплейсы).
  regionalDirect,

  /// Обход блокировок / реестр провайдера.
  unblockProxy,

  /// Глобальные сервисы (AI, стриминг, соцсети).
  globalService,

  /// Защита и приватность (реклама, трекеры, фишинг).
  privacyBlock,
}

/// Статус кэша `.srs` для пакета (для отображения в расширенном режиме).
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
    this.sha256,
    this.maxSizeKb,
    this.inlineRules = const <SplitRule>[],
    this.enabledByDefault = false,
    this.optional = true,
  });

  /// Стабильный идентификатор (например, `pack:region:RU` или `provider:antizapret`).
  final String id;

  /// Действие маршрутизации для совпавшего трафика.
  final RuleAction action;

  /// Категория пакета.
  final RoutingPackCategory category;

  /// Источник пакета (каталог Fetu или подписка провайдера).
  final RoutingPackSource source;

  /// Код региона (`RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE` или `GLOBAL`).
  final String regionCode;

  /// Пользовательское название от провайдера (если null — UI берёт из l10n по [id]).
  final String? title;

  /// Краткое описание от провайдера (если null — UI берёт из l10n по [id]).
  final String? description;

  /// Упорядоченный список URL-зеркал для скачивания `.srs` (основной + backup_urls).
  final List<String> ruleSetUrls;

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

  /// Использует ли пакет внешний бинарный `.srs`-набор.
  bool get hasRemoteRuleSet => ruleSetUrls.isNotEmpty;

  /// Является ли пакет привязанным к конкретной стране.
  bool get isRegional => regionCode != 'GLOBAL';

  /// Тег для `route.rule_set` в конфигурации sing-box.
  String get ruleSetTag => id.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
}
