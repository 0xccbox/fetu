/// Генерация уникальных локальных идентификаторов записей.
///
/// `DateTime.now().microsecondsSinceEpoch` на части платформ (особенно Windows)
/// имеет разрешение грубее одной микросекунды, а быстрые операции и параллельные
/// вызовы попадают в один тик часов. Совпадение ID приводит к тому, что удаление
/// или редактирование одной записи затрагивает сразу несколько. Эти функции
/// гарантируют уникальность относительно уже известных ID.
library;

/// Возвращает ID вида `<prefix><stamp>`, отсутствующий в [existingIds].
///
/// При занятой метке сдвигает её на +1 мкс, пока не найдёт свободную.
/// [nowMicros] подменяется в тестах для детерминированного воспроизведения.
String uniqueTimestampId({
  required String prefix,
  required Iterable<String> existingIds,
  int? nowMicros,
}) {
  final taken = existingIds.toSet();
  var stamp = nowMicros ?? DateTime.now().microsecondsSinceEpoch;
  var candidate = '$prefix$stamp';
  while (taken.contains(candidate)) {
    stamp++;
    candidate = '$prefix$stamp';
  }
  return candidate;
}

/// Разводит повторяющиеся и пустые `id` в уже сохранённом списке [items].
///
/// Первое вхождение каждого непустого ID сохраняется без изменений, порядок
/// элементов не меняется. Если дублей нет, возвращает тот же самый экземпляр
/// [items] (`identical`), чтобы вызывающий мог не пересохранять данные зря.
List<T> dedupeIds<T>(
  List<T> items, {
  required String Function(T item) idOf,
  required T Function(T item, String newId) withId,
  String fallbackPrefix = 'item:',
  int? nowMicros,
}) {
  final reserved = <String>{
    for (final item in items)
      if (idOf(item).isNotEmpty) idOf(item),
  };
  final seen = <String>{};
  var stamp = nowMicros ?? DateTime.now().microsecondsSinceEpoch;
  var changed = false;
  final result = <T>[];

  for (final item in items) {
    final id = idOf(item);
    if (id.isNotEmpty && seen.add(id)) {
      result.add(item);
      continue;
    }
    final prefix = id.isEmpty ? fallbackPrefix : '$id~';
    final fresh = uniqueTimestampId(
      prefix: prefix,
      existingIds: <String>{...reserved, ...seen},
      nowMicros: stamp++,
    );
    seen.add(fresh);
    changed = true;
    result.add(withId(item, fresh));
  }
  return changed ? List<T>.unmodifiable(result) : items;
}
