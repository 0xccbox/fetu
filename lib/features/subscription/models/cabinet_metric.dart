/// Плитки и статус дашборда кабинета (`cabinet.status`, `cabinet.metrics[]`).
library;

import 'package:meta/meta.dart';

import '../../../core/constants/cabinet_constants.dart';
import 'cabinet_text.dart';

/// Тон оформления: приложение само подбирает цвет, hex от провайдера не нужен.
enum CabinetTone {
  /// Нейтральный (по умолчанию).
  neutral,

  /// Информационный.
  info,

  /// Успех / активно.
  success,

  /// Предупреждение.
  warning,

  /// Ошибка / проблема.
  danger;

  /// Разбирает тон; неизвестное значение превращается в [fallback].
  static CabinetTone parse(Object? raw, {CabinetTone fallback = neutral}) {
    if (raw is! String) return fallback;
    final name = raw.trim().toLowerCase();
    if (!CabinetConstants.tones.contains(name)) return fallback;
    return CabinetTone.values.byName(name);
  }
}

/// Статус аккаунта (`active`, `expired`, …) с подписью и тоном.
@immutable
class CabinetStatus {
  /// Создаёт статус.
  const CabinetStatus({required this.code, this.label, required this.tone});

  /// Машинный код статуса.
  final String code;

  /// Подпись для пользователя (если нет — приложение переведёт известный код).
  final LocalizedText? label;

  /// Тон оформления.
  final CabinetTone tone;

  /// Разбирает блок; `null`, если нет ни кода, ни подписи.
  static CabinetStatus? fromJson(Object? raw) {
    if (raw is String) raw = {'code': raw};
    if (raw is! Map) return null;
    final label = LocalizedText.parse(
      raw['label'],
      maxLength: CabinetConstants.maxLabelLength,
    );
    final code = CabinetTextSanitizer.cleanId(
          raw['code'],
          maxLength: CabinetConstants.maxIdLength,
        ) ??
        '';
    if (code.isEmpty && label == null) return null;
    return CabinetStatus(
      code: code.toLowerCase(),
      label: label,
      tone: CabinetTone.parse(raw['tone'], fallback: toneForCode(code)),
    );
  }

  /// Тон по умолчанию для известных кодов.
  static CabinetTone toneForCode(String code) => switch (code.toLowerCase()) {
        'active' || 'ok' || 'paid' => CabinetTone.success,
        'trial' || 'pending' => CabinetTone.info,
        'limited' || 'expiring' || 'grace' => CabinetTone.warning,
        'expired' ||
        'disabled' ||
        'blocked' ||
        'suspended' ||
        'banned' =>
          CabinetTone.danger,
        _ => CabinetTone.neutral,
      };

  /// JSON-форма.
  Map<String, dynamic> toJson() => {
        if (code.isNotEmpty) 'code': code,
        if (label != null) 'label': label!.toJson(),
        'tone': tone.name,
      };
}

/// Тип плитки.
enum CabinetMetricType {
  /// Трафик: `used_bytes`, `limit_bytes` (0 — безлимит), `reset_at`.
  traffic,

  /// Устройства: `used`, `limit` (0 — без лимита).
  devices,

  /// Дата: `value` в ISO 8601.
  date,

  /// Произвольный текст: `value`.
  text,
}

/// Плитка дашборда.
@immutable
class CabinetMetric {
  /// Создаёт плитку.
  const CabinetMetric({
    required this.id,
    required this.type,
    this.label,
    this.value,
    this.icon,
    this.tone = CabinetTone.neutral,
    this.used = 0,
    this.limit = 0,
    this.date,
    this.resetAt,
    this.copyValue,
    this.hint,
    this.nodeIds = const <String>[],
  });

  /// Идентификатор (уникален в блоке).
  final String id;

  /// Тип.
  final CabinetMetricType type;

  /// Подпись («Баланс», «Действует до»).
  final LocalizedText? label;

  /// Значение для типа `text`.
  final LocalizedText? value;

  /// Имя иконки из каталога (`wallet`, `calendar`, …).
  final String? icon;

  /// Тон оформления значения.
  final CabinetTone tone;

  /// Использовано: байты для трафика, штуки для устройств.
  final int used;

  /// Лимит (0 — без лимита).
  final int limit;

  /// Дата для типа `date`.
  final DateTime? date;

  /// Дата сброса трафика.
  final DateTime? resetAt;

  /// Значение, которое копируется по нажатию (реферальный код, ID).
  final String? copyValue;

  /// Короткое пояснение под плиткой («Для серверов с отдельным лимитом»).
  final LocalizedText? hint;

  /// Узлы подписки, на которые распространяется этот лимит трафика
  /// (отдельная группа серверов, «волшебные серверы»). Пусто — общий трафик тарифа.
  final List<String> nodeIds;

  /// Лимит исчерпан (только для трафика с лимитом).
  bool get isExhausted =>
      type == CabinetMetricType.traffic && limit > 0 && used >= limit;

  /// Осталось байт (только для трафика с лимитом), иначе `null`.
  int? get remaining => type == CabinetMetricType.traffic && limit > 0
      ? (limit - used).clamp(0, limit)
      : null;

  /// Доля использования (0..1); без лимита — 0.
  double get usedFraction =>
      limit <= 0 ? 0 : (used / limit).clamp(0.0, 1.0).toDouble();

  /// Разбирает плитку; `null` для неподдерживаемого или пустого описания.
  static CabinetMetric? fromJson(Object? raw, int index) {
    if (raw is! Map) return null;
    final type = switch (raw['type']) {
      'traffic' => CabinetMetricType.traffic,
      'devices' => CabinetMetricType.devices,
      'date' => CabinetMetricType.date,
      'text' => CabinetMetricType.text,
      _ => null,
    };
    if (type == null) return null;
    final id = CabinetTextSanitizer.cleanId(
          raw['id'],
          maxLength: CabinetConstants.maxIdLength,
        ) ??
        '${type.name}-$index';
    final label = LocalizedText.parse(
      raw['label'],
      maxLength: CabinetConstants.maxLabelLength,
    );
    final tone = CabinetTone.parse(raw['tone']);
    final icon = CabinetTextSanitizer.cleanId(raw['icon'], maxLength: 32);
    final hint = LocalizedText.parse(
      raw['hint'],
      maxLength: CabinetConstants.maxValueLength,
    );

    switch (type) {
      case CabinetMetricType.traffic:
        return CabinetMetric(
          id: id,
          type: type,
          label: label,
          icon: icon,
          tone: tone,
          used: _count(raw['used_bytes']),
          limit: _count(raw['limit_bytes']),
          resetAt: CabinetTextSanitizer.date(raw['reset_at']),
          hint: hint,
          nodeIds: _nodeIds(raw['node_ids']),
        );
      case CabinetMetricType.devices:
        return CabinetMetric(
          id: id,
          type: type,
          label: label,
          icon: icon,
          tone: tone,
          used: _count(raw['used']),
          limit: _count(raw['limit']),
          hint: hint,
        );
      case CabinetMetricType.date:
        final date = CabinetTextSanitizer.date(raw['value']);
        if (date == null) return null;
        return CabinetMetric(
          id: id,
          type: type,
          label: label,
          icon: icon,
          tone: tone,
          date: date,
          hint: hint,
        );
      case CabinetMetricType.text:
        final value = LocalizedText.parse(
          raw['value'],
          maxLength: CabinetConstants.maxValueLength,
        );
        if (value == null) return null;
        return CabinetMetric(
          id: id,
          type: type,
          label: label,
          value: value,
          icon: icon,
          tone: tone,
          copyValue: CabinetTextSanitizer.clean(
            raw['copy_value'],
            maxLength: CabinetConstants.maxValueLength,
          ),
          hint: hint,
        );
    }
  }

  /// Список id узлов: уникальные безопасные идентификаторы, не более 50.
  static List<String> _nodeIds(Object? raw) {
    if (raw is! List) return const <String>[];
    final result = <String>{};
    for (final item in raw) {
      if (result.length >= CabinetConstants.maxQuotaNodes) break;
      final id = CabinetTextSanitizer.cleanId(
        item,
        maxLength: CabinetConstants.maxIdLength,
      );
      if (id != null) result.add(id);
    }
    return List.unmodifiable(result);
  }

  static int _count(Object? raw) {
    if (raw is! num || !raw.isFinite || raw < 0) return 0;
    return raw.toInt();
  }

  /// JSON-форма.
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        if (label != null) 'label': label!.toJson(),
        if (icon != null) 'icon': icon,
        if (tone != CabinetTone.neutral) 'tone': tone.name,
        if (hint != null) 'hint': hint!.toJson(),
        ...switch (type) {
          CabinetMetricType.traffic => {
              'used_bytes': used,
              'limit_bytes': limit,
              if (resetAt != null) 'reset_at': resetAt!.toIso8601String(),
              if (nodeIds.isNotEmpty) 'node_ids': nodeIds,
            },
          CabinetMetricType.devices => {'used': used, 'limit': limit},
          CabinetMetricType.date => {'value': date!.toIso8601String()},
          CabinetMetricType.text => {
              'value': value!.toJson(),
              if (copyValue != null) 'copy_value': copyValue,
            },
        },
      };
}
