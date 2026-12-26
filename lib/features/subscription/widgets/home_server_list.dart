import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../connection/models/node_channel.dart';
import '../../servers/models/server_health.dart';
import '../models/subscription.dart';
import '../models/subscription_error.dart';
import '../models/subscription_node.dart';
import 'home_server_list_header.dart';
import 'server_entry.dart';
import 'server_list_skeleton.dart';
import 'server_location.dart' show serverDisplayNamesIn;
import 'server_selection_tile.dart' show ServerRowPosition;
import 'servers_empty_state.dart';
import 'subscription_actions.dart' show subscriptionErrorMessage;
import 'subscription_url_form.dart';

/// Провайдер выбранного канала узла (null — автоматический режим).
typedef NodeChannelPreference = NodeChannel? Function(SubscriptionNode node);

/// Провайдер фактического канала узла (null — узел не активен).
typedef NodeActualChannel = NodeChannel? Function(SubscriptionNode node);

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

/// Сохраняет выбор канала для узла.
typedef NodeChannelChoice = void Function(
  SubscriptionNode node,
  NodeChannel? channel,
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
    this.onResetProtectedStorage,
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
    this.channelForNode,
    this.actualChannelForNode,
    this.onChannelSelected,
    this.busyNodeId,
    this.showSectionDivider = false,
    this.healthReport,
    this.onCheckServers,
    this.onShare,
    this.firstServerAnchorKey,
    this.firstProtocolAnchorKey,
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

  /// Сообщение и ссылки провайдера под названием подписки.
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

  /// Сброс повреждённого защищённого хранилища при ошибке восстановления.
  final VoidCallback? onResetProtectedStorage;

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

  /// Опциональный провайдер выбранного канала узла.
  final NodeChannelPreference? channelForNode;

  /// Опциональный провайдер фактического канала активного узла.
  final NodeActualChannel? actualChannelForNode;

  /// Сохраняет выбор канала узла.
  final NodeChannelChoice? onChannelSelected;

  /// Узел, который сейчас переключается (показывает индикатор).
  final String? busyNodeId;

  /// Показывать ли разделитель перед секцией (для второго и следующих
  /// провайдеров, чтобы границы между сервисами были явными).
  final bool showSectionDivider;

  /// Последняя проверка доступности серверов этого провайдера.
  final ServerHealthReport? healthReport;

  /// Запуск проверки доступности серверов (не обновление подписки).
  final VoidCallback? onCheckServers;

  /// Открывает шторку отправки/раздачи этого провайдера на другое устройство.
  final VoidCallback? onShare;

  /// Якорь первой строки сервера для живой подсказки.
  final GlobalKey? firstServerAnchorKey;

  /// Якорь первой капсулы выбора протокола (2+ канала) для живой подсказки.
  final GlobalKey? firstProtocolAnchorKey;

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
      padding: EdgeInsets.fromLTRB(
        16,
        showSectionDivider
            ? 4
            : providerInfo != null
                ? 4
                : 8,
        16,
        16,
      ),
      sliver: SliverMainAxisGroup(
        slivers: [
          if (showSectionDivider)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 12),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color:
                      theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Без подписки заголовок «Серверы» и + дублируют кнопку
                // приглашения, поэтому остаётся только якорь секции.
                if (bareEmpty)
                  SizedBox.shrink(key: sectionAnchor)
                else
                  HomeServerListActionsRow(
                    key: sectionAnchor,
                    title: subscription?.name,
                    lastUpdatedAt: lastUpdatedAt,
                    inlineStatus: inlineStatus,
                    // Акцентом подсвечиваем только идущее обновление; итог
                    // («Подписка обновлена») — спокойный вторичный текст.
                    highlightInlineStatus: inlineStatus != null && loading,
                    enabled: !loading,
                    onManage: subscription != null && !expired && !restoreFailed
                        ? onManage
                        : null,
                    onRefresh: onRefresh,
                    onRemove: onRemove,
                    onCheckServers: onCheckServers,
                    onShare: subscription != null && !expired && !restoreFailed
                        ? onShare
                        : null,
                  ),
                // Название провайдера всегда сверху: сообщение и ссылки
                // относятся именно к нему, а не к предыдущей секции.
                if (providerInfo != null) ...[
                  const SizedBox(height: 8),
                  providerInfo!,
                ],
                if (bannerStatus != null) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: AppAnimatedText(
                      bannerStatus,
                      maxLines: 2,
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
                  else if (!bareEmpty)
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
                if (onManage != null && expired) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Tooltip(
                      message: l10n.homeTooltipSubscription,
                      excludeFromSemantics: true,
                      child: FocusHighlightBox(
                        borderRadius: BorderRadius.circular(14),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                          onPressed: onManage,
                          icon: const Icon(
                            Icons.card_membership_outlined,
                            size: 18,
                          ),
                          label: Text(l10n.homeTooltipSubscription),
                        ),
                      ),
                    ),
                  ),
                ],
                if (connectHint != null && nodes.isNotEmpty) connectHint!,
              ],
            ),
          ),
          if (nodes.isEmpty && bareEmpty && loading)
            const SliverToBoxAdapter(child: ServerListSkeleton())
          else if (nodes.isEmpty)
            SliverToBoxAdapter(
              child: restoreFailed
                  ? ServersEmptyState(
                      icon: Icons.lock_outline_rounded,
                      title: l10n.homeRestoreFailed,
                      subtitle: l10n.homeRestoreHint,
                      actionLabel: l10n.homeRetry,
                      actionIcon: Icons.refresh_rounded,
                      autofocusAction: true,
                      onAction: onRetry,
                      secondaryLabel: onResetProtectedStorage == null
                          ? null
                          : l10n.subProtectedResetAction,
                      onSecondary: onResetProtectedStorage,
                    )
                  : expired
                      ? ServersEmptyState(
                          icon: Icons.event_busy_rounded,
                          title: l10n.subErrorExpired,
                          subtitle: l10n.homeRenewHint,
                          actionLabel: l10n.subAddButton,
                          autofocusAction: true,
                          onAction: onAdd,
                        )
                      : ServersEmptyState(
                          icon: Icons.shield_outlined,
                          hero: const FetuLogo(size: 48),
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
          else if (nodes.isNotEmpty) ...[
            Builder(
              builder: (context) {
                final languageCode =
                    Localizations.localeOf(context).languageCode;
                final displayNames = serverDisplayNamesIn(
                  nodes,
                  languageCode: languageCode,
                );
                final idCounts = <String, int>{};
                final rowKeys = [
                  for (final node in nodes)
                    ValueKey<String>(
                      '${node.id}#${idCounts.update(node.id, (v) => v + 1, ifAbsent: () => 0)}',
                    ),
                ];
                final firstMultiProtocolIndex =
                    nodes.indexWhere((n) => n.channels.length >= 2);
                return SliverList.builder(
                  itemCount: nodes.length,
                  itemBuilder: (context, index) {
                    final node = nodes[index];
                    final pick = onSelected;
                    final chooseChannel = onChannelSelected;
                    return AppStaggeredReveal(
                      index: index,
                      offset: const Offset(0, 0.10),
                      child: ServerEntry(
                        key: rowKeys[index],
                        position: ServerRowPosition.of(index, nodes.length),
                        node: node,
                        focusNode:
                            attachFocus && index == 0 ? firstServerFocus : null,
                        rowAnchorKey: index == 0 ? firstServerAnchorKey : null,
                        protocolAnchorKey: index == firstMultiProtocolIndex
                            ? firstProtocolAnchorKey
                            : null,
                        active: identical(activeNode, node),
                        selected: identical(selectedNode, node),
                        displayName: displayNames[index],
                        subtitle: subtitleForNode?.call(node),
                        channels: node.channels,
                        selectedChannel: channelForNode?.call(node),
                        actualChannel: actualChannelForNode?.call(node),
                        onChannelSelected: chooseChannel == null
                            ? null
                            : (channel) => chooseChannel(node, channel),
                        busy: busyNodeId == node.id,
                        health: healthReport?.resultFor(node),
                        onTap: pick == null ? null : () => pick(node),
                      ),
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
