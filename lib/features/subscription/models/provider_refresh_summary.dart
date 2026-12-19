import 'package:meta/meta.dart';

/// Итог одновременного обновления подписок всех провайдеров.
@immutable
class ProviderRefreshSummary {
  /// Создаёт итог: [total] подписок с ссылкой обновления, [updated] успешных.
  const ProviderRefreshSummary({
    required this.total,
    required this.updated,
  })  : assert(updated >= 0 && updated <= total),
        failed = total - updated;

  /// Провайдеров с ссылкой обновления не нашлось.
  const ProviderRefreshSummary.empty()
      : total = 0,
        updated = 0,
        failed = 0;

  /// Сколько подписок участвовало в обновлении.
  final int total;

  /// Сколько обновилось без ошибки.
  final int updated;

  /// Сколько не обновилось.
  final int failed;

  /// Обновлять было нечего.
  bool get isEmpty => total == 0;
}
