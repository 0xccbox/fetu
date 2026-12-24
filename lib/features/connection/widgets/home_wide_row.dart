import 'package:material_ui/material_ui.dart';

import '../../../design_system/layout/app_breakpoints.dart';

/// Ряд широкого layout главного экрана (от [WindowSizeClass.medium]): слева
/// список серверов, справа панель подключения, между ними разделитель.
///
/// Ширина списка зависит от окна ([AppBreakpoints.wideListWidth]), а не
/// фиксированные 50%: на узком окне Windows список не сжимается до нечитаемого,
/// а на широком мониторе панель статуса получает всё свободное место.
class HomeWideRow extends StatelessWidget {
  /// Создаёт ряд широкого layout.
  const HomeWideRow({
    super.key,
    required this.left,
    required this.middle,
    required this.right,
    this.contentWidth = AppBreakpoints.appMaxWidth,
  });

  /// Левая колонка (список серверов).
  final Widget left;

  /// Разделитель колонок.
  final Widget middle;

  /// Правая колонка (панель подключения).
  final Widget right;

  /// Максимальная ширина содержимого по центру экрана.
  final double contentWidth;

  @override
  Widget build(BuildContext context) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentWidth),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                SizedBox(
                  width: AppBreakpoints.wideListWidth(constraints.maxWidth),
                  child: left,
                ),
                middle,
                Expanded(child: right),
              ],
            ),
          ),
        ),
      );
}
