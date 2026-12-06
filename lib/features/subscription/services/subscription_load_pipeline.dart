/// Чистые шаги загрузки подписки: разбор ответа и описание ошибки.
///
/// Вынесены из `SubscriptionController`: здесь нет состояния и уведомлений,
/// контроллер лишь применяет результат и управляет жизненным циклом.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../settings/models/subscription_keys.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import 'subscription_fetcher.dart';
import 'subscription_parser.dart';
import 'subscription_storage_codec.dart';
import 'vpn_subscription_url.dart';

/// Подписка, разобранная из ответа сервера, вместе с итоговыми адресами.
@immutable
class ParsedSubscriptionLoad {
  /// Создаёт результат разбора.
  const ParsedSubscriptionLoad({
    required this.subscription,
    required this.subscriptionUrl,
    required this.fallbackUrls,
    required this.isRawUriList,
    required this.raw,
    this.headerIntervalSeconds,
  });

  /// Разобранная подписка.
  final Subscription subscription;

  /// Адрес для будущих обновлений (может быть null для vpn://-ваучера).
  final String? subscriptionUrl;

  /// Резервные адреса обновления без дублей и без основного.
  final List<String> fallbackUrls;

  /// Ответ — сырой список URI (не JSON и не ваучер): хранится как есть.
  final bool isRawUriList;

  /// Исходное тело ответа.
  final String raw;

  /// Интервал обновления из HTTP-заголовка `Profile-Update-Interval` (секунды).
  final int? headerIntervalSeconds;
}

/// Описание ошибки загрузки для UI и логов.
typedef LoadErrorInfo = ({String message, SubscriptionError code});

/// Шаги конвейера загрузки подписки.
abstract final class SubscriptionLoadPipeline {
  /// Разбирает [fetched]: vpn://-ваучер расшифровывается ключами из
  /// [keysProvider], остальное — JSON или список URI. [url] — адрес, по
  /// которому подписку запрашивали.
  ///
  /// Throws: `VpnKeysException`, `SubscriptionParseException`.
  static Future<ParsedSubscriptionLoad> parse(
    SubscriptionFetchResult fetched, {
    required String? url,
    Future<SubscriptionKeys> Function()? keysProvider,
  }) async {
    final raw = fetched.body;
    final isVoucher = SubscriptionStorageCodec.isVpnVoucher(raw);

    final Subscription parsed;
    if (isVoucher) {
      if (keysProvider == null) {
        throw const VpnKeysException(
          SubscriptionError.noKeys,
          'Ключи vpn:// не настроены',
        );
      }
      parsed = await SubscriptionStorageCodec.parseVpnVoucher(
        raw,
        await keysProvider(),
      );
    } else {
      parsed = await SubscriptionParser.parse(raw);
    }

    final updateUrl = parsed.update?.url.isNotEmpty == true
        ? VpnSubscriptionUrl.sanitizeUrl(parsed.update!.url)
        : null;
    final resolvedUrl = fetched.resolvedUrl.isNotEmpty
        ? VpnSubscriptionUrl.sanitizeUrl(fetched.resolvedUrl)
        : null;
    final subscriptionUrl =
        fetched.newDomainUrl ?? updateUrl ?? url ?? resolvedUrl;
    final fallbackUrls = SubscriptionStorageCodec.sanitizeUrls(
      [
        ...fetched.fallbackUrls,
        ...?parsed.update?.fallbackUrls,
        if (url != null && subscriptionUrl != null && url != subscriptionUrl)
          url,
      ],
      exclude: subscriptionUrl,
    );

    return ParsedSubscriptionLoad(
      subscription: parsed,
      subscriptionUrl: subscriptionUrl,
      fallbackUrls: fallbackUrls,
      isRawUriList: !raw.trimLeft().startsWith('{') && !isVoucher,
      raw: raw,
      headerIntervalSeconds: fetched.profileUpdateIntervalSeconds,
    );
  }

  /// Переводит исключение загрузки в код и debug-сообщение.
  ///
  /// В лог (только debug) попадает тип ошибки, но не адреса и не тело ответа.
  static LoadErrorInfo describeError(Object error) {
    if (error is SubscriptionParseException) {
      return (
        message: error.message,
        code: SubscriptionStorageCodec.mapParseError(error.kind),
      );
    }
    if (error is SubscriptionFetchException) {
      _log('fetch failed: ${error.kind}');
      final code = SubscriptionStorageCodec.mapFetchError(error.kind);
      return (
        message: SubscriptionStorageCodec.fetchDebugMessage(code),
        code: code,
      );
    }
    if (error is DioException) {
      _log('fetch failed: ${error.type}');
      return (
        message:
            'Сеть недоступна или сервер подписки не ответил', // l10n:ignore: debug
        code: SubscriptionError.network,
      );
    }
    if (error is VpnKeysException) {
      return (message: error.debugMessage, code: error.code);
    }
    _log('load failed: ${error.runtimeType}');
    return (
      message: 'Не удалось загрузить подписку', // l10n:ignore: debug
      code: SubscriptionError.loadFailed,
    );
  }

  static void _log(String message) {
    if (kDebugMode) debugPrint('[SubscriptionController] $message');
  }
}
