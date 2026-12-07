import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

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
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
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
        ),
      ],
    );
  }
}

/// Кнопки действий шапки серверов: кабинет, обновить и удалить подписку.
///
/// Общие для главного экрана и экрана профиля: одинаковые иконки, размер и цвет.
class SubscriptionActionsCapsule extends StatelessWidget {
  /// Создаёт блок кнопок; кнопка без колбэка не показывается.
  const SubscriptionActionsCapsule({
    super.key,
    required this.enabled,
    this.onManage,
    this.onRefresh,
    this.onRemove,
  });

  final bool enabled;
  final VoidCallback? onManage;
  final VoidCallback? onRefresh;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final actions = [
      if (onManage != null)
        (
          icon: Icons.person_outline_rounded,
          tooltip: l10n.subTooltipCabinet,
          onTap: onManage!,
        ),
      if (onRefresh != null)
        (
          icon: Icons.refresh_rounded,
          tooltip: l10n.subTooltipRefreshShort,
          onTap: onRefresh!,
        ),
      if (onRemove != null)
        (
          icon: Icons.delete_outline_rounded,
          tooltip: l10n.subTooltipRemoveShort,
          onTap: onRemove!,
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final action in actions)
          IconButton(
            iconSize: 20,
            style: IconButton.styleFrom(
              minimumSize: const Size(36, 36),
              maximumSize: const Size(36, 36),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            color: scheme.onSurfaceVariant,
            onPressed: enabled ? action.onTap : null,
            tooltip: action.tooltip,
            icon: Icon(action.icon),
          ),
      ],
    );
  }
}
