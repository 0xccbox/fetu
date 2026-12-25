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
    final links = extractAllLinks(raw, maxCount: 1);
    return links.isEmpty ? null : links.first;
  }

  /// Достаёт все уникальные HTTPS-ссылки подписки из текста, списка или файла.
  ///
  /// Поддерживает сообщения ботов со смайликами, списки в столбик и
  /// `fetu://import?url=…`. Порядок первого появления сохраняется.
  static List<String> extractAllLinks(String raw, {int maxCount = 32}) {
    final results = <String>[];
    final seen = <String>{};
    void addIfValid(String? candidate) {
      if (candidate == null || results.length >= maxCount) return;
      final link = _validLink(candidate);
      if (link != null && seen.add(link)) results.add(link);
    }

    // Не чистим весь файл от переводов строк: «URL\nпояснение» иначе склеился
    // бы в один неверный адрес. Сначала проверяем строку целиком.
    addIfValid(raw);
    if (results.isNotEmpty) return results;

    // Сначала берём явные `fetu://import?url=…` — если они есть, возвращаем
    // только их, чтобы соседние ссылки на сайт/инструкцию не попадали в чек-лист.
    final importPattern = RegExp(
      r'''fetu://import\?[^\s\u00A0,<>'")\]`*_~»”]+''',
      caseSensitive: false,
    );
    for (final match in importPattern.allMatches(raw)) {
      if (results.length >= maxCount) break;
      try {
        final uri = Uri.tryParse(_trimTrailingPunctuation(match.group(0)!));
        addIfValid(uri?.queryParameters['url']);
      } on FormatException {
        continue;
      }
    }
    if (results.isNotEmpty) return results;
    final urlPattern = RegExp(
      r'''https://[^\s\u00A0,<>'")\]`*_~»”]+''',
      caseSensitive: false,
    );
    for (final match in urlPattern.allMatches(raw)) {
      if (results.length >= maxCount) break;
      addIfValid(_trimTrailingPunctuation(match.group(0)!));
    }
    return results;
  }

  /// Вытаскивает короткий безопасный домен из URL для подписи в списке.
  static String displayHost(String url) {
    final uri = Uri.tryParse(url.trim());
    return uri?.host ?? '';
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
    const trailing = '.,;:!?)]}\'"`*_~»”';
    while (end > 0 && trailing.contains(value[end - 1])) {
      end--;
    }
    return value.substring(0, end);
  }
}
