/// Умный нечёткий и двуязычный поиск для каталогов сайтов и Android-приложений.
///
/// Разбирает реальный ввод с мобильной клавиатуры:
/// - прямое совпадение, домен и очистка от `https://` / `www.`,
/// - перепутанная раскладка (`c,th` → `сбер`, `нщгегиу` → `youtube`),
/// - промахи по соседним клавишам (`.туп` → `ютуп`, `с,ер` → `сбер`),
/// - русская фонетика (`ютуп` ≈ `ютуб`, `инстограм` ≈ `инстаграм`),
/// - взаимная транслитерация (`озон` ↔ `ozon`, `сбер` ↔ `sber`),
/// - опечатки (Damerau-Levenshtein для запросов от 3 символов).
library;

import 'dart:math' as math;

/// Предварительно нормализованный запрос пользователя (готовится 1 раз на ввод).
class PreparedSearchQuery {
  const PreparedSearchQuery._({
    required this.rawLower,
    required this.directVariants,
    required this.fuzzyVariants,
    required this.phoneticVariants,
    this.wordQueries = const <PreparedSearchQuery>[],
  });

  /// Исходный запрос в нижнем регистре.
  final String rawLower;

  /// Точные и раскладочно-транслитные варианты (для коротких и точных проверок).
  final List<String> directVariants;

  /// Варианты для нечёткого поиска по опечаткам.
  final List<String> fuzzyVariants;

  /// Фонетически нормализованные русские варианты.
  final List<String> phoneticVariants;

  /// Подзапросы по отдельным словам (для многословного ввода с опечаткой).
  final List<PreparedSearchQuery> wordQueries;

  /// Строка пустая — поиск не фильтрует.
  bool get isEmpty => rawLower.isEmpty;
}

/// Чистый движок сопоставления поискового запроса со строками каталога.
abstract final class SmartSearchMatcher {
  static const String _qwerty = 'qwertyuiop[]asdfghjkl;\'zxcvbnm,.`';
  static const String _jcuken = 'йцукенгшщзхъфывапролджэячсмитьбюё';

  static final Map<String, String> _enToRuLayout = <String, String>{
    for (var i = 0; i < _qwerty.length; i++) _qwerty[i]: _jcuken[i],
  };

  static final Map<String, String> _ruToEnLayout = <String, String>{
    for (var i = 0; i < _qwerty.length; i++) _jcuken[i]: _qwerty[i],
  };

  static final RegExp _hasCyrillic = RegExp(r'[а-яё]');
  static final RegExp _hasLatin = RegExp(r'[a-z]');
  static final RegExp _tokenSplit = RegExp(r'[\s._\-/,|:+]+');

  /// Готовит набор вариантов запроса 1 раз перед сканированием каталога.
  static PreparedSearchQuery prepare(String rawInput) =>
      _prepareInternal(rawInput, splitWords: true);

  static PreparedSearchQuery _prepareInternal(
    String rawInput, {
    required bool splitWords,
  }) {
    final q = rawInput.trim().toLowerCase();
    if (q.isEmpty) {
      return const PreparedSearchQuery._(
        rawLower: '',
        directVariants: <String>[],
        fuzzyVariants: <String>[],
        phoneticVariants: <String>[],
      );
    }

    final direct = <String>{q};
    final cleanDomainish = _stripUrlNoise(q);
    if (cleanDomainish.isNotEmpty) direct.add(cleanDomainish);

    // Перевод раскладки EN→RU (если введено латиницей/пунктуацией).
    final swappedToRu = _mapChars(q, _enToRuLayout);
    if (_hasCyrillic.hasMatch(swappedToRu)) {
      direct.add(swappedToRu);
    }

    // Перевод раскладки RU→EN (если английский бренд введён в русской раскладке).
    if (_hasCyrillic.hasMatch(q)) {
      final swappedToEn = _mapChars(q, _ruToEnLayout);
      if (_hasLatin.hasMatch(swappedToEn)) {
        direct.add(swappedToEn);
      }
      // На мобильной русской клавиатуре вместо «ю» часто ставится «.», вместо «б» — «,».
      if (q.contains('.') || q.contains(',')) {
        final dotFixed = q.replaceAll('.', 'ю').replaceAll(',', 'б');
        direct.add(dotFixed);
        final stripped = q.replaceAll(RegExp(r'[.,/]+'), '');
        if (stripped.length >= 2) direct.add(stripped);
      }
    }

    // Двусторонняя транслитерация, чтобы «озон» находил «Ozon», а «sber» — «Сбер».
    for (final v in direct.toList(growable: false)) {
      if (_hasCyrillic.hasMatch(v)) {
        final tr = translitRuToEn(v);
        if (tr.length >= 2) direct.add(tr);
      } else if (_hasLatin.hasMatch(v)) {
        final tr = translitEnToRu(v);
        if (tr.length >= 2) direct.add(tr);
      }
    }

    final phonetic = <String>{};
    for (final v in direct) {
      if (_hasCyrillic.hasMatch(v)) {
        final p = phoneticRu(v);
        if (p.length >= 2) phonetic.add(p);
      }
    }

    // Для 3-буквенного нечёткого поиска берём только исходный запрос и его
    // фонетику, а для синтетических вариантов раскладки/транслита требуем 4+ символов.
    final fuzzy = <String>{
      if (q.length >= 3) q,
      for (final p in phonetic)
        if (p.length >= 3) p,
      for (final d in direct)
        if (d.length >= 4) d,
    };

    final words = splitWords
        ? q
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    return PreparedSearchQuery._(
      rawLower: q,
      directVariants: direct.toList(growable: false),
      fuzzyVariants: fuzzy.toList(growable: false),
      phoneticVariants: phonetic.toList(growable: false),
      wordQueries: words.length >= 2
          ? [for (final w in words) _prepareInternal(w, splitWords: false)]
          : const <PreparedSearchQuery>[],
    );
  }

  /// Возвращает балл релевантности (`0` — не подходит, чем выше — тем ближе к началу).
  static int score(
    PreparedSearchQuery query, {
    required Iterable<String> primaryTexts,
    Iterable<String> secondaryTexts = const <String>[],
  }) {
    if (query.isEmpty) return 1;

    final best = _scoreFields(
      query,
      primaryTexts: primaryTexts,
      secondaryTexts: secondaryTexts,
    );
    if (best >= 900 || query.wordQueries.isEmpty) return best;

    // Многословный запрос («яндекс мзуыка»): суммируем балл каждого слова.
    var sum = 0;
    for (final wq in query.wordQueries) {
      final ws = _scoreFields(
        wq,
        primaryTexts: primaryTexts,
        secondaryTexts: secondaryTexts,
      );
      if (ws <= 0) return best;
      sum += ws;
    }
    final avg = (sum ~/ query.wordQueries.length) + 120;
    return avg > best ? avg : best;
  }

  static int _scoreFields(
    PreparedSearchQuery query, {
    required Iterable<String> primaryTexts,
    required Iterable<String> secondaryTexts,
  }) {
    var best = 0;
    for (final raw in primaryTexts) {
      final s = _scoreText(query, raw, isPrimary: true);
      if (s > best) best = s;
      if (best >= 1000) return best;
    }
    if (best >= 700) return best;

    for (final raw in secondaryTexts) {
      final s = _scoreText(query, raw, isPrimary: false);
      if (s > best) best = s;
      if (best >= 700) return best;
    }
    return best;
  }

  static int _scoreText(
    PreparedSearchQuery query,
    String rawText, {
    required bool isPrimary,
  }) {
    final text = rawText.trim().toLowerCase();
    if (text.isEmpty) return 0;

    final weight = isPrimary ? 100 : 0;
    final tokens = text
        .split(_tokenSplit)
        .where((t) => t.isNotEmpty)
        .toList(growable: false);

    // 1. Точное совпадение с исходным запросом / префикс.
    if (text == query.rawLower) return 1000 + weight;
    if (text.startsWith(query.rawLower)) return 850 + weight;
    for (final tok in tokens) {
      if (tok == query.rawLower) return 920 + weight;
      if (tok.startsWith(query.rawLower)) return 800 + weight;
    }

    // 2. Варианты с раскладкой, исправлением «.»→«ю» и транслитерацией.
    final singleChar = query.rawLower.length == 1;
    for (final variant in query.directVariants) {
      if (singleChar && variant != query.rawLower) continue;
      if (text == variant) return 860 + weight;
      if (variant.length >= 3 && text.startsWith(variant)) return 740 + weight;
      for (final tok in tokens) {
        if (tok == variant) return 820 + weight;
        if (variant.length >= 3 && tok.startsWith(variant)) {
          return 700 + weight;
        }
      }
      if ((variant == query.rawLower || variant.length >= 3) &&
          variant.length >= 2 &&
          text.contains(variant)) {
        return 520 + weight;
      }
    }
    if (singleChar) return 0;

    // 3. Фонетика для кириллицы (например «ютуп» / «.туп» ↔ «ютуб»).
    if (_hasCyrillic.hasMatch(text)) {
      final textPhonetic = phoneticRu(text);
      final tokenPhonetics = [
        for (final tok in tokens)
          if (tok.length >= 2) phoneticRu(tok),
      ];
      for (final pv in query.phoneticVariants) {
        if (textPhonetic == pv) return 760 + weight;
        if (pv.length >= 3 && textPhonetic.startsWith(pv)) return 640 + weight;
        for (final tp in tokenPhonetics) {
          if (tp == pv) return 720 + weight;
          if (pv.length >= 3 && tp.startsWith(pv)) return 610 + weight;
          if (pv.length >= 3 && tp.contains(pv)) return 460 + weight;
        }
      }
    }

    // 4. Опечатки (Damerau-Levenshtein) для запросов длиной от 3 символов.
    if (query.fuzzyVariants.isEmpty) return 0;
    final candidateTokens = <String>{
      ...tokens,
      for (final tok in tokens)
        if (_hasCyrillic.hasMatch(tok) && tok.length >= 3) phoneticRu(tok),
    };
    var bestFuzzy = 0;
    for (final qv in query.fuzzyVariants) {
      if (!isPrimary && qv.length < 4) continue;
      final maxDist = qv.length >= 6 ? 2 : 1;
      for (final cand in candidateTokens) {
        if ((cand.length - qv.length).abs() > maxDist) continue;
        final dist = _damerauLevenshtein(qv, cand, maxDist: maxDist);
        if (dist <= maxDist) {
          final isExactFullText = cand == text ||
              (_hasCyrillic.hasMatch(text) && cand == phoneticRu(text));
          final score = 320 -
              dist * 70 +
              (isPrimary ? 40 : 0) +
              (isExactFullText ? 20 : 0);
          if (score > bestFuzzy) bestFuzzy = score;
        }
      }
    }
    return bestFuzzy;
  }

  /// Русская фонетическая нормализация: сглаживает опечатки б/п, т/д, к/г, о/а.
  static String phoneticRu(String input) {
    final buf = StringBuffer();
    String? prev;
    for (final rune in input.toLowerCase().runes) {
      var ch = String.fromCharCode(rune);
      ch = switch (ch) {
        'ё' => 'е',
        'й' => 'и',
        'щ' => 'ш',
        'п' => 'б',
        'т' => 'д',
        'к' => 'г',
        'ф' => 'в',
        'с' => 'з',
        'ш' => 'ж',
        'о' => 'а',
        'ъ' || 'ь' => '',
        _ => ch,
      };
      if (ch.isEmpty || ch == prev) continue;
      buf.write(ch);
      prev = ch;
    }
    return buf.toString();
  }

  /// Простая транслитерация кириллицы в латиницу (для поиска английских имён приложений).
  static String translitRuToEn(String input) {
    const map = <String, String>{
      'а': 'a',
      'б': 'b',
      'в': 'v',
      'г': 'g',
      'д': 'd',
      'е': 'e',
      'ё': 'e',
      'ж': 'zh',
      'з': 'z',
      'и': 'i',
      'й': 'y',
      'к': 'k',
      'л': 'l',
      'м': 'm',
      'н': 'n',
      'о': 'o',
      'п': 'p',
      'р': 'r',
      'с': 's',
      'т': 't',
      'у': 'u',
      'ф': 'f',
      'х': 'kh',
      'ц': 'ts',
      'ч': 'ch',
      'ш': 'sh',
      'щ': 'shch',
      'ъ': '',
      'ы': 'y',
      'ь': '',
      'э': 'e',
      'ю': 'yu',
      'я': 'ya',
    };
    final out = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      out.write(map[ch] ?? ch);
    }
    return out.toString();
  }

  /// Простая обратная транслитерация латиницы в кириллицу (`sber` → `сбер`).
  static String translitEnToRu(String input) {
    final s = input.toLowerCase();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i + 1 < s.length) {
        final pair = s.substring(i, i + 2);
        final mapped = switch (pair) {
          'sh' => 'ш',
          'ch' => 'ч',
          'zh' => 'ж',
          'yu' => 'ю',
          'ya' => 'я',
          'yo' => 'ё',
          'kh' => 'х',
          'ts' => 'ц',
          'oo' => 'у',
          'ee' => 'и',
          _ => null,
        };
        if (mapped != null) {
          out.write(mapped);
          i++;
          continue;
        }
      }
      final ch = s[i];
      out.write(
        switch (ch) {
          'a' => 'а',
          'b' => 'б',
          'c' => 'к',
          'd' => 'д',
          'e' => 'е',
          'f' => 'ф',
          'g' => 'г',
          'h' => 'х',
          'i' => 'и',
          'j' => 'дж',
          'k' => 'к',
          'l' => 'л',
          'm' => 'м',
          'n' => 'н',
          'o' => 'о',
          'p' => 'п',
          'q' => 'к',
          'r' => 'р',
          's' => 'с',
          't' => 'т',
          'u' => 'у',
          'v' => 'в',
          'w' => 'в',
          'x' => 'кс',
          'y' => 'и',
          'z' => 'з',
          _ => ch,
        },
      );
    }
    return out.toString();
  }

  static String _stripUrlNoise(String q) {
    var v = q;
    final idx = v.indexOf('://');
    if (idx != -1) v = v.substring(idx + 3);
    if (v.startsWith('www.')) v = v.substring(4);
    final slash = v.indexOf('/');
    if (slash != -1) v = v.substring(0, slash);
    return v;
  }

  static String _mapChars(String input, Map<String, String> table) {
    final out = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      out.write(table[ch] ?? ch);
    }
    return out.toString();
  }

  static int _damerauLevenshtein(
    String a,
    String b, {
    required int maxDist,
  }) {
    final n = a.length;
    final m = b.length;
    if ((n - m).abs() > maxDist) return maxDist + 1;
    var prev2 = List<int>.filled(m + 1, 0);
    var prev1 = List<int>.generate(m + 1, (j) => j);
    var curr = List<int>.filled(m + 1, 0);
    for (var i = 1; i <= n; i++) {
      curr[0] = i;
      var rowMin = i;
      final ai = a.codeUnitAt(i - 1);
      for (var j = 1; j <= m; j++) {
        final cost = ai == b.codeUnitAt(j - 1) ? 0 : 1;
        var v = math.min(
          math.min(prev1[j] + 1, curr[j - 1] + 1),
          prev1[j - 1] + cost,
        );
        if (i > 1 &&
            j > 1 &&
            ai == b.codeUnitAt(j - 2) &&
            a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
          v = math.min(v, prev2[j - 2] + 1);
        }
        curr[j] = v;
        if (v < rowMin) rowMin = v;
      }
      if (rowMin > maxDist) return maxDist + 1;
      final tmp = prev2;
      prev2 = prev1;
      prev1 = curr;
      curr = tmp;
    }
    return prev1[m];
  }
}
