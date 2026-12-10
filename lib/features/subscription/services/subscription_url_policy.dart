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
  static bool isAllowed(String url) => parse(url) != null;

  /// Только HTTPS с непустым хостом и без пользовательских данных.
  static bool isSecureHttps(String url) =>
      parse(url, allowHttpInDebug: false) != null;

  /// Разбирает адрес по тем же правилам, что действуют перед загрузкой.
  static Uri? parse(String url, {bool allowHttpInDebug = true}) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
    if (!uri.isScheme('https') &&
        !(allowHttpInDebug && kDebugMode && uri.isScheme('http'))) {
      return null;
    }
    try {
      final port = uri.port;
      return port >= 1 && port <= 65535 && !uri.authority.contains('@')
          ? uri
          : null;
    } on FormatException {
      return null;
    }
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
