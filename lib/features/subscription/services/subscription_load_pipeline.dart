/// Чистые шаги загрузки подписки: разбор ответа и описание ошибки.
///
/// Вынесены из `SubscriptionController`: здесь нет состояния и уведомлений,
/// контроллер лишь применяет результат и управляет жизненным циклом.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/provider_cabinet.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import 'panel_headers_mapper.dart';
import 'subscription_fetcher.dart';
import 'subscription_parser.dart';
import 'subscription_storage_codec.dart';
import 'subscription_url_policy.dart';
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
    this.panelHeaders = const <String, String>{},
    this.headerIntervalSeconds,
  });

  /// Разобранная подписка.
  final Subscription subscription;

  /// Адрес для будущих обновлений.
  final String? subscriptionUrl;

  /// Санитизированные резервные адреса обновления без дублей и без основного.
  final List<String> fallbackUrls;

  /// Ответ является сторонним форматом (URI, YAML, sing-box/Xray JSON).
  final bool isRawUriList;

  /// Исходное тело ответа.
  final String raw;

  /// Безопасные HTTP-заголовки панели (`profile-title`, `subscription-userinfo`, ссылки).
  final Map<String, String> panelHeaders;

  /// Интервал обновления из HTTP-заголовка `Profile-Update-Interval` (секунды).
  final int? headerIntervalSeconds;
}

/// Описание ошибки загрузки для UI и логов.
typedef LoadErrorInfo = ({String message, SubscriptionError code});

/// Шаги конвейера загрузки подписки.
abstract final class SubscriptionLoadPipeline {
  /// Разбирает [fetched]: JSON или список URI. [url] — адрес, по
  /// которому подписку запрашивали.
  ///
  /// Оборачивает сырую строку в [SubscriptionFetchResult] без сети.
  static SubscriptionFetchResult rawResult(String body) =>
      SubscriptionFetchResult(body: body, resolvedUrl: '');

  /// Скачивает сырую подписку через пользовательский провайдер или HTTP.
  static Future<SubscriptionFetchResult> fetchRaw({
    required String primaryUrl,
    List<String> fallbackUrls = const <String>[],
    Future<String> Function(String url)? customFetcher,
    SubscriptionHttpFetcher? httpFetcher,
  }) async {
    if (customFetcher != null) {
      return SubscriptionFetchResult(
        body: await customFetcher(primaryUrl),
        resolvedUrl: primaryUrl,
      );
    }
    return httpFetcher!.fetch(primaryUrl, fallbackUrls: fallbackUrls);
  }

  /// Throws: `SubscriptionParseException`.
  static Future<ParsedSubscriptionLoad> parse(
    SubscriptionFetchResult fetched, {
    required String? url,
  }) async {
    final raw = fetched.body;
    final parsed = applyPanelHeaders(
      await SubscriptionParser.parse(raw),
      fetched.panelHeaders,
    );

    final source = SubscriptionUrlPolicy.parse(url ?? fetched.resolvedUrl);
    final updateUrl = SubscriptionUrlPolicy.parse(
      VpnSubscriptionUrl.sanitizeUrl(parsed.update?.url ?? ''),
      allowHttpInDebug: false,
    );
    final subscriptionUrl = updateUrl != null &&
            (source == null || source.origin == updateUrl.origin)
        ? updateUrl.toString()
        : source?.toString();
    final fallbackUrls = SubscriptionStorageCodec.sanitizeUrls(
      [
        ...fetched.fallbackUrls,
        ...?parsed.update?.fallbackUrls,
        if (url != null && subscriptionUrl != null && url != subscriptionUrl)
          url,
      ],
      subscriptionUrl: subscriptionUrl,
    );

    return ParsedSubscriptionLoad(
      subscription: parsed,
      subscriptionUrl: subscriptionUrl,
      fallbackUrls: fallbackUrls,
      isRawUriList: SubscriptionParser.isThirdPartyPayload(raw),
      raw: raw,
      panelHeaders: fetched.panelHeaders,
      headerIntervalSeconds: fetched.profileUpdateIntervalSeconds,
    );
  }

  /// Дополняет подписку дашбордом и именем из заголовков панели (`profile-title`),
  /// если провайдер не прислал ни блок `cabinet`, ни старый `account`.
  static Subscription applyPanelHeaders(
    Subscription subscription,
    Map<String, String> headers,
  ) {
    if (headers.isEmpty) return subscription;
    final cabinet = subscription.cabinet;
    if (cabinet?.dashboard != null || cabinet?.account != null) {
      return subscription;
    }
    final dashboard = PanelHeadersMapper.dashboardFrom(headers);
    if (dashboard == null) return subscription;
    final panelTitle = dashboard.title?.resolve('').trim();
    final resolvedName = subscription.name.trim().isEmpty &&
            panelTitle != null &&
            panelTitle.isNotEmpty
        ? panelTitle
        : null;
    return subscription.withCabinet(
      (cabinet ?? const ProviderCabinet()).withDashboard(dashboard),
      name: resolvedName,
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
