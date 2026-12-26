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

  Future<void> _openMenu(BuildContext anchor) async {
    final chosen = await showAnchoredPopover<VoidCallback>(
      anchor,
      title: actionsTooltip,
      estimatedHeight: PopoverMetrics.estimateHeight(onRefresh != null ? 2 : 1),
      builder: (popoverContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onRefresh != null)
            PopoverTile.action(
              icon: Icons.refresh_rounded,
              title: refreshLabel,
              showChevron: false,
              autofocus: true,
              cascadeIndex: 0,
              onTap: () => Navigator.pop(popoverContext, onRefresh!),
            ),
          PopoverTile.action(
            icon: Icons.delete_outline_rounded,
            title: deleteLabel,
            destructive: true,
            showChevron: false,
            autofocus: onRefresh == null,
            cascadeIndex: onRefresh != null ? 1 : 0,
            onTap: () => Navigator.pop(popoverContext, onDelete),
          ),
        ],
      ),
    );
    chosen?.call();
  }

  @override
  Widget build(BuildContext context) {
    final canOpen = enabled && !busy;
    final muted = context.palette.textSecondary;
    return Builder(
      builder: (btnContext) => FocusHighlightBox(
        borderRadius: BorderRadius.circular(12),
        child: IconButton(
          tooltip: actionsTooltip,
          onPressed: canOpen ? () => _openMenu(btnContext) : null,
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
          style: const ButtonStyle(
            side: WidgetStatePropertyAll(BorderSide.none),
            minimumSize: WidgetStatePropertyAll(Size(48, 48)),
          ),
        ),
      ),
    );
  }
}
