import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Одна читаемая строка журнала: уровень цветом и иконкой, событие крупно,
/// источник и время — спокойной подписью.
class CoreLogRow extends StatelessWidget {
  /// Создаёт строку журнала.
  const CoreLogRow({
    super.key,
    required this.level,
    required this.title,
    required this.meta,
  });

  /// Уровень важности события.
  final CoreLogLevel level;

  /// Понятное описание события.
  final String title;

  /// Уровень, источник и время одной строкой.
  final String meta;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final (IconData icon, Color color) = switch (level) {
      CoreLogLevel.info => (
          Icons.info_outline_rounded,
          AppColors.infoFor(brightness)
        ),
      CoreLogLevel.warn => (
          Icons.warning_amber_rounded,
          AppColors.warningFor(brightness),
        ),
      CoreLogLevel.error => (
          Icons.error_outline_rounded,
          AppColors.errorFor(brightness),
        ),
      CoreLogLevel.fatal => (
          Icons.dangerous_outlined,
          AppColors.errorFor(brightness),
        ),
    };

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.labelMedium.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    style: AppTypography.caption.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
