import 'dart:convert';

/// Кодек списка ключей дополнительных провайдеров (JSON-массив строк).
class SubscriptionIndexCodec {
  const SubscriptionIndexCodec._();

  /// Читает список ключей; повреждённые данные дают пустой список.
  static List<String> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const <String>[];
    try {
      final data = jsonDecode(raw);
      if (data is! List) return const <String>[];
      final seen = <String>{};
      return [
        for (final item in data)
          if (item is String && item.isNotEmpty && seen.add(item)) item,
      ];
    } catch (_) {
      return const <String>[];
    }
  }

  /// Сериализует список ключей.
  static String encode(Iterable<String> keys) => jsonEncode(keys.toList());
}
