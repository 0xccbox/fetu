import 'package:meta/meta.dart';

import 'cabinet_content.dart';
import 'cabinet_text.dart';

/// Вид кнопки-ярлыка внутри плашки профиля.
enum CabinetShortcutKind {
  /// Веб-кабинет провайдера.
  cabinet,

  /// Поддержка.
  support,

  /// Устройства аккаунта.
  devices,
}

/// Кнопка плашки профиля: «Веб-кабинет», «Поддержка» или «Устройства».
@immutable
class CabinetShortcut {
  /// Создаёт кнопку; задан либо [url], либо [action].
  const CabinetShortcut({
    required this.kind,
    required this.label,
    this.icon,
    this.url,
    this.action,
  });

  /// Вид кнопки.
  final CabinetShortcutKind kind;

  /// Подпись от провайдера.
  final LocalizedText label;

  /// Имя иконки из каталога.
  final String? icon;

  /// Проверенный адрес для открытия (кабинет, поддержка).
  final String? url;

  /// Действие провайдера (управление устройствами).
  final CabinetAction? action;
}
