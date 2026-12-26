import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_error_action_pill.dart';

/// Центрированное тело карточки для паузы защиты (Kill Switch или смена IP).
///
/// Симметрично повторяет ось «На паузе» сверху и единой капсулы режимов
/// снизу: маршрут смены адреса — отдельной неразрывной строкой (всегда LTR),
/// пояснение — по центру без «висящего» слова, две кнопки — равной ширины
/// по обе стороны от центра карточки.
class ProtectionPauseBody extends StatelessWidget {
  /// Создаёт тело паузы защиты.
  const ProtectionPauseBody({
    super.key,
    required this.message,
    this.route,
    this.primaryLabel,
    this.primaryIcon,
    this.onPrimary,
    this.secondaryLabel,
    this.secondaryIcon,
    this.onSecondary,
  });

  /// Короткое спокойное пояснение для человека.
  final String message;

  /// Необязательная пара адресов (`RU (46.191.•.47) → PL (31.76.•.252)`).
  final String? route;

  /// Подпись главного действия.
  final String? primaryLabel;

  /// Иконка главного действия.
  final IconData? primaryIcon;

  /// Обработчик главного действия.
  final VoidCallback? onPrimary;

  /// Подпись вторичного действия.
  final String? secondaryLabel;

  /// Иконка вторичного действия.
  final IconData? secondaryIcon;

  /// Обработчик вторичного действия.
  final VoidCallback? onSecondary;

  static const double _equalRowMinWidth = 230;
  static const double _actionGap = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final warning = AppColors.warningFor(theme.brightness);
    final isDark = theme.brightness == Brightness.dark;
    final hasPrimary = primaryLabel != null && onPrimary != null;
    final hasSecondary = secondaryLabel != null && onSecondary != null;
    final hasActions = hasPrimary || hasSecondary;
    final routeText = route?.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        hasActions ? 4 : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (routeText != null && routeText.isNotEmpty) ...[
            Directionality(
              textDirection: TextDirection.ltr,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                decoration: ShapeDecoration(
                  color: warning.withValues(alpha: isDark ? 0.14 : 0.10),
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: warning.withValues(alpha: isDark ? 0.28 : 0.22),
                      width: 0.7,
                    ),
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    routeText,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: AppTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: routeText != null && routeText.isNotEmpty
                  ? scheme.onSurfaceVariant
                  : scheme.onSurface,
              height: 1.32,
            ),
          ),
          if (hasActions) ...[
            const SizedBox(height: 4),
            _PauseActionRow(
              primaryLabel: hasPrimary ? primaryLabel : null,
              primaryIcon: primaryIcon,
              onPrimary: onPrimary,
              secondaryLabel: hasSecondary ? secondaryLabel : null,
              secondaryIcon: secondaryIcon,
              onSecondary: onSecondary,
            ),
          ],
        ],
      ),
    );
  }
}

class _PauseActionRow extends StatelessWidget {
  const _PauseActionRow({
    this.primaryLabel,
    this.primaryIcon,
    this.onPrimary,
    this.secondaryLabel,
    this.secondaryIcon,
    this.onSecondary,
  });

  final String? primaryLabel;
  final IconData? primaryIcon;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final IconData? secondaryIcon;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final hasPrimary = primaryLabel != null && onPrimary != null;
    final hasSecondary = secondaryLabel != null && onSecondary != null;
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;

    Widget buildPrimary({required bool expand}) => ConnectionErrorActionPill(
          primary: true,
          expand: expand,
          icon: primaryIcon,
          label: primaryLabel!,
          onPressed: onPrimary,
        );
    Widget buildSecondary({required bool expand}) => ConnectionErrorActionPill(
          expand: expand,
          icon: secondaryIcon,
          label: secondaryLabel!,
          onPressed: onSecondary,
        );

    if (hasPrimary && hasSecondary) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final canEqualRow =
              constraints.maxWidth >= ProtectionPauseBody._equalRowMinWidth &&
                  textScale < 1.35;
          if (canEqualRow) {
            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Row(
                children: [
                  Expanded(child: buildPrimary(expand: true)),
                  const SizedBox(width: ProtectionPauseBody._actionGap),
                  Expanded(child: buildSecondary(expand: true)),
                ],
              ),
            );
          }
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: ProtectionPauseBody._actionGap,
            runSpacing: 0,
            children: [
              buildPrimary(expand: false),
              buildSecondary(expand: false),
            ],
          );
        },
      );
    }

    return Center(
      child: hasPrimary
          ? buildPrimary(expand: false)
          : buildSecondary(expand: false),
    );
  }
}
