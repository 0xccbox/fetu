/// Нормализация имён и определение страны для URI-узлов и панелей.
///
/// Выделено из [UriNodeMerger], чтобы разделить анализ имён и графовую
/// логику склейки (SRP, лимит строк AGENTS.md #1).
library;

/// Результат разбора имени узла для отображения и группировки.
class ParsedNodeName {
  /// Создаёт разобранный профиль имени.
  const ParsedNodeName({
    required this.clean,
    required this.key,
    required this.stemDisplay,
    required this.stemKey,
    required this.hadChannelMarker,
    this.hasTrailingIndex = false,
  });

  /// Читаемое имя без пометок протокола/транспорта (флаг, `#N` и пунктуация сохранены).
  final String clean;

  /// Ключ для сравнения серверов с сохранением номера (`#1`, `#2`) и региона.
  ///
  /// Пустой ключ означает, что в исходном имени были только теги канала
  /// (например `#XHTTP` или `#TCP`).
  final String key;

  /// Отображаемое имя без хвостового индекса (`Литва #1` → `Литва`).
  final String stemDisplay;

  /// Нормализованный ключ без хвостового индекса (для одного IP/хоста).
  final String stemKey;

  /// Была ли в исходном имени явная пометка протокола/транспорта.
  final bool hadChannelMarker;

  /// Заканчивается ли очищенное имя числовым суффиксом сервера (`#1`, `#2`...).
  final bool hasTrailingIndex;
}

/// Утилиты очистки имён серверов и извлечения кода страны.
abstract final class UriNodeNameNormalizer {
  const UriNodeNameNormalizer._();

  static const String _sentinel = '\u0000';

  static const String _channelToken =
      r'(?:vless|vmess|reality|xhttp|splithttp|httpupgrade|websocket|ws|grpc|'
      r'h2|http2|http|tcp|udp|tls|xtls|vision|rprx|hy2|hysteria2|hysteria|'
      r'anytls|any|tuic|naiveproxy|naive|shadowsocks|shadowtls|ss|wireguard|'
      r'amneziawg|awg|wg|mieru|trojan|neve|direct|cdn)';

  /// Тег протокола отделён пробелом/знаком (`Латвия • Naive`) либо приклеен
  /// через точку к имени (`Latvia.naive`, `Латвия.hy2`) — так их называют панели.
  /// Точка съедается вместе с тегом, иначе в имени остался бы хвост `Latvia.`.
  static final RegExp _channelTokenWithBoundary = RegExp(
    r'(?:(?<=^|[\s•·|/\\,;:\-–—+_(\[{])|(?<=\S)\.)'
    '$_channelToken'
    r'(?=$|[\s•·|/\\,;:\-–—+_)\]}])',
    caseSensitive: false,
  );

  static final RegExp _noiseBracketGroup = RegExp(
    r'\([\s•·|/\\,;:\-–—+_\x00]*\)'
    r'|\[[\s•·|/\\,;:\-–—+_\x00]*\]'
    r'|\{[\s•·|/\\,;:\-–—+_\x00]*\}',
  );
  static final RegExp _aroundSentinel = RegExp(
    r'[\s•·|/\\,;:\-–—+_]*\x00[\s•·|/\\,;:\-–—+_]*',
  );
  static final RegExp _edgeSeparators = RegExp(
    r'^[\s•·|/\\,;:\-–—+_]+|[\s•·|/\\,;:\-–—+_]+$',
  );
  static final RegExp _trailingIndex = RegExp(
    r'(?:^|\s)(?:[#№]\d{1,3}|\d{1,2})\s*$',
  );
  static final RegExp _ipv4Regex = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

  /// Является ли [host] IP-адресом (IPv4 или IPv6).
  static bool isIpAddress(String host) =>
      _ipv4Regex.hasMatch(host) || host.contains(':');

  /// Приводит имя одиночного узла к аккуратному виду.
  static String cleanNodeName(String name) {
    var cleaned =
        name.replaceAll('\u0000', '').replaceAll(RegExp(r'\s+'), ' ').trim();
    for (final suffix in const [' • TCP', ' • tcp', ' • UDP', ' • udp']) {
      if (cleaned.endsWith(suffix)) {
        cleaned = cleaned.substring(0, cleaned.length - suffix.length).trim();
      }
    }
    return cleaned;
  }

  /// Разбирает имя на очищенную форму, ключ сравнения и маркер канала.
  static ParsedNodeName analyze(String rawName, {String? country}) {
    final trimmed =
        rawName.replaceAll('\u0000', '').replaceAll(RegExp(r'\s+'), ' ').trim();
    final hadMarker = _channelTokenWithBoundary.hasMatch(trimmed);
    final stripped = _stripChannelNoise(trimmed);
    if (stripped.isEmpty) {
      return ParsedNodeName(
        clean: '',
        key: '',
        stemDisplay: '',
        stemKey: '',
        hadChannelMarker: hadMarker,
      );
    }
    final resolvedCountry = country ?? extractCountryCode(stripped);
    final key = _normalizeKey(stripped, country: resolvedCountry);
    final indexMatch = _trailingIndex.firstMatch(stripped);
    final rawStem = (indexMatch == null
            ? stripped
            : stripped.substring(0, indexMatch.start))
        .replaceAll(_edgeSeparators, '')
        .trim();
    final stemDisplay = rawStem.isEmpty ? stripped : rawStem;
    final stemKey = _normalizeKey(stemDisplay, country: resolvedCountry);
    return ParsedNodeName(
      clean: stripped,
      key: key,
      stemDisplay: stemDisplay,
      stemKey: stemKey,
      hadChannelMarker: hadMarker,
      hasTrailingIndex: indexMatch != null && rawStem.isNotEmpty,
    );
  }

  /// Извлекает двухбуквенный ISO-код страны из эмодзи-флага или названия.
  static String? extractCountryCode(String name) {
    final runes = name.runes.toList();
    for (var i = 0; i + 1 < runes.length; i++) {
      final first = runes[i];
      final second = runes[i + 1];
      if (_isRegionalIndicator(first) && _isRegionalIndicator(second)) {
        final a = String.fromCharCode(0x41 + (first - 0x1F1E6));
        final b = String.fromCharCode(0x41 + (second - 0x1F1E6));
        return '$a$b';
      }
    }
    final lower = name.toLowerCase();
    for (final entry in _countryNames) {
      if (entry.pattern.hasMatch(lower)) return entry.code;
    }
    return null;
  }

  static String _stripChannelNoise(String raw) {
    var marked = raw.replaceAll(_channelTokenWithBoundary, _sentinel);
    for (var i = 0; i < 3; i++) {
      marked = marked.replaceAll(_noiseBracketGroup, _sentinel);
    }
    marked = marked
        .replaceAll(_aroundSentinel, ' ')
        .replaceAllMapped(_openBracketSeparator, (m) => m.group(1)!)
        .replaceAllMapped(_closeBracketSeparator, (m) => m.group(1)!);
    return marked
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(_edgeSeparators, '')
        .trim();
  }

  static final RegExp _openBracketSeparator = RegExp(
    r'([(\[{])[\s•·|/\\,;:\-–—+_]+',
  );
  static final RegExp _closeBracketSeparator = RegExp(
    r'[\s•·|/\\,;:\-–—+_]+([)\]}])',
  );

  static String _normalizeKey(String input, {String? country}) {
    final withoutFlags = String.fromCharCodes([
      for (final r in input.runes)
        if (!_isRegionalIndicator(r)) r,
    ]);
    final normalized = withoutFlags
        .toLowerCase()
        .replaceAll(RegExp(r'[()\[\]{}•·|/\\,;:\-–—+_#№]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isNotEmpty) return normalized;
    return country == null ? '' : 'flag:$country';
  }

  static bool _isRegionalIndicator(int rune) =>
      rune >= 0x1F1E6 && rune <= 0x1F1FF;

  static final List<({RegExp pattern, String code})> _countryNames = [
    for (final item in const [
      ('united kingdom', 'GB'),
      ('great britain', 'GB'),
      ('united states', 'US'),
      ('hong kong', 'HK'),
      ('великобритания', 'GB'),
      ('нидерланды', 'NL'),
      ('netherlands', 'NL'),
      ('голландия', 'NL'),
      ('switzerland', 'CH'),
      ('швейцария', 'CH'),
      ('kazakhstan', 'KZ'),
      ('казахстан', 'KZ'),
      ('lithuania', 'LT'),
      ('singapore', 'SG'),
      ('сингапур', 'SG'),
      ('australia', 'AU'),
      ('австралия', 'AU'),
      ('германия', 'DE'),
      ('финляндия', 'FI'),
      ('франция', 'FR'),
      ('germany', 'DE'),
      ('finland', 'FI'),
      ('england', 'GB'),
      ('hungary', 'HU'),
      ('венгрия', 'HU'),
      ('romania', 'RO'),
      ('румыния', 'RO'),
      ('bulgaria', 'BG'),
      ('болгария', 'BG'),
      ('moldova', 'MD'),
      ('молдова', 'MD'),
      ('armenia', 'AM'),
      ('армения', 'AM'),
      ('georgia', 'GE'),
      ('грузия', 'GE'),
      ('ukraine', 'UA'),
      ('украина', 'UA'),
      ('belarus', 'BY'),
      ('беларусь', 'BY'),
      ('austria', 'AT'),
      ('австрия', 'AT'),
      ('estonia', 'EE'),
      ('эстония', 'EE'),
      ('ireland', 'IE'),
      ('ирландия', 'IE'),
      ('чехия', 'CZ'),
      ('czechia', 'CZ'),
      ('czech', 'CZ'),
      ('латвия', 'LV'),
      ('latvia', 'LV'),
      ('литва', 'LT'),
      ('польша', 'PL'),
      ('poland', 'PL'),
      ('россия', 'RU'),
      ('russia', 'RU'),
      ('москва', 'RU'),
      ('moscow', 'RU'),
      ('швеция', 'SE'),
      ('sweden', 'SE'),
      ('турция', 'TR'),
      ('turkey', 'TR'),
      ('türkiye', 'TR'),
      ('france', 'FR'),
      ('канада', 'CA'),
      ('canada', 'CA'),
      ('япония', 'JP'),
      ('japan', 'JP'),
      ('норвегия', 'NO'),
      ('norway', 'NO'),
      ('испания', 'ES'),
      ('spain', 'ES'),
      ('италия', 'IT'),
      ('italy', 'IT'),
      ('израиль', 'IL'),
      ('israel', 'IL'),
      ('бразилия', 'BR'),
      ('brazil', 'BR'),
      ('индия', 'IN'),
      ('india', 'IN'),
      ('корея', 'KR'),
      ('korea', 'KR'),
      ('гонконг', 'HK'),
      ('сша', 'US'),
      ('usa', 'US'),
      ('оаэ', 'AE'),
      ('uae', 'AE'),
      ('дубай', 'AE'),
      ('dubai', 'AE'),
      ('англия', 'GB'),
    ])
      (
        pattern: RegExp(
          '(?:^|[^a-zа-яё0-9])${RegExp.escape(item.$1)}'
          r'(?=$|[^a-zа-яё0-9])',
          unicode: true,
        ),
        code: item.$2,
      ),
  ];
}
