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
          subtitle: label,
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

/// Кнопка меню действий шапки серверов: обновление, проверка, раздача, кабинет и удаление — в «⋯».
///
/// Открывает то же компактное окошко [showAnchoredPopover], что и выбор канала
/// («Hysteria 2 / AnyTLS») и меню щита — единый формат во всём приложении.
/// У кнопки зона нажатия 48×48 dp — требование A11y.
class SubscriptionActionsCapsule extends StatelessWidget {
  /// Создаёт блок кнопок; кнопка без колбэка не показывается.
  const SubscriptionActionsCapsule({
    super.key,
    required this.enabled,
    this.subtitle,
    this.onManage,
    this.onRefresh,
    this.onRemove,
    this.onCheckServers,
    this.onShare,
  });

  final bool enabled;
  final String? subtitle;
  final VoidCallback? onManage;
  final VoidCallback? onRefresh;
  final VoidCallback? onRemove;
  final VoidCallback? onCheckServers;
  final VoidCallback? onShare;

  Future<void> _openMenu(BuildContext anchor) async {
    final l10n = AppLocalizations.of(anchor)!;
    final items = <({
      IconData icon,
      String title,
      String hint,
      VoidCallback action,
      bool destructive,
      bool showChevron,
    })>[
      if (onRefresh != null)
        (
          icon: Icons.refresh_rounded,
          title: l10n.subTooltipRefresh,
          hint: l10n.subActionRefreshHint,
          action: onRefresh!,
          destructive: false,
          showChevron: false,
        ),
      if (onCheckServers != null)
        (
          icon: Icons.fact_check_outlined,
          title: l10n.serverHealthCheckAction,
          hint: l10n.serverHealthCheckHint,
          action: onCheckServers!,
          destructive: false,
          showChevron: false,
        ),
      if (onShare != null)
        (
          icon: Icons.share_outlined,
          title: l10n.subShareAction,
          hint: l10n.subShareActionHint,
          action: onShare!,
          destructive: false,
          showChevron: true,
        ),
      if (onManage != null)
        (
          icon: Icons.person_outline_rounded,
          title: l10n.subTooltipCabinet,
          hint: l10n.subTooltipCabinetHint,
          action: onManage!,
          destructive: false,
          showChevron: true,
        ),
      if (onRemove != null)
        (
          icon: Icons.delete_outline_rounded,
          title: l10n.subActionRemove,
          hint: l10n.subActionRemoveHint,
          action: onRemove!,
          destructive: true,
          showChevron: false,
        ),
    ];
    if (items.isEmpty) return;

    final chosen = await showAnchoredPopover<VoidCallback>(
      anchor,
      title: l10n.subTooltipMoreActions,
      subtitle: subtitle,
      estimatedHeight: PopoverMetrics.estimateHeight(
        items.length,
        extraHintLines: items.length,
      ),
      builder: (popoverContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (items[i].destructive && i > 0)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Divider(
                  height: 1,
                  color: Theme.of(popoverContext)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.08),
                ),
              ),
            PopoverTile.action(
              icon: items[i].icon,
              title: items[i].title,
              hint: items[i].hint,
              destructive: items[i].destructive,
              showChevron: items[i].showChevron,
              autofocus: i == 0,
              cascadeIndex: i,
              onTap: () => Navigator.pop(popoverContext, items[i].action),
            ),
          ],
        ],
      ),
    );
    chosen?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final hasAny = onRefresh != null ||
        onCheckServers != null ||
        onShare != null ||
        onManage != null ||
        onRemove != null;
    if (!hasAny) return const SizedBox.shrink();
    return Builder(
      builder: (btnContext) => FocusHighlightBox(
        borderRadius: BorderRadius.circular(12),
        child: IconButton(
          tooltip: l10n.subTooltipMoreActions,
          onPressed: enabled ? () => _openMenu(btnContext) : null,
          icon: Icon(
            Icons.more_horiz_rounded,
            size: 20,
            color: enabled ? scheme.onSurfaceVariant : scheme.outline,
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
