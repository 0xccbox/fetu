import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/components/focus_highlight_box.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../settings/models/ui_experience_mode.dart';

/// Карточка выбора режима интерфейса (простой/расширенный).
///
/// Показывает иконку, название и описание; тап выбирает режим.
class ModeOptionCard extends StatelessWidget {
  /// Создаёт карточку.
  const ModeOptionCard({
    super.key,
    required this.mode,
    required this.selected,
    required this.onTap,
    this.autofocus = false,
  });

  /// Режим, который выбирает карточка.
  final UiExperienceMode mode;

  /// Выбран ли режим сейчас.
  final bool selected;

  /// Обработчик выбора.
  final VoidCallback onTap;

  /// Запрашивать ли фокус сразу при показе экрана.
  final bool autofocus;

  bool get _isSimple => mode == UiExperienceMode.simple;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    final accent = selected ? brand : null;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Card(
        color: context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: accent ?? context.palette.border,
            width: selected ? 2 : 1,
          ),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: FocusHighlightBox(
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            autofocus: autofocus,
            focusColor: AppColors.transparent,
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _isSimple ? Icons.sentiment_satisfied : Icons.engineering,
                    size: 32,
                    color: accent ?? brand,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isSimple
                              ? l10n.modeSimpleTitle
                              : l10n.modeAdvancedTitle,
                          style: AppTypography.h4.copyWith(color: textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isSimple
                              ? l10n.modeSimpleDescription
                              : l10n.modeAdvancedDescription,
                          style: AppTypography.bodySmall.copyWith(
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
