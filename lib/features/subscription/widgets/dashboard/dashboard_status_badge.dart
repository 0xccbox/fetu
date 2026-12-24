import 'package:material_ui/material_ui.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../models/cabinet_metric.dart';
import 'cabinet_ui_support.dart';

/// Ярлычок статуса аккаунта, «врезанный» в верхнюю грань плашки профиля.
///
/// Повторяет бейдж «Защищено» с главного экрана: полупрозрачная капсула с
/// цветным кантом. Для успешного статуса заливка бренд-цветом, для остальных —
/// мягкий тон.
class DashboardStatusBadge extends StatelessWidget {
  /// Создаёт ярлычок с подписью [label] и тоном [tone].
  const DashboardStatusBadge({
    super.key,
    required this.label,
    required this.tone,
  });

  /// Человеческая подпись статуса («Активна», «Истекла»).
  final String label;

  /// Тон оформления.
  final CabinetTone tone;

  IconData get _icon => switch (tone) {
        CabinetTone.success => Icons.verified_user_rounded,
        CabinetTone.warning => Icons.error_outline_rounded,
        CabinetTone.danger => Icons.gpp_maybe_rounded,
        CabinetTone.info => Icons.info_outline_rounded,
        CabinetTone.neutral => Icons.shield_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = cabinetToneColor(context, tone);
    final solid = tone == CabinetTone.success;
    final foreground = solid ? AppColors.onBrandFor(theme.brightness) : color;

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Material(
        // Подложка цвета фона «вырезает» ярлычок из рамки плашки.
        color: theme.scaffoldBackgroundColor,
        shape: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Container(
            constraints: const BoxConstraints(minHeight: 24),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: ShapeDecoration(
              color: solid ? color : color.withValues(alpha: 0.14),
              shape: StadiumBorder(
                side:
                    BorderSide(color: color.withValues(alpha: 0.9), width: 0.9),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_icon, size: 13, color: foreground),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
