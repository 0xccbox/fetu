/// Тексты кабинета: очистка от опасных символов и выбор языка.
///
/// Тексты показываются как обычный текст (без HTML/Markdown), поэтому
/// «разметки» здесь нет. Но строки от провайдера могут содержать скрытые
/// символы (RTL-подмена, нулевая ширина), которыми подделывают домены в
/// подписях, — они вырезаются.
library;

import 'package:meta/meta.dart';

/// Очистка строк, пришедших от провайдера.
abstract final class CabinetTextSanitizer {
  static final RegExp _invisible = RegExp(
    '[\\u0000-\\u0008\\u000B-\\u001F\\u007F-\\u009F\\u200B-\\u200F'
    '\\u2028-\\u202F\\u2060-\\u206F\\uFEFF]',
  );
  static final RegExp _spaces = RegExp(r'[ \t]+');
  static final RegExp _manyBreaks = RegExp(r'\n{3,}');
  static final RegExp _longIdDigits = RegExp(r'\d{6,}');
  static final RegExp _accountMetaMarker = RegExp(
    r'(?:дн\.|дней|день|дня|days?|day\b|осталось|истека|expire)',
    caseSensitive: false,
  );
  static final RegExp _metaSeparators = RegExp(r'[|·•]');

  /// Возвращает очищенную строку или `null`, если [raw] — не строка/пусто.
  ///
  /// [multiline] разрешает переводы строк (для текста сообщений).
  static String? clean(
    Object? raw, {
    required int maxLength,
    bool multiline = false,
  }) {
    if (raw is! String) return null;
    var text = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (!multiline) text = text.replaceAll('\n', ' ');
    text = text.replaceAll(_invisible, '').replaceAll(_spaces, ' ').trim();
    if (multiline) text = text.replaceAll(_manyBreaks, '\n\n');
    if (text.isEmpty) return null;
    if (text.length > maxLength) {
      text = '${text.substring(0, maxLength - 1).trimRight()}…';
    }
    return text;
  }

  /// Убирает из текста объявления строки со сводкой профиля панели.
  ///
  /// Панели Remnawave, 3x-UI и S-UI подставляют в `announce` строку вроде
  /// «⏳ 0 дн. | 👤 8275336760 | 📄 ch7zuqq5». Это данные аккаунта, а не
  /// объявление: на главном экране они лишние, а в кабинете уже показаны.
  static String stripAccountMetaLines(String text) {
    final lines = text.split('\n');
    final kept = <String>[];
    for (final line in lines) {
      if (!_isAccountMetaLine(line)) kept.add(line);
    }
    return kept.join('\n').replaceAll(_manyBreaks, '\n\n').trim();
  }

  static bool _isAccountMetaLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || !_longIdDigits.hasMatch(trimmed)) return false;
    final parts = trimmed
        .split(_metaSeparators)
        .where((part) => part.trim().isNotEmpty)
        .length;
    if (parts < 2) return false;
    return _accountMetaMarker.hasMatch(trimmed) || parts >= 3;
  }

  /// Дата ISO 8601 или `null` (любой не-строковый ввод безопасен).
  static DateTime? date(Object? raw) =>
      raw is String ? DateTime.tryParse(raw.trim()) : null;

  /// Булево значение или [fallback] для любого другого типа.
  static bool flag(Object? raw, {required bool fallback}) =>
      raw is bool ? raw : fallback;

  /// Идентификатор: латиница, цифры, `_ - . :`; иначе `null`.
  static String? cleanId(Object? raw, {required int maxLength}) {
    if (raw is! String) return null;
    final text = raw.trim();
    if (text.isEmpty || text.length > maxLength) return null;
    return RegExp(r'^[A-Za-z0-9_.:\-]+$').hasMatch(text) ? text : null;
  }
}

/// Текст, который провайдер может дать строкой или картой «язык → текст».
@immutable
class LocalizedText {
  /// Создаёт текст из готовой карты значений (ключ `*` — для любого языка).
  const LocalizedText(this.values);

  /// Текст без привязки к языку.
  factory LocalizedText.plain(String text) => LocalizedText({'*': text});

  /// Ключ «для любого языка».
  static const String anyLanguage = '*';

  static const int _maxLanguages = 12;
  static final RegExp _languageKey = RegExp(r'^[a-z]{2,3}(-[a-z0-9]{2,8})?$');

  /// Значения по языкам.
  final Map<String, String> values;

  /// Разбирает строку или карту; `null`, если пригодного текста нет.
  static LocalizedText? parse(
    Object? raw, {
    required int maxLength,
    bool multiline = false,
  }) {
    if (raw is String) {
      final text = CabinetTextSanitizer.clean(
        raw,
        maxLength: maxLength,
        multiline: multiline,
      );
      return text == null ? null : LocalizedText.plain(text);
    }
    if (raw is! Map) return null;
    final result = <String, String>{};
    for (final entry in raw.entries) {
      if (result.length >= _maxLanguages) break;
      final key = entry.key;
      if (key is! String) continue;
      final lang = key.trim().toLowerCase().replaceAll('_', '-');
      if (lang != 'default' &&
          lang != anyLanguage &&
          !_languageKey.hasMatch(lang)) {
        continue;
      }
      final text = CabinetTextSanitizer.clean(
        entry.value,
        maxLength: maxLength,
        multiline: multiline,
      );
      if (text != null) result[lang == 'default' ? anyLanguage : lang] = text;
    }
    return result.isEmpty ? null : LocalizedText(Map.unmodifiable(result));
  }

  /// Копия без строк со сводкой профиля; `null`, если не осталось текста.
  LocalizedText? withoutAccountMetaLines() {
    final cleaned = <String, String>{};
    for (final entry in values.entries) {
      final text = CabinetTextSanitizer.stripAccountMetaLines(entry.value);
      if (text.isNotEmpty) cleaned[entry.key] = text;
    }
    return cleaned.isEmpty ? null : LocalizedText(Map.unmodifiable(cleaned));
  }

  /// Текст для языка [languageTag] (`ru`, `en`, `pt-BR`).
  ///
  /// Порядок: точное совпадение → основной язык → `*` → `en` → `ru` → первый.
  String resolve(String languageTag) {
    final tag = languageTag.toLowerCase().replaceAll('_', '-');
    final base = tag.split('-').first;
    return values[tag] ??
        values[base] ??
        values[anyLanguage] ??
        values['en'] ??
        values['ru'] ??
        values.values.first;
  }

  /// JSON-форма: строка для одного текста, иначе карта.
  Object toJson() => values.length == 1 && values.containsKey(anyLanguage)
      ? values[anyLanguage]!
      : values;

  @override
  bool operator ==(Object other) =>
      other is LocalizedText && _mapEquals(other.values, values);

  @override
  int get hashCode => Object.hashAllUnordered(
        values.entries.map((e) => Object.hash(e.key, e.value)),
      );

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}
