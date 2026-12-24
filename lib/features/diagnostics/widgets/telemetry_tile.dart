import 'package:material_ui/material_ui.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Плитка метрики телеметрии (label → value) для блока состояния туннеля.
class TelemetryTile extends StatelessWidget {
  /// Создаёт плитку метрики с настраиваемыми отступами.
  const TelemetryTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  /// Подпись метрики.
  final String label;

  /// Значение метрики.
  final String value;

  /// Акцентный цвет значения (по умолчанию — основной текст).
  final Color? valueColor;

  /// Внутренние отступы строки.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final textSecondary = context.palette.textSecondary;

    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(color: textSecondary),
              ),
            ),
            const SizedBox(width: 12),
            // Ограничиваем только при экстремально длинном значении (без 50/50
            // дележа от Flexible+Expanded), чтобы значение всегда прижималось вправо.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.62,
              ),
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMedium.copyWith(
                  color: valueColor ?? context.palette.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
