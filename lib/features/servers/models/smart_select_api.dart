/// Модель обмена с API умного выбора провайдера (контракт v2.1).
///
/// Запрос (POST): список кандидатов с замерами и обезличенный тип сети;
/// ответ: рекомендованный `server_id`, опциональная подсказка протокола,
/// человекочитаемая причина и TTL кэша. Подробности —
/// `docs/reference/УМНЫЙ_ВЫБОР_СЕРВЕРА.md`.
library;

import 'package:meta/meta.dart';

/// Один кандидат запроса: узел с его каналами и замером.
@immutable
class SmartSelectCandidate {
  /// Создаёт описание кандидата.
  const SmartSelectCandidate({
    required this.id,
    required this.host,
    this.country,
    this.protocols = const <String>[],
    this.rttMs,
  });

  /// Идентификатор узла из подписки (стабильный).
  final String id;

  /// Адрес входа узла (данные самого провайдера, не логируются).
  final String host;

  /// Код страны узла.
  final String? country;

  /// Поддерживаемые каналы узла (имена ProtocolType).
  final List<String> protocols;

  /// Свежий замер задержки (мс), если есть.
  final int? rttMs;

  /// Сериализует кандидата в JSON запроса.
  Map<String, dynamic> toJson() => {
        'id': id,
        'host': host,
        if (country != null && country!.isNotEmpty) 'country': country,
        if (protocols.isNotEmpty) 'protocols': protocols,
        if (rttMs != null) 'rtt_ms': rttMs,
      };
}

/// Запрос умного выбора: кандидаты + обезличенный контекст клиента.
@immutable
class SmartSelectApiRequest {
  /// Создаёт запрос.
  const SmartSelectApiRequest({
    required this.url,
    required this.candidates,
    required this.networkKind,
    required this.appVersion,
  });

  /// Endpoint провайдера (`features.smart_selection.url`).
  final String url;

  /// Кандидаты со стороны клиента.
  final List<SmartSelectCandidate> candidates;

  /// Тип сети (`wifi`, `cellular`, `ethernet`, `other`) — без адресов.
  final String networkKind;

  /// Версия приложения для статистики провайдера.
  final String appVersion;

  /// Сериализует запрос в JSON тела POST.
  Map<String, dynamic> toJson() => {
        'candidates': [for (final candidate in candidates) candidate.toJson()],
        'network': {'kind': networkKind},
        'app': {'version': appVersion},
      };
}

/// Ответ API умного выбора.
@immutable
class SmartSelectApiResponse {
  /// Создаёт ответ.
  const SmartSelectApiResponse({
    required this.serverId,
    this.protocol,
    this.reasonText,
    this.ttl,
  });

  /// Рекомендованный узел — обязан быть одним из кандидатов запроса.
  final String serverId;

  /// Подсказка канала (имя ProtocolType); не приказ — клиент вправе
  /// отступить, если канал заблокирован.
  final String? protocol;

  /// Человекочитаемая причина («Свободнее на 40%») для подписи кнопки.
  final String? reasonText;

  /// Время жизни рекомендации.
  final Duration? ttl;

  /// Разбирает ответ провайдера (POST и старый GET-формат).
  ///
  /// Повреждённые поля пропускаются; `server_id` обязателен. `ttl_sec: 0`
  /// означает «не кэшировать» (явный запрет провайдера), отсутствие поля —
  /// TTL по умолчанию клиента.
  factory SmartSelectApiResponse.fromJson(Map<String, dynamic> json) {
    final serverId = (json['server_id'] as String? ?? '').trim();
    if (serverId.isEmpty) return const SmartSelectApiResponse(serverId: '');
    final ttlSeconds = (json['ttl_sec'] as num?)?.toInt();
    return SmartSelectApiResponse(
      serverId: serverId,
      protocol: (json['protocol'] as String?)?.trim(),
      reasonText:
          (json['reason_text'] as String? ?? json['reason'] as String?)?.trim(),
      ttl: ttlSeconds == null
          ? null
          : Duration(seconds: ttlSeconds < 0 ? 0 : ttlSeconds),
    );
  }

  /// Валиден ли ответ (есть рекомендованный узел).
  bool get hasServer => serverId.isNotEmpty;
}
