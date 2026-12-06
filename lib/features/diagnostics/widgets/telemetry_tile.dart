import 'package:flutter/material.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Плитка метрики телеметрии (label → value) для экрана и шторки диагностики.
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
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyMedium.copyWith(
                color: valueColor ?? context.palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
