import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'subscription_last_updated_text.dart';

/// Строка над списком серверов: название подписки, статус/время обновления и действия.
class HomeServerListActionsRow extends StatelessWidget {
  /// Создаёт шапку секции серверов.
  const HomeServerListActionsRow({
    super.key,
    required this.enabled,
    required this.title,
    required this.lastUpdatedAt,
    required this.inlineStatus,
    required this.highlightInlineStatus,
    required this.onRefresh,
    required this.onRemove,
    this.onManage,
    this.onCheckServers,
    this.onShare,
  });

  /// Доступность кнопок обновления и удаления.
  final bool enabled;

  /// Название активной подписки.
  final String? title;

  /// Время последнего обновления подписки.
  final DateTime? lastUpdatedAt;

  /// Короткий инлайн-статус обновления.
  final String? inlineStatus;

  /// Выделять ли инлайн-статус цветом бренда.
  final bool highlightInlineStatus;

  /// Коллбэк обновления подписки.
  final VoidCallback? onRefresh;

  /// Коллбэк удаления подписки.
  final VoidCallback? onRemove;

  /// Коллбэк открытия экрана тарифа и кабинета провайдера.
  final VoidCallback? onManage;

  /// Запуск проверки доступности серверов (не обновление подписки).
  final VoidCallback? onCheckServers;

  /// Открытие шторки отправки/раздачи этого провайдера на другое устройство.
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final name = title?.trim();
    final isDefaultOrEmpty = name == null ||
        name.isEmpty ||
        name.toLowerCase() == 'fetu subscription';
    final label = isDefaultOrEmpty ? l10n.subSectionServers : name;
    final subtitleStyle = AppTypography.caption.copyWith(
      color: highlightInlineStatus ? brand : theme.colorScheme.onSurfaceVariant,
      fontWeight: highlightInlineStatus ? FontWeight.w500 : FontWeight.w400,
    );
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMedium.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    height: 1.2,
                  ),
                ),
              ),
              if (inlineStatus != null) ...[
                const SizedBox(height: 2),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    inlineStatus!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: subtitleStyle,
                  ),
                ),
              ] else if (lastUpdatedAt != null) ...[
                const SizedBox(height: 2),
                SubscriptionLastUpdatedText(
                  updatedAt: lastUpdatedAt!,
                  style: subtitleStyle,
                ),
              ],
            ],
          ),
        ),
        SubscriptionActionsCapsule(
          enabled: enabled,
          onManage: onManage,
          onRefresh: onRefresh,
          onRemove: onRemove,
          onCheckServers: onCheckServers,
          onShare: onShare,
        ),
      ],
    );
  }
}

/// Действие подписки, скрытое в меню «Ещё».
enum _SubscriptionAction { refresh, checkServers, share, manage, remove }

/// Кнопка меню действий шапки серверов: обновление, проверка, раздача, кабинет и удаление — в «⋯».
///
/// Общие для главного экрана и экрана профиля: одинаковые иконки, размер и цвет.
/// У кнопки зона нажатия 48×48 dp — требование A11y.
class SubscriptionActionsCapsule extends StatelessWidget {
  /// Создаёт блок кнопок; кнопка без колбэка не показывается.
  const SubscriptionActionsCapsule({
    super.key,
    required this.enabled,
    this.onManage,
    this.onRefresh,
    this.onRemove,
    this.onCheckServers,
    this.onShare,
  });

  final bool enabled;
  final VoidCallback? onManage;
  final VoidCallback? onRefresh;
  final VoidCallback? onRemove;
  final VoidCallback? onCheckServers;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final overflow = <_SubscriptionAction>[
      if (onRefresh != null) _SubscriptionAction.refresh,
      if (onCheckServers != null) _SubscriptionAction.checkServers,
      if (onShare != null) _SubscriptionAction.share,
      if (onManage != null) _SubscriptionAction.manage,
      if (onRemove != null) _SubscriptionAction.remove,
    ];
    if (overflow.isEmpty) return const SizedBox.shrink();
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      child: PopupMenuButton<_SubscriptionAction>(
        enabled: enabled,
        tooltip: l10n.subTooltipMoreActions,
        color: scheme.surface,
        elevation: 8,
        shadowColor: AppColors.black.withValues(alpha: 0.32),
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PopoverMetrics.radius),
          side: BorderSide(color: scheme.onSurface.withValues(alpha: 0.10)),
        ),
        position: PopupMenuPosition.under,
        onSelected: (action) => switch (action) {
          _SubscriptionAction.refresh => onRefresh?.call(),
          _SubscriptionAction.checkServers => onCheckServers?.call(),
          _SubscriptionAction.share => onShare?.call(),
          _SubscriptionAction.manage => onManage?.call(),
          _SubscriptionAction.remove => onRemove?.call(),
        },
        itemBuilder: (context) => [
          for (final action in overflow)
            PopupMenuItem<_SubscriptionAction>(
              value: action,
              child: AncestorFocusHighlightBox(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        switch (action) {
                          _SubscriptionAction.refresh => Icons.refresh_rounded,
                          _SubscriptionAction.checkServers =>
                            Icons.fact_check_outlined,
                          _SubscriptionAction.share => Icons.share_outlined,
                          _SubscriptionAction.manage =>
                            Icons.person_outline_rounded,
                          _SubscriptionAction.remove =>
                            Icons.delete_outline_rounded,
                        },
                        size: 20,
                        color: action == _SubscriptionAction.remove
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          switch (action) {
                            _SubscriptionAction.refresh =>
                              l10n.subTooltipRefresh,
                            _SubscriptionAction.checkServers =>
                              l10n.serverHealthCheckAction,
                            _SubscriptionAction.share => l10n.subShareAction,
                            _SubscriptionAction.manage =>
                              l10n.subTooltipCabinet,
                            _SubscriptionAction.remove => l10n.subActionRemove,
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium.copyWith(
                            fontSize: 14,
                            color: action == _SubscriptionAction.remove
                                ? scheme.error
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            Icons.more_horiz_rounded,
            size: 20,
            color: enabled ? scheme.onSurfaceVariant : scheme.outline,
          ),
        ),
      ),
    );
  }
}
