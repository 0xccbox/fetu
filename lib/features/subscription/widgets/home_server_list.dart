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
    final status =
        updateStatus ?? (loading ? l10n.homeLoadingSubscription : null);
    final nodes = expired
        ? const <SubscriptionNode>[]
        // Ручной список без заглушек умного выбора («Автопилот»):
        // провайдер перечисляет их в features.smart_selection.hide_node_ids.
        : (subscription?.selectableNodes ?? const <SubscriptionNode>[]);
    final bareEmpty = subscription == null && !expired && !restoreFailed;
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
                    enabled: !loading,
                    onAdd: onAdd,
                    onRefresh: onRefresh,
                    onRemove: onRemove,
                  ),
                if (status != null) ...[
                  const SizedBox(height: 8),
                  if (loading) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 4),
                  ],
                  Semantics(
                    liveRegion: true,
                    child: Text(status, style: AppTypography.bodySmall),
                  ),
                ],
                if (smartSelectionWidget != null) ...[
                  const SizedBox(height: 10),
                  smartSelectionWidget!,
                  const SizedBox(height: 6),
                ],
                if (sessionOnly)
                  Text(
                    l10n.homeSessionOnly,
                    style: AppTypography.bodySmall
                        .copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                if (onManage != null)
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
                const SizedBox(height: 8),
                if (connectHint != null && nodes.isNotEmpty) ...[
                  connectHint!,
                  const SizedBox(height: 10),
                ],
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

/// Строка над серверами: название подписки и кнопки обновить/удалить/добавить.
class _ActionsRow extends StatelessWidget {
  const _ActionsRow({
    super.key,
    required this.enabled,
    required this.title,
    required this.onAdd,
    required this.onRefresh,
    required this.onRemove,
  });

  final bool enabled;
  final String? title;
  final VoidCallback? onAdd;
  final VoidCallback? onRefresh;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = title?.trim();
    final isDefaultOrEmpty = name == null ||
        name.isEmpty ||
        name.toLowerCase() == 'fetu subscription';
    final label = isDefaultOrEmpty ? l10n.subSectionServers : name;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.h3.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        _ActionsCapsule(
          enabled: enabled,
          onRefresh: onRefresh,
          onAdd: onAdd,
          onRemove: onRemove,
        ),
      ],
    );
  }
}

/// Строка действий секции: обновить, добавить и удалить в одну строку.
class _ActionsCapsule extends StatelessWidget {
  const _ActionsCapsule({
    required this.enabled,
    required this.onRefresh,
    required this.onAdd,
    required this.onRemove,
  });

  final bool enabled;
  final VoidCallback? onRefresh;
  final VoidCallback? onAdd;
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
      if (onAdd != null)
        (
          icon: Icons.add_rounded,
          tooltip: l10n.subTooltipAddShort,
          onTap: onAdd!,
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
