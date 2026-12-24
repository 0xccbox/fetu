import 'package:material_ui/material_ui.dart';

import 'settings_card.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Ряд настройки с капсулой-значением, по нажатию раскрывающий мини-окно.
///
/// И тап по всей строке, и тап по капсуле открывают окно рядом с капсулой —
/// так же, как бейдж канала на главном экране. [onOpen] получает контекст
/// капсулы-якоря. Зелёная подсветка капсулы — признак включённой настройки.
class SettingsPopoverRow extends StatefulWidget {
  /// Создаёт ряд.
  const SettingsPopoverRow({
    super.key,
    required this.icon,
    required this.title,
    required this.valueLabel,
    required this.onOpen,
    this.subtitle,
    this.active = false,
    this.autofocus = false,
  });

  /// Иконка бейджа слева.
  final IconData icon;

  /// Название настройки.
  final String title;

  /// Пояснение под названием.
  final String? subtitle;

  /// Текущее значение в капсуле.
  final String valueLabel;

  /// Подсвечивать ли значение брендом: включённая настройка/защита
  /// (выбранные тема/язык/режим остаются нейтральными).
  final bool active;

  /// Запрашивать ли фокус сразу при открытии экрана.
  final bool autofocus;

  /// Открывает мини-окно, привязанное к контексту [anchor].
  final void Function(BuildContext anchor) onOpen;

  @override
  State<SettingsPopoverRow> createState() => _SettingsPopoverRowState();
}

/// Хранит ключ капсулы: по нему считается положение мини-окна.
class _SettingsPopoverRowState extends State<SettingsPopoverRow> {
  final GlobalKey _pillKey = GlobalKey();

  /// Открывает окно от капсулы-значения (и по тапу на строке, и на капсуле).
  void _open() {
    final anchor = _pillKey.currentContext;
    if (anchor != null) widget.onOpen(anchor);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      autofocus: widget.autofocus,
      leading: SettingsIconBadge(icon: widget.icon),
      title: widget.title,
      subtitle: widget.subtitle,
      trailing: ExcludeFocus(
        child: ExcludeSemantics(
          child: SettingsValuePill(
            key: _pillKey,
            label: widget.valueLabel,
            active: widget.active,
          ),
        ),
      ),
      onTap: _open,
    );
  }
}
