import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'subscription_url_rules.dart';
import 'vpn_subscription_url.dart';

/// Правила допустимых ссылок подписки и чтение ссылки из буфера обмена.
///
/// Буфер читается только по явному действию пользователя: на Android 13+
/// каждое чтение показывает системное уведомление, поэтому читать его
/// «сам по себе» при открытии шторки нельзя.
abstract final class SubscriptionUrlPolicy {
  /// Допустима ли ссылка [url] для загрузки подписки.
  ///
  /// Credentials передаются только по TLS; `http` — лишь для локальной
  /// отладки.
  static bool isAllowed(String url) => parse(url) != null;

  /// Только HTTPS с непустым хостом и без пользовательских данных.
  static bool isSecureHttps(String url) =>
      parse(url, allowHttpInDebug: false) != null;

  /// Разбирает адрес по тем же правилам, что действуют перед загрузкой.
  static Uri? parse(String url, {bool allowHttpInDebug = true}) =>
      SubscriptionUrlRules.parse(
        url,
        allowHttp: allowHttpInDebug && kDebugMode,
      );

  /// Похож ли [host] на подделку чужого домена (аудит M-6): содержит символы
  /// вне ASCII (гомографы вроде кириллической «а») либо punycode-метку `xn--`.
  static bool isLookalikeHost(String host) =>
      SubscriptionUrlRules.isLookalikeHost(host);

  /// Ссылка подписки из буфера обмена или null, если там её нет.
  ///
  /// Telegram-боты и сайты часто копируют ссылку вместе с пояснением,
  /// поэтому извлекаем HTTPS/fetu://import из текста, а не только целиком.
  static Future<String?> readFromClipboard() async {
    final links = await readAllFromClipboard();
    return links.isEmpty ? null : links.first;
  }

  /// Все уникальные ссылки подписки из буфера обмена (или пустой список).
  static Future<List<String>> readAllFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) return const <String>[];
      final flattened = text.replaceAll(RegExp(r'[\r\n\t]+'), ' ');
      final cleaned = VpnSubscriptionUrl.sanitizeUrl(flattened);
      if (cleaned.isEmpty) return const <String>[];
      return SubscriptionUrlRules.extractAllLinks(cleaned);
    } catch (_) {
      // Буфер обмена недоступен: пользователь может ввести ссылку вручную.
      return const <String>[];
    }
  }
}
