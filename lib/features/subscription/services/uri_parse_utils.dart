/// Общие помощники разбора URI-ссылок подписок.
///
/// Выделены из [UriSubscriptionParser], чтобы парсеры отдельных протоколов
/// не дублировали декодирование, нормализацию хоста и чтение флагов.
library;

import 'dart:convert';

import 'vpn_subscription_url.dart';

/// Статические утилиты разбора URI.
class UriParseUtils {
  const UriParseUtils._();

  /// Минимальная длина строки, которую пробуем декодировать как Base64.
  static const int minBase64Length = 8;

  /// Декодирует Base64/Base64url-текст в UTF-8; `null`, если это не Base64.
  ///
  /// Битые байты (например, имена в CP1251) заменяются символом U+FFFD,
  /// чтобы одна повреждённая строка не ломала импорт всей подписки.
  static String? tryDecodeBase64Text(String value) {
    final compact = value.replaceAll(RegExp(r'\s+'), '');
    if (compact.length < minBase64Length) return null;
    try {
      final bytes = VpnSubscriptionUrl.decodeBase64(compact);
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  /// Порт URI: порт по умолчанию только если он не задан явно; `null`, если
  /// явный порт вне диапазона 1..65535.
  static int? portOrFallback(Uri uri, {int fallback = 443}) {
    if (!uri.hasPort) return fallback;
    final port = uri.port;
    return isValidPort(port) ? port : null;
  }

  /// Допустимый TCP/UDP-порт сервера.
  static bool isValidPort(int port) => port >= 1 && port <= 65535;

  /// Разделяет `host:port` (в том числе `[ipv6]:port`).
  static (String, int)? splitHostPort(String value) {
    final uri = Uri.tryParse('ss://$value');
    if (uri == null || uri.host.isEmpty || !uri.hasPort) return null;
    final port = uri.port;
    if (!isValidPort(port)) return null;
    final host = normalizeHost(uri.host);
    if (host.isEmpty) return null;
    return (host, port);
  }

  /// Убирает квадратные скобки вокруг IPv6-адреса.
  static String normalizeHost(String host) {
    final trimmed = host.trim();
    if (trimmed.startsWith('[') &&
        trimmed.endsWith(']') &&
        trimmed.length > 2) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Percent-декодирование без исключений.
  static String safeDecode(String value) {
    try {
      return Uri.decodeComponent(value);
    } catch (_) {
      return value;
    }
  }

  /// Имя узла из фрагмента ссылки (`#name`) или [fallback].
  static String extractName(Uri uri, {required String fallback}) {
    if (!uri.hasFragment || uri.fragment.isEmpty) return fallback;
    try {
      final decoded = Uri.decodeComponent(uri.fragment).trim();
      return decoded.isEmpty ? fallback : decoded;
    } catch (_) {
      return uri.fragment.trim().isEmpty ? fallback : uri.fragment.trim();
    }
  }

  /// Истинное ли значение флага (`1`/`true`).
  static bool isTruthyFlag(String? value) {
    final normalized = value?.trim().toLowerCase();
    return normalized == '1' || normalized == 'true';
  }
}
