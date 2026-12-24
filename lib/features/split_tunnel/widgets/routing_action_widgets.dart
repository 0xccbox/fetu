import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Мягкая кнопка-пилюля в бренд-акценте с гарантированным тач-таргетом 48×48.
class RoutingActionPill extends StatelessWidget {
  /// Создаёт кнопку-пилюлю.
  const RoutingActionPill({
    super.key,
    required this.label,
    required this.icon,
    required this.busy,
    required this.onPressed,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
  });

  /// Текст кнопки.
  final String label;

  /// Иконка (если [busy] == false).
  final IconData icon;

  /// Идёт ли загрузка (показывает индикатор вместо иконки).
  final bool busy;

  /// Колбэк нажатия (при [busy] отключается автоматически).
  final VoidCallback onPressed;

  /// Внутренние отступы пилюли.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(999),
      child: Semantics(
        button: true,
        enabled: !busy,
        label: label,
        excludeSemantics: true,
        onTap: busy ? null : onPressed,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: busy ? null : onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              widthFactor: 1.0,
              child: Container(
                padding: padding,
                decoration: BoxDecoration(
                  color: brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy)
                      SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: brand,
                        ),
                      )
                    else
                      Icon(icon, size: 16, color: brand),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: brand,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Компактное меню действий списка (Обновить / Удалить) в одной кнопке.
///
/// Заменяет широкую нижнюю панель с крупными кнопками: карточки списков
/// остаются плотными, а действия доступны с того же тач-таргета 48×48.
class RoutingCardActionsMenu extends StatelessWidget {
  /// Создаёт меню действий.
  const RoutingCardActionsMenu({
    super.key,
    required this.busy,
    required this.enabled,
    required this.actionsTooltip,
    required this.refreshLabel,
    required this.deleteLabel,
    this.onRefresh,
    required this.onDelete,
  });

  /// Идёт ли обновление списка.
  final bool busy;

  /// Доступны ли действия (отключаются при строгой изоляции).
  final bool enabled;

  /// Подсказка кнопки меню.
  final String actionsTooltip;

  /// Пункт «Обновить».
  final String refreshLabel;

  /// Пункт «Удалить».
  final String deleteLabel;

  /// Колбэк ручного обновления (null — пункт скрыт).
  final VoidCallback? onRefresh;

  /// Колбэк удаления списка/кэша.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canOpen = enabled && !busy;
    final muted = context.palette.textSecondary;
    return PopupMenuButton<_CardMenuAction>(
      tooltip: actionsTooltip,
      enabled: canOpen,
      padding: EdgeInsets.zero,
      iconSize: 20,
      icon: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              Icons.more_vert_rounded,
              size: 20,
              color: enabled ? muted : muted.withValues(alpha: 0.4),
            ),
      color: theme.colorScheme.surface,
      surfaceTintColor: AppColors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.35)),
      ),
      onSelected: (action) {
        switch (action) {
          case _CardMenuAction.refresh:
            onRefresh?.call();
          case _CardMenuAction.delete:
            onDelete();
        }
      },
      itemBuilder: (_) => [
        if (onRefresh != null)
          PopupMenuItem<_CardMenuAction>(
            value: _CardMenuAction.refresh,
            height: 48,
            child: AncestorFocusHighlightBox(
              child: Row(
                children: [
                  Icon(Icons.refresh_rounded, size: 18, color: muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      refreshLabel,
                      style: AppTypography.bodySmall.copyWith(
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        PopupMenuItem<_CardMenuAction>(
          value: _CardMenuAction.delete,
          height: 48,
          child: AncestorFocusHighlightBox(
            child: Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppColors.errorFor(theme.brightness),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    deleteLabel,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.errorFor(theme.brightness),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _CardMenuAction { refresh, delete }
