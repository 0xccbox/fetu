import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/material.dart';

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
                  color: brand.withOpacity(0.12),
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

/// Единая компактная панель действий карточки правила (Обновить / Удалить).
class RoutingCardActionBar extends StatelessWidget {
  /// Создаёт панель действий.
  const RoutingCardActionBar({
    super.key,
    required this.busy,
    required this.enabled,
    this.refreshTooltip,
    this.onRefresh,
    required this.deleteTooltip,
    required this.onDelete,
  });

  /// Идёт ли обновление списка.
  final bool busy;

  /// Доступны ли действия (отключаются при строгой изоляции).
  final bool enabled;

  /// Подсказка кнопки обновления.
  final String? refreshTooltip;

  /// Колбэк ручного обновления (null — кнопка скрыта).
  final VoidCallback? onRefresh;

  /// Подсказка кнопки удаления.
  final String deleteTooltip;

  /// Колбэк удаления списка/кэша.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (onRefresh != null)
            FocusHighlightBox(
              borderRadius: BorderRadius.circular(24),
              child: IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 19),
                tooltip: refreshTooltip,
                onPressed: (!enabled || busy) ? null : onRefresh,
              ),
            ),
          FocusHighlightBox(
            borderRadius: BorderRadius.circular(24),
            child: IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
              tooltip: deleteTooltip,
              onPressed: (enabled && !busy) ? onDelete : null,
            ),
          ),
        ],
      ),
    );
  }
}
