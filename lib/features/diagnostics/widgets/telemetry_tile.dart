import 'package:flutter/material.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Плитка метрики телеметрии (label → value) для экрана диагностики.
class TelemetryTile extends StatelessWidget {
  /// Создаёт плитку.
  const TelemetryTile({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  /// Подпись метрики.
  final String label;

  /// Значение метрики.
  final String value;

  /// Акцентный цвет значения (по умолчанию — основной текст).
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final textSecondary = context.palette.textSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            value,
            style: AppTypography.bodyMedium.copyWith(
              color: valueColor ?? (context.palette.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
