/// Дескриптор удалённого бинарного `.srs`-источника и результат пакетной синхронизации.
///
/// Позволяет одному логическому [RoutingPack] (например, «Местные сайты и банки»
/// или «Недоступные напрямую ресурсы») объединять доменный и IP-геофайлы с зеркалами.
library;

import 'package:meta/meta.dart';

import '../../connection/models/local_rule_set_ref.dart';
import 'routing_pack.dart';
import 'rule_action.dart';

/// Описание одного `.srs`-файла (основной URL + зеркала) внутри пакета.
@immutable
class RuleSetSourceSpec {
  /// Создаёт описание источника `.srs`.
  const RuleSetSourceSpec({
    required this.id,
    required this.packId,
    required this.urls,
    required this.action,
    this.sha256,
    this.maxSizeKb,
    this.isIpOnly = false,
  });

  /// Уникальный идентификатор кэша и тег `rule_set` в `sing-box`.
  final String id;

  /// Идентификатор родительского [RoutingPack].
  final String packId;

  /// Упорядоченный список HTTPS-URL (основной + зеркала).
  final List<String> urls;

  /// Действие маршрутизации для совпавшего трафика.
  final RuleAction action;

  /// Ожидаемая контрольная сумма sha256 (опционально).
  final String? sha256;

  /// Лимит размера `.srs` в килобайтах (ограничивается hard-лимитом).
  final int? maxSizeKb;

  /// Содержит ли `.srs` только IP/CIDR-правила (нельзя передавать в `dns.rules`).
  final bool isIpOnly;

  /// Основной URL скачивания.
  String get primaryUrl => urls.isEmpty ? '' : urls.first;

  /// Резервные зеркала.
  List<String> get backupUrls =>
      urls.length <= 1 ? const <String>[] : urls.sublist(1);
}

/// Результат синхронизации каталожных и пользовательских `.srs`-наборов.
@immutable
class RuleSetBatchSyncResult {
  /// Создаёт результат синхронизации.
  const RuleSetBatchSyncResult({
    this.ruleSetRefs = const <String, LocalRuleSetRef>{},
    this.statuses = const <String, PackSyncStatus>{},
    this.sizesKb = const <String, int>{},
    this.hasPendingRetries = false,
  });

  /// Пустой результат.
  static const RuleSetBatchSyncResult empty = RuleSetBatchSyncResult();

  /// Локальные ссылки на готовые `.srs`-файлы (ключ — [RuleSetSourceSpec.id]).
  final Map<String, LocalRuleSetRef> ruleSetRefs;

  /// Статусы загрузки (ключ — [RuleSetSourceSpec.id]).
  final Map<String, PackSyncStatus> statuses;

  /// Размеры кэшированных файлов в килобайтах (ключ — [RuleSetSourceSpec.id]).
  final Map<String, int> sizesKb;

  /// Есть ли наборы, которые стоит докачать после подключения VPN.
  final bool hasPendingRetries;
}
