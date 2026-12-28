/// Кодек хранения подписок, санитизации URL и маппинга ошибок.
///
/// Выделен из [SubscriptionController] для соблюдения SRP и лимита строк (AGENTS.md #1).
library;

import 'dart:async';
import 'dart:convert';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../../core/utils/protocol_value_normalizer.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import 'subscription_fetcher.dart';
import 'subscription_parser.dart';
import 'subscription_url_policy.dart';
import 'vpn_subscription_url.dart';

/// Запись подписки, прочитанная из [KeyValueStorage].
class StoredSubscriptionRecord {
  /// Создаёт запись.
  const StoredSubscriptionRecord({
    required this.raw,
    this.url,
    this.fallbackUrls = const <String>[],
    this.lastUpdatedAt,
    this.headerIntervalSeconds,
    this.panelHeaders = const <String, String>{},
    this.signaturePublicKey,
    this.signatureVerified = false,
  });

  /// Основной URL обновления.
  final String? url;

  /// Резервные URL обновления.
  final List<String> fallbackUrls;

  /// Сырой JSON или URI-список подписки.
  final String raw;

  /// Момент последнего успешного скачивания/сохранения подписки.
  final DateTime? lastUpdatedAt;

  /// Интервал обновления из HTTP-заголовка (секунды), если задан.
  final int? headerIntervalSeconds;

  /// Закреплённый Ed25519-ключ подписи (переживает сохранение raw-ответа).
  final String? signaturePublicKey;

  /// Подпись тела подписки была проверена при сохранении записи.
  ///
  /// Только проверенная подпись даёт право хранить зеркала на чужих доменах
  /// и доверять закреплённому ключу.
  final bool signatureVerified;

  /// Безопасные HTTP-заголовки панели (`profile-title`, `subscription-userinfo` и др.).
  final Map<String, String> panelHeaders;
}

/// Утилиты хранения подписок, санитизации URL и маппинга ошибок.
class SubscriptionStorageCodec {
  const SubscriptionStorageCodec._();

  /// Читает сохранённую запись с одним автоповтором при временном сбое Keystore.
  ///
  /// При окончательной неудаче пишет обезличенный код в [CoreEventLog] и
  /// пробрасывает исключение дальше: хранилище никогда не стирается молча.
  static Future<String?> readRawWithRetry(
    KeyValueStorage storage, {
    required String key,
  }) async {
    try {
      return await storage.read(key: key);
    } catch (_) {
      await Future<void>.delayed(SubscriptionConstants.storageReadRetryDelay);
      try {
        return await storage.read(key: key);
      } catch (retryError) {
        final code = retryError is TimeoutException
            ? 'subscription_read_timeout'
            : 'subscription_read_failed';
        CoreEventLog.instance.recordSubsystemIssue(code);
        rethrow;
      }
    }
  }

  /// Читает сохранённую запись подписки из [storage].
  ///
  /// Битый JSON оболочки записи пробрасывает [FormatException]: вызывающий
  /// отличает повреждённую оболочку от ошибок разбора самой подписки.
  static StoredSubscriptionRecord? decodeRecord(String? rawJson) {
    if (rawJson == null || rawJson.isEmpty) return null;
    final record = jsonDecode(rawJson);
    if (record is! Map<String, dynamic>) return null;

    final rawSubscription = record['raw'];
    if (rawSubscription is! String || rawSubscription.isEmpty) return null;

    final savedUrl = record['url'];
    final url =
        savedUrl is String ? VpnSubscriptionUrl.sanitizeUrl(savedUrl) : null;
    final savedFallbacks = record['fallback_urls'];
    final rawLastUpdated = record['last_updated_at'];
    final lastUpdatedAt =
        rawLastUpdated is String ? DateTime.tryParse(rawLastUpdated) : null;
    final rawHeaderInterval = record['header_interval_seconds'];
    final headerInterval =
        rawHeaderInterval is num ? rawHeaderInterval.toInt() : null;
    final rawSignatureKey = record['signature_public_key'];
    final signaturePublicKey = rawSignatureKey is String
        ? ProtocolValueNormalizer.nonEmptyString(rawSignatureKey)
        : null;
    // Доверие даёт только явный флаг проверенной подписи. Старая запись с
    // закреплённым ключом, но без флага, ключ сохраняет, однако права на
    // чужие зеркала и автоматическое доверие не получает (A9/B1).
    final signatureVerified =
        record['signature_verified'] == true && signaturePublicKey != null;
    final fallbacks = sanitizeUrls(
      [
        for (final item
            in (savedFallbacks is List ? savedFallbacks : const <Object?>[]))
          if (item is String) item,
      ],
      subscriptionUrl: url,
      allowCrossOrigin: signatureVerified,
    );
    final rawHeaders = record['panel_headers'];
    final panelHeaders = <String, String>{};
    if (rawHeaders is Map) {
      rawHeaders.forEach((k, v) {
        if (k is String && v is String && k.isNotEmpty && v.isNotEmpty) {
          panelHeaders[k] = v;
        }
      });
    }

    return StoredSubscriptionRecord(
      url: url,
      fallbackUrls: fallbacks,
      raw: rawSubscription,
      lastUpdatedAt: lastUpdatedAt,
      headerIntervalSeconds:
          headerInterval != null && headerInterval > 0 ? headerInterval : null,
      panelHeaders: Map.unmodifiable(panelHeaders),
      signaturePublicKey: signaturePublicKey,
      signatureVerified: signatureVerified,
    );
  }

  /// Сохраняет подписку в [storage].
  ///
  /// Throws: [FormatException], если `raw` больше допустимого размера
  /// ([SubscriptionConstants.subscriptionMaxBodyBytes]).
  static Future<void> persistRecord(
    KeyValueStorage storage, {
    required String? url,
    required List<String> fallbackUrls,
    required String raw,
    DateTime? lastUpdatedAt,
    int? headerIntervalSeconds,
    Map<String, String> panelHeaders = const <String, String>{},
    String? signaturePublicKey,
    bool signatureVerified = false,
    String key = SubscriptionConstants.storageKey,
  }) async {
    if (utf8.encode(raw).length >
        SubscriptionConstants.subscriptionMaxBodyBytes) {
      throw const FormatException('Subscription raw payload is too large');
    }
    await storage.write(
      key: key,
      value: jsonEncode({
        'url': url,
        if (fallbackUrls.isNotEmpty) 'fallback_urls': fallbackUrls,
        if (lastUpdatedAt != null)
          'last_updated_at': lastUpdatedAt.toIso8601String(),
        if (headerIntervalSeconds != null && headerIntervalSeconds > 0)
          'header_interval_seconds': headerIntervalSeconds,
        if (panelHeaders.isNotEmpty) 'panel_headers': panelHeaders,
        if (signaturePublicKey != null && signaturePublicKey.isNotEmpty)
          'signature_public_key': signaturePublicKey,
        if (signatureVerified) 'signature_verified': true,
        'raw': raw,
      }),
    );
  }

  /// Оставляет только безопасные зеркала подписки.
  ///
  /// По умолчанию — только тот же origin (защита от подмены ссылки чужим
  /// сервером). [allowCrossOrigin] включается только для подписки с
  /// проверенной Ed25519-подписью: провайдер сам подписал список зеркал,
  /// поэтому их можно вынести на запасные домены для обхода SNI-блокировок.
  static List<String> sanitizeUrls(
    Iterable<String> rawUrls, {
    required String? subscriptionUrl,
    bool allowCrossOrigin = false,
  }) {
    final source = SubscriptionUrlPolicy.parse(subscriptionUrl ?? '');
    if (source == null) return const [];
    final seen = <String>{source.toString()};
    final result = <String>[];
    for (final raw in rawUrls) {
      final uri = SubscriptionUrlPolicy.parse(
        VpnSubscriptionUrl.sanitizeUrl(raw),
        allowHttpInDebug: false,
      );
      if (uri != null &&
          (allowCrossOrigin || uri.origin == source.origin) &&
          seen.add(uri.toString())) {
        result.add(uri.toString());
      }
    }
    return List.unmodifiable(result);
  }

  /// Уникальные хосты из URL подписки и зеркал (в порядке приоритета).
  static List<String> extractHosts(Iterable<String?> rawUrls) {
    final seen = <String>{};
    final hosts = <String>[];
    for (final raw in rawUrls) {
      if (raw == null || raw.isEmpty) continue;
      final host =
          SubscriptionUrlPolicy.parse(raw, allowHttpInDebug: false)?.host;
      if (host != null && host.isNotEmpty && seen.add(host)) {
        hosts.add(host);
      }
    }
    return List.unmodifiable(hosts);
  }

  /// Санитизирует URL подписки (срезает лишние пробелы/фрагменты).
  static String sanitizeUpdateUrl(String raw) =>
      VpnSubscriptionUrl.sanitizeUrl(raw);

  /// Сохраняет загруженную подписку (или исходный payload панели).
  static Future<void> saveSubscription(
    KeyValueStorage storage, {
    required Subscription subscription,
    required String? url,
    required List<String> fallbackUrls,
    String? rawOverride,
    DateTime? lastUpdatedAt,
    int? headerIntervalSeconds,
    Map<String, String> panelHeaders = const <String, String>{},
    String? signaturePublicKey,
    bool signatureVerified = false,
    String key = SubscriptionConstants.storageKey,
  }) =>
      persistRecord(
        storage,
        key: key,
        url: url,
        fallbackUrls: fallbackUrls,
        raw: rawOverride ?? jsonEncode(subscription.toJson()),
        lastUpdatedAt: lastUpdatedAt,
        headerIntervalSeconds: headerIntervalSeconds,
        panelHeaders: panelHeaders,
        signaturePublicKey: signaturePublicKey,
        signatureVerified: signatureVerified,
      );

  /// Безопасно удаляет запись подписки из [storage].
  ///
  /// Возвращает `false`, если удалить не удалось (запись может вернуться
  /// после перезапуска).
  static Future<bool> deleteSafe(
    KeyValueStorage? storage, {
    String key = SubscriptionConstants.storageKey,
  }) async {
    if (storage == null) return true;
    try {
      await storage.delete(key: key);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Мапит ошибку HTTP-загрузки в [SubscriptionError].
  static SubscriptionError mapFetchError(SubscriptionFetchErrorKind kind) =>
      switch (kind) {
        SubscriptionFetchErrorKind.network => SubscriptionError.network,
        SubscriptionFetchErrorKind.serverError => SubscriptionError.serverError,
        SubscriptionFetchErrorKind.accessDenied =>
          SubscriptionError.accessDenied,
        SubscriptionFetchErrorKind.notFound => SubscriptionError.notFound,
      };

  /// Debug-описание сетевой ошибки (без URL).
  static String fetchDebugMessage(SubscriptionError error) => switch (error) {
        SubscriptionError.accessDenied => 'Доступ к подписке отклонён',
        SubscriptionError.notFound => 'Подписка не найдена',
        SubscriptionError.serverError => 'Сервер подписки временно недоступен',
        _ => 'Сеть недоступна или сервер подписки не ответил',
      };

  /// Мапит ошибку парсинга в [SubscriptionError].
  static SubscriptionError mapParseError(SubscriptionParseErrorKind kind) =>
      switch (kind) {
        SubscriptionParseErrorKind.invalid => SubscriptionError.invalid,
        SubscriptionParseErrorKind.outdatedVersion =>
          SubscriptionError.outdatedVersion,
        SubscriptionParseErrorKind.expired => SubscriptionError.expired,
        SubscriptionParseErrorKind.noNodes => SubscriptionError.noNodes,
        SubscriptionParseErrorKind.signature => SubscriptionError.signature,
        SubscriptionParseErrorKind.signatureMissing =>
          SubscriptionError.signatureRequired,
      };
}
