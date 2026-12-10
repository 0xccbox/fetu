/// Ссылка «добавить подписку» от сайта или бота: `fetu://import?url=<ссылка>`.
library;

import 'subscription_url_policy.dart';
import 'vpn_subscription_url.dart';

/// Разбор и сборка ссылок вида `fetu://import?url=https%3A%2F%2F…`.
///
/// Сама по себе ссылка ничего не добавляет: приложение показывает адрес и
/// спрашивает подтверждение, так что чужая страница не подсунет подписку молча.
abstract final class SubscriptionImportLink {
  /// Схема приложения.
  static const String scheme = 'fetu';

  /// Хост ссылки добавления подписки (у передачи на ТВ — `tv`).
  static const String host = 'import';

  /// Собирает ссылку для кнопки «Открыть в Fetu» на сайте.
  static String build(String subscriptionUrl) => Uri(
        scheme: scheme,
        host: host,
        queryParameters: {'url': subscriptionUrl},
      ).toString();

  /// Адрес подписки из [raw] или null, если это не ссылка добавления
  /// либо адрес не проходит правила [SubscriptionUrlPolicy].
  static String? tryParse(String raw) {
    final uri = Uri.tryParse(VpnSubscriptionUrl.sanitizeUrl(raw));
    if (uri == null ||
        uri.scheme.toLowerCase() != scheme ||
        uri.host.toLowerCase() != host ||
        uri.authority.contains('@') ||
        uri.hasPort) {
      return null;
    }
    try {
      final url =
          VpnSubscriptionUrl.sanitizeUrl(uri.queryParameters['url'] ?? '');
      return SubscriptionUrlPolicy.isSecureHttps(url) ? url : null;
    } on FormatException {
      return null;
    }
  }
}
