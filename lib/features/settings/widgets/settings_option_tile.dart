import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Элемент выбора опции внутри раскрывающегося блока настроек.
class SettingsOptionTile extends StatelessWidget {
  /// Создаёт интерактивный ряд с галочкой/радио-выбором.
  const SettingsOptionTile({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  /// Название опции.
  final String title;

  /// Поясняющий подзаголовок (опционально).
  final String? subtitle;

  /// Иконка опции.
  final IconData? icon;

  /// Выбрана ли данная опция.
  final bool selected;

  /// Коллбэк при нажатии.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppColors.brandFor(Theme.of(context).brightness);
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;

    return Semantics(
      selected: selected,
      button: true,
      label: title,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color:
              selected ? accent.withValues(alpha: 0.08) : AppColors.transparent,
          child: InkWell(
            focusColor: AppColors.transparent,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 20,
                      color: selected ? accent : textSecondary,
                    ),
                    const SizedBox(width: 14),
                  ],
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
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: AppTypography.caption.copyWith(
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  AnimatedContainer(
                    duration: AppMotion.resolve(context, AppMotion.standard),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? accent : AppColors.transparent,
                      border: Border.all(
                        color: selected
                            ? accent
                            : theme.dividerColor.withValues(alpha: 0.6),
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
      ),
    );
  }
}
