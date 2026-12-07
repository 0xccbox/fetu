/// Дашборд кабинета: единая модель экрана профиля (`cabinet`, schema 1).
///
/// Провайдер описывает, ЧТО показать (статус, плитки, сообщения, ярлыки,
/// кнопки), приложение само решает, КАК это нарисовать. Любой элемент с
/// ошибкой молча отбрасывается, остальные остаются: кривой блок не ломает
/// подписку.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/cabinet_constants.dart';
import 'cabinet_api_config.dart';
import 'cabinet_content.dart';
import 'cabinet_metric.dart';
import 'cabinet_text.dart';

/// Иммутабельный дашборд профиля.
@immutable
class CabinetDashboard {
  /// Создаёт дашборд.
  const CabinetDashboard({
    this.schema = CabinetConstants.supportedSchema,
    this.title,
    this.status,
    this.expireAt,
    this.metrics = const <CabinetMetric>[],
    this.messages = const <CabinetMessage>[],
    this.links = const <CabinetLink>[],
    this.actions = const <CabinetAction>[],
    this.api,
  });

  /// Версия схемы блока.
  final int schema;

  /// Заголовок плашки (название тарифа или устройства).
  final LocalizedText? title;

  /// Статус аккаунта.
  final CabinetStatus? status;

  /// Дата окончания подписки.
  final DateTime? expireAt;

  /// Плитки.
  final List<CabinetMetric> metrics;

  /// Сообщения провайдера.
  final List<CabinetMessage> messages;

  /// Ярлыки-ссылки.
  final List<CabinetLink> links;

  /// Кнопки-действия.
  final List<CabinetAction> actions;

  /// Cabinet API (управление), если заявлен.
  final CabinetApiConfig? api;

  /// Нет ни одного элемента для показа.
  bool get isEmpty =>
      title == null &&
      status == null &&
      expireAt == null &&
      metrics.isEmpty &&
      messages.isEmpty &&
      links.isEmpty &&
      actions.isEmpty;

  /// Актуальные сообщения для [placement] (`home` или `profile`).
  List<CabinetMessage> messagesFor(String placement) => [
        for (final m in messages)
          if (m.isFor(placement) && !m.isExpired) m,
      ];

  /// Разбирает блок `cabinet`; `null`, если после очистки ничего не осталось.
  static CabinetDashboard? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final schema = raw['schema'];
    // Более новая схема читается «как получится»: поля только добавляются.
    final schemaVersion = schema is num ? schema.toInt() : 1;

    final dashboard = CabinetDashboard(
      schema: schemaVersion,
      title: LocalizedText.parse(
        raw['title'],
        maxLength: CabinetConstants.maxLabelLength,
      ),
      status: CabinetStatus.fromJson(raw['status']),
      expireAt: CabinetTextSanitizer.date(raw['expire_at']),
      metrics: _items(
        raw['metrics'],
        CabinetConstants.maxMetrics,
        CabinetMetric.fromJson,
        (m) => m.id,
      ),
      messages: _items(
        raw['messages'],
        CabinetConstants.maxMessages,
        CabinetMessage.fromJson,
        (m) => m.id,
      ),
      links: _links(raw['links']),
      actions: _items(
        raw['actions'],
        CabinetConstants.maxActions,
        CabinetAction.fromJson,
        (a) => a.id,
      ),
      api: CabinetApiConfig.fromJson(raw['api']),
    );
    return dashboard.isEmpty && dashboard.api == null ? null : dashboard;
  }

  /// Разбирает список с лимитом и дедупликацией по идентификатору.
  static List<T> _items<T>(
    Object? raw,
    int max,
    T? Function(Object?, int) parse,
    String Function(T) idOf,
  ) {
    if (raw is! List) return const [];
    final seen = <String>{};
    final result = <T>[];
    for (var i = 0; i < raw.length && result.length < max; i++) {
      final item = parse(raw[i], i);
      if (item != null && seen.add(idOf(item))) result.add(item);
    }
    return List.unmodifiable(result);
  }

  /// Ярлыки: дополнительно убираются дубли одного и того же адреса.
  static List<CabinetLink> _links(Object? raw) {
    final seenUrls = <String>{};
    return List.unmodifiable([
      for (final link in _items(
        raw,
        CabinetConstants.maxLinks,
        CabinetLink.fromJson,
        (l) => l.id,
      ))
        if (seenUrls.add(link.url.toLowerCase().replaceAll(RegExp(r'/+$'), '')))
          link,
    ]);
  }

  /// JSON-форма (для сохранения подписки).
  Map<String, dynamic> toJson() => {
        'schema': schema,
        if (title != null) 'title': title!.toJson(),
        if (status != null) 'status': status!.toJson(),
        if (expireAt != null) 'expire_at': expireAt!.toIso8601String(),
        'metrics': [for (final m in metrics) m.toJson()],
        'messages': [for (final m in messages) m.toJson()],
        'links': [for (final l in links) l.toJson()],
        'actions': [for (final a in actions) a.toJson()],
        if (api != null) 'api': api!.toJson(),
      };
}
