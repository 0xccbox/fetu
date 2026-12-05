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
    this.protocolRttsMs = const <String, int>{},
    this.relayId,
    this.relayRttMs,
    this.loadPercent,
    this.reachable,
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

  /// Задержки по доступным TCP-протоколам узла (`protocol -> ms`).
  final Map<String, int> protocolRttsMs;

  /// Рекомендованный/активный входной релей каскада для этого узла.
  final String? relayId;

  /// Задержка до входного релея каскада (мс), если замерена.
  final int? relayRttMs;

  /// Известная нагрузка узла (0..100%), если указана в подписке.
  final double? loadPercent;

  /// Доступен ли узел с устройства клиента.
  final bool? reachable;

  /// Сериализует кандидата в JSON запроса.
  Map<String, dynamic> toJson() => {
        'id': id,
        'host': host,
        if (country != null && country!.isNotEmpty) 'country': country,
        if (protocols.isNotEmpty) 'protocols': protocols,
        if (rttMs != null) 'rtt_ms': rttMs,
        if (protocolRttsMs.isNotEmpty) 'protocol_rtts_ms': protocolRttsMs,
        if (relayId != null && relayId!.isNotEmpty) 'relay_id': relayId,
        if (relayRttMs != null) 'relay_rtt_ms': relayRttMs,
        if (loadPercent != null) 'load_percent': loadPercent,
        if (reachable != null) 'reachable': reachable,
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
    this.currentServerId,
    this.currentProtocol,
    this.currentRelayId,
    this.blockedProtocols = const <String>[],
    this.platform,
    this.timeout,
    this.cacheTtl,
    this.bypassCache = false,
  });

  /// Endpoint провайдера (`features.smart_selection.url`).
  final String url;

  /// Кандидаты со стороны клиента.
  final List<SmartSelectCandidate> candidates;

  /// Тип сети (`wifi`, `cellular`, `ethernet`, `other`) — без адресов.
  final String networkKind;

  /// Версия приложения для статистики провайдера.
  final String appVersion;

  /// Текущий активный сервер клиента (если уже подключён).
  final String? currentServerId;

  /// Текущий протокол клиента (если подключён).
  final String? currentProtocol;

  /// Текущий каскадный релей (если подключён через каскад).
  final String? currentRelayId;

  /// Протоколы с недавними сбоями в этой сети (обезличенно).
  final List<String> blockedProtocols;

  /// Платформа ОС (`android`, `windows`, `ios`, `linux`, `macos`).
  final String? platform;

  /// Переопределение HTTP-таймаута из конфигурации подписки.
  final Duration? timeout;

  /// Fallback TTL кэша из конфигурации подписки (если ответ без `ttl_sec`).
  final Duration? cacheTtl;

  /// Принудительно обойти клиентский кэш (например, при повторном ручном тапе).
  final bool bypassCache;

  /// Сериализует запрос в JSON тела POST.
  Map<String, dynamic> toJson() => {
        'candidates': [for (final candidate in candidates) candidate.toJson()],
        if (currentServerId != null && currentServerId!.isNotEmpty)
          'current': {
            'server_id': currentServerId,
            if (currentProtocol != null) 'protocol': currentProtocol,
            if (currentRelayId != null) 'relay_id': currentRelayId,
          },
        'network': {
          'kind': networkKind,
          if (blockedProtocols.isNotEmpty)
            'blocked_protocols': blockedProtocols,
        },
        'app': {
          'version': appVersion,
          if (platform != null && platform!.isNotEmpty) 'platform': platform,
        },
      };
}

/// Ответ API умного выбора.
@immutable
class SmartSelectApiResponse {
  /// Создаёт ответ.
  const SmartSelectApiResponse({
    required this.serverId,
    this.protocol,
    this.relayId,
    this.reasonText,
    this.ttl,
    this.nodeLoads = const <String, double>{},
  });

  /// Рекомендованный узел — обязан быть одним из кандидатов запроса.
  final String serverId;

  /// Подсказка канала (имя ProtocolType); не приказ — клиент вправе
  /// отступить, если канал заблокирован.
  final String? protocol;

  /// Подсказка входного релея каскада (`cascade.relays[].id`).
  final String? relayId;

  /// Человекочитаемая причина («Свободнее на 40%») для подписи кнопки.
  final String? reasonText;

  /// Время жизни рекомендации.
  final Duration? ttl;

  /// Опциональная карта загрузки узлов от балансировщика (`server_id -> 0..100%`),
  /// используемая клиентом при fallback-ранжировании или отображении.
  final Map<String, double> nodeLoads;

  /// Разбирает ответ провайдера (POST и старый GET-формат).
  ///
  /// Повреждённые поля пропускаются; `server_id` может быть пустым, если
  /// провайдер вернул только карту загрузок `node_loads`.
  factory SmartSelectApiResponse.fromJson(Map<String, dynamic> json) {
    final serverId = (json['server_id'] as String? ?? '').trim();
    final rawLoads = json['node_loads'];
    final loads = <String, double>{};
    if (rawLoads is Map) {
      for (final entry in rawLoads.entries) {
        if (entry.key is String && entry.value is num) {
          loads[entry.key as String] =
              (entry.value as num).toDouble().clamp(0.0, 100.0);
        }
      }
    }
    final ttlSeconds = (json['ttl_sec'] as num?)?.toInt();
    final ttl = ttlSeconds == null
        ? null
        : Duration(seconds: ttlSeconds < 0 ? 0 : ttlSeconds);
    if (serverId.isEmpty && loads.isEmpty) {
      return const SmartSelectApiResponse(serverId: '');
    }
    return SmartSelectApiResponse(
      serverId: serverId,
      protocol: (json['protocol'] as String?)?.trim(),
      relayId: (json['relay_id'] as String?)?.trim(),
      reasonText:
          (json['reason_text'] as String? ?? json['reason'] as String?)?.trim(),
      ttl: ttl,
      nodeLoads: Map.unmodifiable(loads),
    );
  }

  /// Валиден ли ответ (есть рекомендованный узел).
  bool get hasServer => serverId.isNotEmpty;
}
