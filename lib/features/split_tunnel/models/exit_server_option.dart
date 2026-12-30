/// Вариант сервера для выбора в меню «Через сервер…».
///
/// Только читаемая сводка: адреса и ключи в UI не попадают. Недоступный
/// вариант (каскад, модульный транспорт, исчезнувший узел) нельзя выбрать,
/// но его имя показывается, чтобы пользователь понял причину.
library;

import 'package:meta/meta.dart';

/// Сервер, доступный (или нет) для закрепления за приложением.
@immutable
class ExitServerOption {
  /// Создаёт вариант выбора.
  const ExitServerOption({
    required this.id,
    required this.name,
    required this.countryCode,
    this.unavailableReason,
  });

  /// Идентификатор узла, который сохраняется в `SplitRule.exitServerId`.
  final String id;

  /// Название сервера для пользователя.
  final String name;

  /// ISO-код страны (`US`, `LV`, ...).
  final String countryCode;

  /// Причина недоступности выбора; `null` — сервер можно закрепить.
  final String? unavailableReason;

  /// Можно ли выбрать этот сервер сейчас.
  bool get selectable => unavailableReason == null;

  /// Короткая подпись «США · Имя» для пилюли правила.
  String shortLabel(String countryLabel) {
    final clean = name.trim();
    return clean.isEmpty ? countryLabel : '$countryLabel · $clean';
  }
}
