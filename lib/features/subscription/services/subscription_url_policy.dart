import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
  static bool isAllowed(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.hasAuthority &&
        uri.host.isNotEmpty &&
        (uri.isScheme('https') || (kDebugMode && uri.isScheme('http')));
  }

  /// Только https с непустым хостом и без userinfo (без исключений для debug).
  ///
  /// Для внешних ресурсов, влияющих на маршрутизацию (.srs, зонды).
  static bool isSecureHttps(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.isScheme('https') &&
        uri.hasAuthority &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  /// Похож ли [host] на подделку чужого домена (аудит M-6): содержит символы
  /// вне ASCII (гомографы вроде кириллической «а») либо punycode-метку `xn--`.
  static bool isLookalikeHost(String host) {
    final lower = host.toLowerCase();
    return lower.runes.any((r) => r > 0x7F) ||
        lower.split('.').any((label) => label.startsWith('xn--'));
  }

  /// Ссылка подписки из буфера обмена или null, если там её нет.
  static Future<String?> readFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) return null;
      final url = VpnSubscriptionUrl.sanitizeUrl(text);
      return url.isNotEmpty && isAllowed(url) ? url : null;
    } catch (_) {
      // Буфер обмена недоступен: пользователь может ввести ссылку вручную.
      return null;
    }
  }
}
