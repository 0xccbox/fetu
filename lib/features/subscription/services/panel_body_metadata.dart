/// Извлечение метаданных панелей из `#`-директив тела подписки.
///
/// Панели Remnawave, 3x-UI, S-UI, Marzban и Happ-совместимые шаблоны нередко
/// передают `profile-title`, `subscription-userinfo`, `profile-web-page-url`,
/// `support-url`, `announce`, `announce-url` и `profile-update-interval`
/// комментариями `#key: value` в начале текста подписки (plain, Base64 или YAML).
library;

import 'dart:convert';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/constants/subscription_constants.dart';
import '../models/cabinet_text.dart';
import 'vpn_subscription_url.dart';

/// Разбор `#`-директив панели из тела подписки и слияние с HTTP-заголовками.
abstract final class PanelBodyMetadata {
  const PanelBodyMetadata._();

  static const int _maxInspectedLines = 48;
  static const int _maxValueLength = 4096;
  // Читаем только префикс Base64 (~12 КБ текста), чтобы не декодировать 8 МБ на UI-треде.
  static const int _maxBase64PrefixChars = 16384;
  static final RegExp _percentEncoded = RegExp(r'%[0-9A-Fa-f]{2}');
  static final RegExp _nonAscii = RegExp(r'[^\x00-\x7F]');

  static const Set<String> _directiveKeys = {
    'profile-title',
    'subscription-userinfo',
    'profile-web-page-url',
    'support-url',
    'announce',
    'announce-url',
    'profile-update-interval',
  };

  static final RegExp _directivePattern = RegExp(
    r'^(?:#|//)\s*([a-zA-Z][a-zA-Z0-9-]{2,40})\s*[:=]\s*(.+)$',
  );

  /// Извлекает известные директивы `#key: value` из [rawPayload].
  ///
  /// Проверяет первые строки сырого текста; для Base64-подписки без открытых
  /// директив и схем `://` декодирует ограниченный префикс Base64.
  static Map<String, String> extract(String rawPayload) {
    final trimmed = rawPayload.trim();
    if (trimmed.isEmpty || trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return const <String, String>{};
    }

    final direct = _scanLines(trimmed);
    if (direct.isNotEmpty) return direct;

    if (!trimmed.contains('://')) {
      final decoded = _tryDecodeBase64Prefix(trimmed);
      if (decoded != null) {
        final inner = decoded.trimLeft();
        if (!inner.startsWith('{') && !inner.startsWith('[')) {
          return _scanLines(inner);
        }
      }
    }
    return const <String, String>{};
  }

  /// Объединяет HTTP-заголовки и директивы тела: HTTP-заголовки приоритетнее.
  static Map<String, String> mergeHeaders(
    Map<String, String> httpHeaders,
    Map<String, String> bodyHeaders,
  ) {
    if (httpHeaders.isEmpty && bodyHeaders.isEmpty) {
      return const <String, String>{};
    }
    final merged = <String, String>{};
    void putAll(Map<String, String> source) {
      source.forEach((key, value) {
        final normalizedKey = key.trim().toLowerCase();
        final trimmedValue = value.trim();
        if (normalizedKey.isNotEmpty &&
            trimmedValue.isNotEmpty &&
            trimmedValue.length <= _maxValueLength) {
          merged[normalizedKey] = trimmedValue;
        }
      });
    }

    putAll(bodyHeaders);
    putAll(httpHeaders);
    return merged.isEmpty ? const <String, String>{} : Map.unmodifiable(merged);
  }

  /// Разбирает интервал обновления `Profile-Update-Interval` (часы → секунды).
  static int? parseUpdateIntervalSeconds(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final hours = num.tryParse(trimmed);
    if (hours == null || !hours.isFinite || hours <= 0) return null;
    final clampedHours =
        hours > SubscriptionConstants.maxHeaderUpdateIntervalHours
            ? SubscriptionConstants.maxHeaderUpdateIntervalHours
            : hours;
    final seconds = (clampedHours * 3600).round();
    return seconds > 0 ? seconds : null;
  }

  static String? _tryDecodeBase64Prefix(String value) {
    final limit = value.length < _maxBase64PrefixChars * 2
        ? value.length
        : _maxBase64PrefixChars * 2;
    final compact = value.substring(0, limit).replaceAll(RegExp(r'\s+'), '');
    if (compact.length < 8) return null;
    final truncated = compact.length > _maxBase64PrefixChars;
    final chunkLen = truncated
        ? _maxBase64PrefixChars - (_maxBase64PrefixChars % 4)
        : compact.length;
    if (chunkLen < 8) return null;
    try {
      final bytes = VpnSubscriptionUrl.decodeBase64(
        compact.substring(0, chunkLen),
      );
      final text = utf8.decode(bytes, allowMalformed: truncated);
      if (!truncated) return text;
      final lastBreak = text.lastIndexOf('\n');
      return lastBreak > 0 ? text.substring(0, lastBreak) : text;
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _scanLines(String text) {
    final result = <String, String>{};
    var count = 0;
    for (final rawLine in LineSplitter.split(text)) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      count++;
      if (count > _maxInspectedLines) break;
      final match = _directivePattern.firstMatch(line);
      if (match == null) {
        if (!line.startsWith('#') && !line.startsWith('//')) break;
        continue;
      }
      final key = match.group(1)!.toLowerCase();
      if (!_directiveKeys.contains(key)) continue;
      final value = match.group(2)!.trim();
      if (value.isNotEmpty && value.length <= _maxValueLength) {
        result.putIfAbsent(key, () => value);
      }
    }
    return result.isEmpty ? const <String, String>{} : Map.unmodifiable(result);
  }

  /// Декодирует URL из заголовка панели (обычная строка или `base64:...`).
  static String? decodeUrlHeader(String? raw) {
    final text = raw?.trim();
    if (text == null || text.isEmpty || text.length > _maxValueLength) {
      return null;
    }
    if (!text.toLowerCase().startsWith('base64:')) return text;
    return _tryDecodeBase64Payload(text.substring(7).trim())?.trim();
  }

  /// Декодирует текст заголовка (`Announce`, `Profile-Title`): plain, `%XX` или `base64:`.
  static String? decodeTextHeader(String? raw, {required bool multiline}) {
    final text = raw?.trim();
    if (text == null || text.isEmpty || text.length > _maxValueLength) {
      return null;
    }
    String? decoded;
    if (text.toLowerCase().startsWith('base64:')) {
      decoded = _tryDecodeBase64Payload(text.substring(7).trim());
      if (decoded == null) return null;
    } else {
      decoded = _maybeDecodePercent(text);
    }
    if (multiline) decoded = decoded.replaceAll(r'\n', '\n');
    return CabinetTextSanitizer.clean(
      decoded,
      maxLength: CabinetConstants.maxMessageLength,
      multiline: multiline,
    );
  }

  static String? _tryDecodeBase64Payload(String payload) {
    final compact = payload.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) return null;
    try {
      final normalized = base64.normalize(
        compact.replaceAll('-', '+').replaceAll('_', '/'),
      );
      return utf8.decode(base64.decode(normalized));
    } on FormatException {
      return null;
    }
  }

  static String _maybeDecodePercent(String text) {
    if (_nonAscii.hasMatch(text) ||
        !_percentEncoded.hasMatch(text) ||
        text.contains('://')) {
      return text;
    }
    try {
      return Uri.decodeComponent(text);
    } catch (_) {
      return text;
    }
  }
}
