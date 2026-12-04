import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';

/// Открывает нижнюю шторку выбора режима приложения.
Future<void> showModeSelectionSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const ModeSelectionSheet(),
  );
}

/// Содержимое шторки переключения режима интерфейса (Простой / Расширенный).
///
/// Полная ширина экрана, отсутствие вложенных рамок, тактильный отклик
/// и плавное автоматическое закрытие после подтверждения выбора (160 мс).
class ModeSelectionSheet extends StatelessWidget {
  /// Создаёт шторку.
  const ModeSelectionSheet({super.key});

  static const _autoDismissDelay = Duration(milliseconds: 160);

  void _selectMode(
    BuildContext context,
    SettingsController controller,
    UiExperienceMode mode,
  ) {
    if (controller.mode != mode) {
      HapticFeedback.mediumImpact();
      unawaited(controller.setMode(mode));
    }
    Future<void>.delayed(_autoDismissDelay, () {
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final controller = context.watch<SettingsController>();

    final modes = [
      (
        mode: UiExperienceMode.simple,
        title: l10n.modeSimpleTitle,
        subtitle: l10n.modeSimpleDescription,
        icon: Icons.sentiment_satisfied_outlined,
      ),
      (
        mode: UiExperienceMode.advanced,
        title: l10n.modeAdvancedTitle,
        subtitle: l10n.modeAdvancedDescription,
        icon: Icons.engineering_outlined,
      ),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text(
                l10n.settingsModeLabel,
                style: AppTypography.h3.copyWith(
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (int i = 0; i < modes.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 20,
                  endIndent: 20,
                  color: theme.dividerColor.withOpacity(0.3),
                ),
              _ModeTile(
                title: modes[i].title,
                subtitle: modes[i].subtitle,
                icon: modes[i].icon,
                selected: controller.mode == modes[i].mode,
                textPrimary: textPrimary,
                textSecondary: textSecondary,
                onTap: () => _selectMode(context, controller, modes[i].mode),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.textPrimary,
    required this.textSecondary,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final Color textPrimary;
  final Color textSecondary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.brandFor(Theme.of(context).brightness);

    return Semantics(
      button: true,
      selected: selected,
      label: '$title: $subtitle',
      child: Material(
        color: selected ? accent.withOpacity(0.08) : AppColors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: selected ? accent : textSecondary,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTypography.labelLarge.copyWith(
                          color: selected ? accent : textPrimary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.caption.copyWith(
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? accent : AppColors.transparent,
                    border: Border.all(
                      color: selected ? accent : textSecondary.withOpacity(0.5),
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check,
                          size: 14,
                          color: AppColors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
