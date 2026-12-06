import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;
import '../../settings/models/ui_experience_mode.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import '../models/subscription_node.dart';
import 'server_entry.dart';
import 'server_location.dart' show serverDisplayNamesIn;
import 'server_selection_tile.dart' show ServerRowPosition;
import 'servers_empty_state.dart';
import 'subscription_actions.dart' show subscriptionErrorMessage;
import 'subscription_last_updated_text.dart';
import 'subscription_url_form.dart';

/// Провайдер выбранного протокола узла (null — автоматический режим).
typedef NodeProtocolPreference = ProtocolType? Function(SubscriptionNode node);

/// Провайдер фактического протокола узла (null — узел не активен).
typedef NodeActualProtocol = ProtocolType? Function(SubscriptionNode node);

/// Текст статуса обновления подписки для заголовка списка.
///
/// null — статуса нет; отображается над списком один раз (не дублируется
/// в панели подключения).
String? subscriptionUpdateStatusMessage(
  AppLocalizations l10n,
  ({bool inProgress, SubscriptionError? error})? status,
) =>
    switch (status) {
      null => null,
      (inProgress: true, error: _) => l10n.homeUpdatingSubscription,
      (inProgress: false, error: null) => l10n.homeSubscriptionUpdated,
      (inProgress: false, error: final error?) =>
        subscriptionErrorMessage(l10n, error),
    };

/// Сохраняет выбор протокола для узла.
typedef NodeProtocolChoice = void Function(
  SubscriptionNode node,
  ProtocolType? protocol,
);

/// Секция серверов главного экрана; строит карточки по мере скролла.
class HomeServerList extends StatelessWidget {
  /// Создаёт список текущей подписки и его пустое состояние.
  const HomeServerList({
    super.key,
    required this.subscription,
    required this.activeNode,
    required this.selectedNode,
    required this.firstServerFocus,
    this.attachFocus = true,
    required this.sectionAnchor,
    required this.loading,
    required this.expired,
    required this.restoreFailed,
    required this.sessionOnly,
    required this.onSelected,
    required this.onAdd,
    this.onRetry,
    this.providerInfo,
    this.updateStatus,
    this.hasUpdateError = false,
    this.lastUpdatedAt,
    this.onRefresh,
    this.onRemove,
    this.onManage,
    this.smartSelectionWidget,
    this.connectHint,
    this.onSubmitUrl,
    this.subtitleForNode,
    this.protocolForNode,
    this.actualProtocolForNode,
    this.onProtocolSelected,
    this.busyNodeId,
    this.mode = UiExperienceMode.simple,
  });

  /// Подписка, из которой берутся узлы, или null до импорта.
  final Subscription? subscription;

  /// Узел, через который работает туннель.
  final SubscriptionNode? activeNode;

  /// Узел, выбранный для следующего подключения.
  final SubscriptionNode? selectedNode;

  /// Фокус первой строки для клавиатурной навигации с панели подключения.
  final FocusNode firstServerFocus;

  /// Привязывать ли [firstServerFocus] к первой строке (один узел на экран).
  final bool attachFocus;

  /// Якорь строки действий для перехода к серверам.
  final Key sectionAnchor;

  /// Карточка провайдера, размещаемая над названием подписки.
  final Widget? providerInfo;

  /// Идёт импорт или обновление подписки.
  final bool loading;

  /// Сохранённая подписка истекла и не имеет доступных узлов.
  final bool expired;

  /// Чтение сохранённой записи временно не удалось.
  final bool restoreFailed;

  /// Импорт не сохраняется после закрытия приложения.
  final bool sessionOnly;

  /// Выбор сервера; не меняет состояние VPN.
  final ValueChanged<SubscriptionNode>? onSelected;

  /// Добавление подписки.
  final VoidCallback? onAdd;

  /// Повтор чтения сохранённой подписки, если оно не удалось.
  final VoidCallback? onRetry;

  /// Обновление подписки; null, если ссылка обновления неизвестна.
  final VoidCallback? onRefresh;

  /// Удаление подписки; null, если удалять нечего.
  final VoidCallback? onRemove;

  /// Открывает управление истёкшей или недоступной подпиской.
  final VoidCallback? onManage;

  /// Результат последнего ручного обновления.
  final String? updateStatus;

  /// Относится ли [updateStatus] к ошибке (показывается отдельным баннером).
  final bool hasUpdateError;

  /// Момент последнего успешного обновления подписки (для подписи «… назад»).
  final DateTime? lastUpdatedAt;

  /// Опциональная кнопка «Умный выбор сервера» над списком.
  final Widget? smartSelectionWidget;

  /// Одноразовая подсказка, размещаемая непосредственно перед списком серверов.
  final Widget? connectHint;

  /// Прямая отправка ссылки на пустом экране без открытия второй шторки.
  final Future<String?> Function(String url)? onSubmitUrl;

  /// Опциональный провайдер подписи под названием узла.
  final String? Function(SubscriptionNode node)? subtitleForNode;

  /// Опциональный провайдер выбранного протокола узла.
  final NodeProtocolPreference? protocolForNode;

  /// Опциональный провайдер фактического протокола активного узла.
  final NodeActualProtocol? actualProtocolForNode;

  /// Сохраняет выбор протокола узла.
  final NodeProtocolChoice? onProtocolSelected;

  /// Узел, который сейчас переключается (показывает индикатор).
  final String? busyNodeId;

  /// Режим интерфейса для названий протоколов и подписей.
  final UiExperienceMode mode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bareEmpty = subscription == null && !expired && !restoreFailed;
    final status =
        updateStatus ?? (loading ? l10n.homeLoadingSubscription : null);
    final inlineStatus = !bareEmpty && !hasUpdateError ? status : null;
    final bannerStatus = (bareEmpty || hasUpdateError) ? status : null;
    final nodes = expired
        ? const <SubscriptionNode>[]
        // Ручной список без заглушек умного выбора («Автопилот»):
        // провайдер перечисляет их в features.smart_selection.hide_node_ids.
        : (subscription?.selectableNodes ?? const <SubscriptionNode>[]);
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16, providerInfo != null ? 8 : 16, 16, 16),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (providerInfo != null) ...[
                  providerInfo!,
                  const SizedBox(height: 8),
                ],
                // Без подписки заголовок «Серверы» и + дублируют кнопку
                // приглашения, поэтому остаётся только якорь секции.
                if (bareEmpty)
                  SizedBox.shrink(key: sectionAnchor)
                else
                  _ActionsRow(
                    key: sectionAnchor,
                    title: subscription?.name,
                    lastUpdatedAt: lastUpdatedAt,
                    inlineStatus: inlineStatus,
                    highlightInlineStatus: inlineStatus != null && !loading,
                    enabled: !loading,
                    onRefresh: onRefresh,
                    onRemove: onRemove,
                  ),
                if (bannerStatus != null) ...[
                  const SizedBox(height: 6),
                  if (bareEmpty && loading) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 4),
                  ],
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      bannerStatus,
                      style: AppTypography.bodySmall.copyWith(
                        color: hasUpdateError ? theme.colorScheme.error : null,
                      ),
                    ),
                  ),
                ],
                if (smartSelectionWidget != null) ...[
                  if (!bareEmpty && loading)
                    const SizedBox(
                      height: 8,
                      child: Center(
                        child: SizedBox(
                          height: 2,
                          child: LinearProgressIndicator(),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 8),
                  smartSelectionWidget!,
                  const SizedBox(height: 6),
                ] else ...[
                  if (!bareEmpty && loading)
                    const SizedBox(
                      height: 6,
                      child: Center(
                        child: SizedBox(
                          height: 2,
                          child: LinearProgressIndicator(),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 6),
                ],
                if (sessionOnly) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.homeSessionOnly,
                    style: AppTypography.bodySmall
                        .copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
                if (onManage != null) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Tooltip(
                      message: l10n.homeTooltipSubscription,
                      excludeFromSemantics: true,
                      child: OutlinedButton.icon(
                        onPressed: onManage,
                        icon: const Icon(
                          Icons.card_membership_outlined,
                          size: 18,
                        ),
                        label: Text(l10n.homeTooltipSubscription),
                      ),
                    ),
                  ),
                ],
                if (connectHint != null && nodes.isNotEmpty) connectHint!,
              ],
            ),
          ),
          if (nodes.isEmpty)
            SliverToBoxAdapter(
              child: restoreFailed
                  ? ServersEmptyState(
                      icon: Icons.lock_outline_rounded,
                      title: l10n.homeRestoreFailed,
                      subtitle: l10n.homeRestoreHint,
                      actionLabel: l10n.homeRetry,
                      actionIcon: Icons.refresh_rounded,
                      onAction: onRetry,
                    )
                  : expired
                      ? ServersEmptyState(
                          icon: Icons.event_busy_rounded,
                          title: l10n.subErrorExpired,
                          subtitle: l10n.homeRenewHint,
                          actionLabel: l10n.subAddButton,
                          onAction: onAdd,
                        )
                      : ServersEmptyState(
                          icon: Icons.shield_outlined,
                          hero: const FetuLogo(size: 56),
                          title: l10n.homeEmptyTitle,
                          subtitle: onSubmitUrl != null
                              ? l10n.subDialogHint
                              : l10n.homeStartHint,
                          actionLabel: l10n.subAddButton,
                          onAction: onAdd,
                          inlineForm: onSubmitUrl == null
                              ? null
                              : SubscriptionUrlForm(
                                  enabled: !loading,
                                  onSubmit: onSubmitUrl!,
                                ),
                        ),
            )
          else ...[
            Builder(
              builder: (context) {
                final displayNames = serverDisplayNamesIn(nodes);
                return SliverList.builder(
                  itemCount: nodes.length,
                  itemBuilder: (context, index) {
                    final node = nodes[index];
                    final pick = onSelected;
                    final chooseProtocol = onProtocolSelected;
                    return ServerEntry(
                      position: ServerRowPosition.of(index, nodes.length),
                      node: node,
                      focusNode:
                          attachFocus && index == 0 ? firstServerFocus : null,
                      active: identical(activeNode, node),
                      selected: identical(selectedNode, node),
                      displayName: displayNames[index],
                      subtitle: subtitleForNode?.call(node),
                      protocols: node.supportedProtocolTypes,
                      selectedProtocol: protocolForNode?.call(node),
                      actualProtocol: actualProtocolForNode?.call(node),
                      onProtocolSelected: chooseProtocol == null
                          ? null
                          : (protocol) => chooseProtocol(node, protocol),
                      busy: busyNodeId == node.id,
                      mode: mode,
                      onTap: pick == null ? null : () => pick(node),
                    );
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Строка над серверами: название подписки, динамический статус/время обновления и действия.
class _ActionsRow extends StatelessWidget {
  const _ActionsRow({
    super.key,
    required this.enabled,
    required this.title,
    required this.lastUpdatedAt,
    required this.inlineStatus,
    required this.highlightInlineStatus,
    required this.onRefresh,
    required this.onRemove,
  });

  final bool enabled;
  final String? title;
  final DateTime? lastUpdatedAt;
  final String? inlineStatus;
  final bool highlightInlineStatus;
  final VoidCallback? onRefresh;
  final VoidCallback? onRemove;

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
        _ActionsCapsule(
          enabled: enabled,
          onRefresh: onRefresh,
          onRemove: onRemove,
        ),
      ],
    );
  }
}

/// Строка действий секции: обновить и удалить (добавление вынесено в верхнюю панель).
class _ActionsCapsule extends StatelessWidget {
  const _ActionsCapsule({
    required this.enabled,
    required this.onRefresh,
    required this.onRemove,
  });

  final bool enabled;
  final VoidCallback? onRefresh;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final actions = [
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
