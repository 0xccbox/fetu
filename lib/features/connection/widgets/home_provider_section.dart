import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_list_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/screens/subscription_screen.dart';
import '../../subscription/services/node_lookup.dart';
import '../../subscription/widgets/home_server_list.dart';
import '../../subscription/widgets/server_location.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../controllers/connection_controller.dart';
import '../controllers/home_selection_controller.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../models/connection_state.dart' as vpn;
import 'connect_hint_sliver.dart';
import 'provider_links_bar.dart';
import 'smart_selection_button.dart';

/// Секция одного провайдера на главном экране: его серверы, сообщение
/// провайдера, кнопка умного выбора и действия подписки.
///
/// Тонкий оркестратор: все решения принимает [HomeSelectionController].
/// Перестраивается только при смене состояния туннеля, выбора, списка
/// серверов или предпочтений канала — метрики скорости его не трогают.
class HomeProviderSection extends StatelessWidget {
  /// Создаёт секцию провайдера с номером [index] в `ProvidersController.all`.
  const HomeProviderSection({
    super.key,
    required this.index,
    required this.selection,
    required this.firstServerFocus,
    required this.sectionAnchor,
  });

  /// Номер провайдера (0 — основной).
  final int index;

  /// Логика выбора и подключения сервера.
  final HomeSelectionController selection;

  /// Фокус первой строки основного провайдера.
  final FocusNode firstServerFocus;

  /// Якорь секции для прокрутки к серверам.
  final GlobalKey sectionAnchor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final providers = context.watch<ProvidersController>();
    final servers = context.watch<ServerListController>();
    // Подписка нужна, чтобы закреплённый канал сразу отражался в карточке.
    context.watch<NodeProtocolPreferenceController>();
    final (state, preparing) = context.select(
      (ConnectionController c) => (c.state, c.isPreparing),
    );
    // Смена активного узла, умного режима и канала перестраивает секцию.
    context.select(
      (ConnectionController c) => (
        c.switchingNodeId,
        c.currentNodeOrigin,
        c.isCurrentNodeSmart,
        c.currentSmartReason,
        c.currentNode?.effectiveChannelKey,
      ),
    );
    final isAdvancedMode = context.select(
      (SettingsController s) => s.mode == UiExperienceMode.advanced,
    );

    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) {
        final all = providers.all;
        if (index >= all.length) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        final c = all[index];
        final subscription = c.subscription;
        final expired = c.isExpired;
        final current = selection.current;
        final chosen = selection.selection;
        final isSmartActive = selection.isSmartActive;
        final canChoose =
            subscription != null && selection.canSelect(subscription);
        final languageCode = Localizations.localeOf(context).languageCode;
        final providerMessage = subscription?.providerMessageFor(languageCode);
        final links = ProviderLinksBar.forSubscription(
          subscription,
          languageCode: languageCode,
        );
        final isSmartSource =
            selection.isSmartOwner(c.storageKey, subscription) ||
                ((state == vpn.ConnectionState.connecting || preparing) &&
                    selection.isSmartConnectingFor(c.storageKey, subscription));
        final manualSwitchNode = selection.manualSwitchingNode;
        final isSmartTransition = isSmartSource &&
            (state == vpn.ConnectionState.connecting ||
                preparing ||
                selection.isSwitchingToSmart ||
                (isSmartActive && servers.isMeasuring));
        final isSmartConnected = state == vpn.ConnectionState.connected &&
            isSmartSource &&
            !isSmartTransition;
        final isSmartConnecting = isSmartTransition;
        final smartButton = !expired &&
                subscription != null &&
                subscription.isSmartSelectionEnabled
            ? SmartSelectionButton(
                isSelected: isSmartConnected,
                isConnecting: isSmartConnecting,
                isLoading: servers.isMeasuring,
                statusText:
                    isSmartConnected ? selection.activeSmartReason : null,
                activeServerName: isSmartConnected && current != null
                    ? serverDisplayName(current)
                    : null,
                onTap: canChoose
                    ? () => _onSmartTap(context, () => c.subscription)
                    : null,
              )
            : null;
        final onAdd = providers.primary.restoreFailed
            ? null
            : () => addSubscriptionFlow(context);
        final firstWithServers = all.indexWhere(
          (p) =>
              !p.isExpired &&
              (p.subscription?.selectableNodes.isNotEmpty ?? false),
        );
        final showHintHere = firstWithServers == index;

        return HomeServerList(
          providerInfo: (providerMessage != null || links.isNotEmpty)
              ? ProviderLinksBar(
                  message: providerMessage,
                  links: links,
                  trustedHosts: c.trustedLinkHosts,
                )
              : null,
          updateStatus: subscriptionUpdateStatusMessage(l10n, c.refreshStatus),
          hasUpdateError: c.refreshStatus?.error != null,
          lastUpdatedAt: c.lastUpdatedAt,
          subscription: subscription,
          activeNode:
              (isSmartActive || manualSwitchNode != null) ? null : current,
          selectedNode: manualSwitchNode ??
              ((state == vpn.ConnectionState.connecting &&
                      !isSmartActive &&
                      chosen?.smart != true)
                  ? chosen?.node
                  : null),
          firstServerFocus: firstServerFocus,
          attachFocus: firstWithServers == index,
          sectionAnchor: sectionAnchor,
          loading: c.isLoading,
          expired: expired,
          restoreFailed: c.restoreFailed,
          sessionOnly: c.sessionOnly,
          smartSelectionWidget: smartButton,
          connectHint: showHintHere
              ? ConnectHintBanner(
                  connected: state.isActive,
                  hasServers: true,
                )
              : null,
          onSubmitUrl: subscription == null &&
                  !expired &&
                  !c.restoreFailed &&
                  onAdd != null
              ? (url) => submitSubscriptionUrlFlow(context, url)
              : null,
          mode: isAdvancedMode
              ? UiExperienceMode.advanced
              : UiExperienceMode.simple,
          channelForNode: selection.channelForNode,
          // [current] уже найден один раз за сборку секции: не пересобираем
          // список всех узлов на каждую строку списка серверов.
          actualChannelForNode: (node) =>
              current != null && identical(current, node)
                  ? selection.channelForRunning(node)
                  : null,
          onChannelSelected: canChoose ? selection.chooseProtocol : null,
          busyNodeId: (isSmartActive || manualSwitchNode != null)
              ? null
              : context.read<ConnectionController>().switchingNodeId,
          onSelected: canChoose
              ? (node) async {
                  if (!selection.connection.state.isActive &&
                      !await confirmAndroidVpnDisclosure(context)) {
                    return;
                  }
                  if (!context.mounted || !providers.all.contains(c)) return;
                  final nodes = c.nodes;
                  final index = NodeLookup.indexOf(nodes, node);
                  if (index >= 0) selection.onServerTap(nodes[index]);
                }
              : null,
          onAdd: onAdd,
          onRetry: c.restoreFailed ? c.initialize : null,
          onRefresh:
              c.subscriptionUrl == null || (c.restoreFailed && !c.sessionOnly)
                  ? null
                  : () => refreshSubscriptionFlow(
                        context,
                        target: c,
                        showError: false,
                      ),
          onRemove: subscription == null
              ? null
              : () => removeSubscriptionFlow(context, target: c),
          onManage: subscription != null ||
                  (index == 0 && (expired || c.restoreFailed))
              ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SensitiveContent(
                        child: SubscriptionScreen(controller: c),
                      ),
                    ),
                  )
              : null,
        );
      },
    );
  }

  /// Умный выбор: при отсутствии подходящего сервера показывает подсказку.
  Future<void> _onSmartTap(
    BuildContext context,
    Subscription? Function() currentSubscription,
  ) async {
    if (!selection.connection.state.isActive &&
        !await confirmAndroidVpnDisclosure(context)) {
      return;
    }
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final unavailableText =
        AppLocalizations.of(context)!.smartSelectionUnavailable;
    messenger.hideCurrentSnackBar();
    final source = currentSubscription();
    if (source == null) return;
    final outcome = await selection.onSmartTap(source);
    if (outcome != SmartSelectOutcome.unavailable || !context.mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(unavailableText)));
  }
}
