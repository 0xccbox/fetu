import 'package:flutter/material.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Базовая скруглённая карточка для секций экрана и шторки диагностики.
class DiagnosticsCard extends StatelessWidget {
  /// Создаёт карточку с единым скруглением и тонкой обводкой.
  const DiagnosticsCard({super.key, required this.child});

  /// Содержимое карточки.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: theme.dividerColor.withOpacity(0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Единый верхнерегистровый заголовок секции диагностики.
class DiagnosticsSectionHeader extends StatelessWidget {
  /// Создаёт заголовок секции.
  const DiagnosticsSectionHeader(this.title, {super.key});

  /// Текст заголовка секции.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.overline.copyWith(
          color: context.palette.textSecondary,
        ),
      ),
    );
  }
}
