/// Чистка названий серверов от служебных префиксов провайдера.
///
/// Провайдеры часто отдают имя узла с ведущим эмодзи-флагом
/// (`🇳🇱 Amsterdam`). В списках флаг рисуется отдельным виджетом, а в
/// системных уведомлениях эмодзи-флаги на половине устройств превращаются
/// в пустые квадраты — поэтому имя нужно нормализовать до показа.
library;

/// Ведущие эмодзи-флаги в названии сервера.
final RegExp _leadingFlags =
    RegExp(r'^(?:[\u{1F1E6}-\u{1F1FF}]{2}\s*)+', unicode: true);

/// Убирает ведущие эмодзи-флаги из названия сервера.
String stripLeadingFlags(String raw) =>
    raw.replaceFirst(_leadingFlags, '').trim();

/// Название узла без флага; пустое имя заменяется на [fallback].
///
/// [raw] — имя из подписки, [fallback] — запасная подпись (адрес или id).
String cleanServerName(String raw, {required String fallback}) {
  final name = stripLeadingFlags(raw);
  return name.isEmpty ? fallback : name;
}
