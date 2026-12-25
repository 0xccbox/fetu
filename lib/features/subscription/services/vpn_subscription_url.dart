/// Утилиты очистки URL подписки и гибкого декодирования Base64.
///
/// Собственный формат `vpn://` удалён (аудит безопасности 2026-12-07):
/// поддерживаются только `https://`-подписки.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Исключение декодирования данных подписки.
class VpnSubscriptionUrlException implements Exception {
  /// Сообщение об ошибке.
  final String message;

  const VpnSubscriptionUrlException(this.message);

  @override
  String toString() => 'VpnSubscriptionUrlException: $message';
}

/// Утилитарный класс для URL подписок (только статические методы).
class VpnSubscriptionUrl {
  const VpnSubscriptionUrl._();

  /// Управляющие и невидимые символы (включая NUL `\u0000`), которые могут
  /// попасть при копировании URL из буфера обмена.
  static final RegExp controlCharsPattern = RegExp(
    r'[\u0000-\u001F\u007F-\u009F\u061C\u200B-\u200F\u2028-\u202E\u2060\u2066-\u2069\uFEFF]',
  );

  /// Очищает URL подписки от NUL-байтов, управляющих/невидимых символов и
  /// крайних пробелов.
  static String sanitizeUrl(String url) =>
      url.replaceAll(controlCharsPattern, '').trim();

  /// Гибкое декодирование Base64 (urlsafe и стандартный, с паддингом и без).
  ///
  /// Throws: [VpnSubscriptionUrlException] при некорректном Base64.
  static Uint8List decodeBase64(String encoded) {
    final normalized = encoded.replaceAll(' ', '');
    final candidates = [
      normalized,
      normalized.replaceAll('-', '+').replaceAll('_', '/'),
    ];
    for (final candidate in candidates) {
      try {
        return base64Decode(_withPadding(candidate));
      } on FormatException {
        continue;
      }
    }
    throw const VpnSubscriptionUrlException('Некорректный Base64');
  }

  static String _withPadding(String value) {
    final remainder = value.length % 4;
    if (remainder == 0) return value;
    return value + '=' * (4 - remainder);
  }
}
