import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_card.dart';
import 'settings_expandable_tile.dart';

/// Сворачиваемая группа настроек: одна карточка с заголовком и строками внутри.
///
/// Всегда стартует свёрнутой, состояние раскрытия у каждой группы своё —
/// открытие одной не закрывает другие. В свёрнутом виде под названием
/// показывается короткая сводка [summary] (текущее значение или перечень).
class SettingsGroup extends StatelessWidget {
  /// Создаёт группу; [divider] вставляется между [rows].
  const SettingsGroup({
    super.key,
    required this.icon,
    required this.title,
    required this.divider,
    required this.rows,
    this.summary,
    this.autofocus = false,
  });

  /// Иконка заголовка.
  final IconData icon;

  /// Название группы.
  final String title;

  /// Сводка под названием в свёрнутом виде.
  final String? summary;

  /// Разделитель между строками.
  final Widget divider;

  /// Строки настроек группы.
  final List<Widget> rows;

  /// Даёт ли заголовок фокус при открытии экрана.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      child: SettingsExpandableTile(
        leading: SettingsIconBadge(icon: icon),
        title: title,
        subtitle: summary,
        autofocus: autofocus,
        children: [
          for (var i = 0; i < rows.length; i++)
            AppStaggeredReveal(
              index: i,
              offset: const Offset(0, 0.06),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i > 0) divider,
                  rows[i],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
