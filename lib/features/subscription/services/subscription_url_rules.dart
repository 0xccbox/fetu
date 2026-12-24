/// Чистые правила ссылок подписки без Flutter: нужны и в приложении, и в
/// офлайн-линтере `tools/lint_subscription.dart`.
library;

/// Разбор и проверка адреса подписки без обращения к буферу обмена.
abstract final class SubscriptionUrlRules {
  /// Разбирает адрес; `http` разрешён только при явном [allowHttp].
  static Uri? parse(String url, {bool allowHttp = false}) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
    if (!uri.isScheme('https') && !(allowHttp && uri.isScheme('http'))) {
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

  /// Похож ли [host] на подделку чужого домена: не-ASCII или punycode `xn--`.
  static bool isLookalikeHost(String host) {
    final lower = host.toLowerCase();
    return lower.runes.any((r) => r > 0x7F) ||
        lower.split('.').any((label) => label.startsWith('xn--'));
  }

  /// Достаёт HTTPS-ссылку подписки из файла или строки.
  ///
  /// Понимает ссылку целиком, ссылку внутри текста и `fetu://import?url=…`.
  /// `http` и мусор отклоняет; возвращает очищенный адрес или `null`.
  static String? extractLink(String raw) {
    // Не чистим весь файл от переводов строк: «URL\nпояснение» иначе склеился
    // бы в один неверный адрес. Сначала пробуем строку целиком, затем ищем
    // отдельные URL в тексте.
    final direct = _validLink(raw);
    if (direct != null) return direct;
    final importPattern = RegExp(r"fetu://import\?[^\s<>']+");
    for (final match in importPattern.allMatches(raw)) {
      try {
        final uri = Uri.tryParse(match.group(0)!);
        final url = uri?.queryParameters['url'];
        if (url == null) continue;
        final link = _validLink(url);
        if (link != null) return link;
      } on FormatException {
        continue;
      }
    }
    final urlPattern = RegExp(r'https://[^\s<>"]+');
    for (final match in urlPattern.allMatches(raw)) {
      final candidate = _trimTrailingPunctuation(match.group(0)!);
      final link = _validLink(candidate);
      if (link != null) return link;
    }
    return null;
  }

  static String? _validLink(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    for (final code in cleaned.codeUnits) {
      if (code <= 0x20 || code == 0x7F) return null;
    }
    final uri = parse(cleaned);
    return uri?.toString();
  }

  static String _trimTrailingPunctuation(String value) {
    var end = value.length;
    const trailing = '.,;:!?)]}\'';
    while (end > 0 && trailing.contains(value[end - 1])) {
      end--;
    }
    return value.substring(0, end);
  }
}
