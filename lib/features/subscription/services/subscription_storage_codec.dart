/// Кодек хранения подписок и расшифровки `vpn://`-ваучеров.
///
/// Выделен из [SubscriptionController] для соблюдения SRP и лимита строк (AGENTS.md #1).
library;

import 'dart:convert';

import '../../../core/constants/subscription_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../settings/models/subscription_keys.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import 'subscription_fetcher.dart';
import 'subscription_parser.dart';
import 'vpn_subscription_url.dart';

/// Ошибка ключей `vpn://`-подписки (код для UI + debug-текст).
class VpnKeysException implements Exception {
  /// Создаёт исключение ключей.
  const VpnKeysException(this.code, this.debugMessage);

  /// Код ошибки для локализации.
  final SubscriptionError code;

  /// Debug-сообщение.
  final String debugMessage;

  @override
  String toString() => debugMessage;
}

/// Запись подписки, прочитанная из [KeyValueStorage].
class StoredSubscriptionRecord {
  /// Создаёт запись.
  const StoredSubscriptionRecord({
    required this.raw,
    this.url,
    this.fallbackUrls = const <String>[],
    this.lastUpdatedAt,
    this.headerIntervalSeconds,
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
}

/// Утилиты хранения подписок, санитизации URL и маппинга ошибок.
class SubscriptionStorageCodec {
  const SubscriptionStorageCodec._();

  /// Является ли строка `vpn://`-ваучером.
  static bool isVpnVoucher(String value) =>
      value.trimLeft().toLowerCase().startsWith('vpn://');

  /// Читает сохранённую запись подписки из [storage].
  static StoredSubscriptionRecord? decodeRecord(String? rawJson) {
    if (rawJson == null || rawJson.isEmpty) return null;
    final record = jsonDecode(rawJson);
    if (record is! Map<String, dynamic>) return null;

    final rawSubscription = record['raw'] as String?;
    if (rawSubscription == null || rawSubscription.isEmpty) return null;

    final savedUrl = record['url'] as String?;
    final url =
        savedUrl == null ? null : VpnSubscriptionUrl.sanitizeUrl(savedUrl);
    final savedFallbacks = record['fallback_urls'];
    final fallbacks = sanitizeUrls(
      [
        for (final item
            in (savedFallbacks is List ? savedFallbacks : const <Object?>[]))
          if (item is String) item,
      ],
      exclude: url,
    );

    final rawLastUpdated = record['last_updated_at'] as String?;
    final lastUpdatedAt =
        rawLastUpdated == null ? null : DateTime.tryParse(rawLastUpdated);
    final headerInterval = (record['header_interval_seconds'] as num?)?.toInt();

    return StoredSubscriptionRecord(
      url: url,
      fallbackUrls: fallbacks,
      raw: rawSubscription,
      lastUpdatedAt: lastUpdatedAt,
      headerIntervalSeconds:
          headerInterval != null && headerInterval > 0 ? headerInterval : null,
    );
  }

  /// Сохраняет подписку в [storage].
  static Future<void> persistRecord(
    KeyValueStorage storage, {
    required String? url,
    required List<String> fallbackUrls,
    required String raw,
    DateTime? lastUpdatedAt,
    int? headerIntervalSeconds,
    String key = SubscriptionConstants.storageKey,
  }) =>
      storage.write(
        key: key,
        value: jsonEncode({
          'url': url,
          if (fallbackUrls.isNotEmpty) 'fallback_urls': fallbackUrls,
          if (lastUpdatedAt != null)
            'last_updated_at': lastUpdatedAt.toIso8601String(),
          if (headerIntervalSeconds != null && headerIntervalSeconds > 0)
            'header_interval_seconds': headerIntervalSeconds,
          'raw': raw,
        }),
      );

  /// Расшифровывает и парсит `vpn://`-подписку с ключами из [keys].
  static Future<Subscription> parseVpnVoucher(
    String vpnUrl,
    SubscriptionKeys keys,
  ) async {
    final verifyKeyB64 = keys.verifyKeyMaterial;
    final decryptKeyB64 = keys.decryptKey?.trim();
    if ((verifyKeyB64 == null || verifyKeyB64.isEmpty) ||
        (decryptKeyB64 == null || decryptKeyB64.isEmpty)) {
      throw const VpnKeysException(
        SubscriptionError.noKeys,
        'Ключи vpn:// не настроены',
      );
    }

    final verifyKey = _decodeKey(verifyKeyB64);
    final decryptKey = _decodeKey(decryptKeyB64);
    if (verifyKey == null ||
        verifyKey.isEmpty ||
        (!keys.usesHmac && verifyKey.length != 32) ||
        decryptKey == null ||
        decryptKey.length != 32) {
      throw const VpnKeysException(
        SubscriptionError.invalidKey,
        'Некорректный ключ подписки',
      );
    }

    return SubscriptionParser.parseVpnUrl(
      vpnUrl,
      ed25519PublicKey: keys.usesHmac ? null : verifyKey,
      hmacKey: keys.usesHmac ? verifyKey : null,
      aesKey: decryptKey,
    );
  }

  static List<int>? _decodeKey(String base64Value) {
    try {
      return VpnSubscriptionUrl.decodeBase64(base64Value);
    } catch (_) {
      return null;
    }
  }

  /// Очищает и дедуплицирует список URL, исключая [exclude].
  static List<String> sanitizeUrls(
    Iterable<String> rawUrls, {
    String? exclude,
  }) {
    final seen = <String>{if (exclude != null && exclude.isNotEmpty) exclude};
    final result = <String>[];
    for (final raw in rawUrls) {
      final clean = VpnSubscriptionUrl.sanitizeUrl(raw);
      if (clean.isNotEmpty && seen.add(clean)) {
        result.add(clean);
      }
    }
    return List.unmodifiable(result);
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
        SubscriptionParseErrorKind.invalid ||
        SubscriptionParseErrorKind.url =>
          SubscriptionError.invalid,
        SubscriptionParseErrorKind.outdatedVersion =>
          SubscriptionError.outdatedVersion,
        SubscriptionParseErrorKind.expired => SubscriptionError.expired,
        SubscriptionParseErrorKind.noNodes => SubscriptionError.noNodes,
        SubscriptionParseErrorKind.signature => SubscriptionError.signature,
        SubscriptionParseErrorKind.key => SubscriptionError.invalidKey,
      };
}
