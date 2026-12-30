import 'dart:async';

import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_health_controller.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../servers/models/server_health.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/controllers/subscription_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_error.dart';
import '../../subscription/screens/subscription_screen.dart';
import '../../subscription/services/node_lookup.dart';
import '../../subscription/widgets/device_share_sheet.dart';
import '../../subscription/widgets/home_server_list.dart';
import '../../subscription/widgets/server_location.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../controllers/connection_controller.dart';
import '../controllers/home_selection_controller.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../models/connection_state.dart' as vpn;
import 'provider_links_bar.dart';
import 'server_health_actions.dart';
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
    this.firstServerAnchorKey,
    this.firstProtocolAnchorKey,
    this.checkServersOnRefresh = false,
  });

  /// Номер провайдера (0 — основной).
  final int index;

  /// Логика выбора и подключения сервера.
  final HomeSelectionController selection;

  /// Фокус первой строки основного провайдера.
  final FocusNode firstServerFocus;

  /// Якорь секции для прокрутки к серверам.
  final GlobalKey sectionAnchor;

  /// Якорь первой строки сервера для живой подсказки.
  final GlobalKey? firstServerAnchorKey;

  /// Якорь первой капсулы выбора протокола (2+ канала) для живой подсказки.
  final GlobalKey? firstProtocolAnchorKey;

  /// Обновлять ли точки доступности после ручного обновления одной подписки.
  final bool checkServersOnRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Секция слушает только снимок своего провайдера: уведомления других
    // провайдеров и метрики скорости её не перестраивают.
    final snapshot = context.select<ProvidersController, _SectionSnapshot>(
      (providers) => _SectionSnapshot.from(providers, index),
    );
    final isMeasuringHere = context.select<ServerListController, bool>(
      (servers) => servers.isMeasuringFor(snapshot.subscription),
    );
    final providerKey = snapshot.controller?.storageKey;
    final healthReport =
        context.select<ServerHealthController?, ServerHealthReport?>(
      (controller) =>
          providerKey == null ? null : controller?.reportFor(providerKey),
    );
    final hasHealthCheck = context.select<ServerHealthController?, bool>(
      (controller) => controller != null,
    );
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
        c.currentNode?.candidateKey,
      ),
    );

    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) {
        final c = snapshot.controller;
        if (c == null) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        final subscription = snapshot.subscription;
        final expired = snapshot.expired;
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
        final isSmartSelectingHere =
            selection.isSmartSelectingFor(c.storageKey) || isMeasuringHere;
        final isSmartSwitchingHere =
            selection.isSwitchingToSmartFor(c.storageKey, subscription);
        final isSmartSource =
            selection.isSmartOwner(c.storageKey, subscription) ||
                isSmartSelectingHere ||
                isSmartSwitchingHere ||
                ((state == vpn.ConnectionState.connecting || preparing) &&
                    selection.isSmartConnectingFor(c.storageKey, subscription));
        final manualSwitchNode = selection.manualSwitchingNode;
        final isSmartTransition = isSmartSource &&
            (isSmartSelectingHere ||
                isSmartSwitchingHere ||
                (selection.isSmartConnectingFor(c.storageKey, subscription) &&
                    (state == vpn.ConnectionState.connecting || preparing)) ||
                (isSmartActive && isMeasuringHere));
        final isSmartConnected = state == vpn.ConnectionState.connected &&
            isSmartSource &&
            !isSmartTransition;
        final isSmartConnecting = isSmartTransition;
        // Пока работает умный выбор, акцент живёт только на его карточке:
        // ни строка выбранной страны, ни её протокол не подсвечиваются.
        final smartOwnsSurface = isSmartActive || isSmartSource;
        final smartButton = !expired &&
                subscription != null &&
                subscription.isSmartSelectionEnabled
            ? SmartSelectionButton(
                isSelected: isSmartConnected,
                isConnecting: isSmartConnecting,
                isLoading: isMeasuringHere ||
                    (isSmartSelectingHere && !isSmartConnected),
                statusText:
                    isSmartConnected ? selection.activeSmartReason : null,
                activeServerName: isSmartConnected && current != null
                    ? serverDisplayName(current, languageCode: languageCode)
                    : null,
                onTap: canChoose
                    ? () => _onSmartTap(context, () => c.subscription)
                    : null,
              )
            : null;
        final onAdd = snapshot.primaryRestoreFailed
            ? null
            : () => addSubscriptionFlow(context);
        final showHintHere = snapshot.firstWithServers == index;

        return HomeServerList(
          providerInfo: (providerMessage != null || links.isNotEmpty)
              ? ProviderLinksBar(
                  message: providerMessage,
                  links: links,
                  trustedHosts: c.trustedLinkHosts,
                )
              : null,
          updateStatus:
              subscriptionUpdateStatusMessage(l10n, snapshot.refreshStatus),
          hasUpdateError: snapshot.refreshStatus?.error != null,
          lastUpdatedAt: snapshot.lastUpdatedAt,
          subscription: subscription,
          activeNode:
              (smartOwnsSurface || manualSwitchNode != null) ? null : current,
          selectedNode: manualSwitchNode ??
              ((state == vpn.ConnectionState.connecting &&
                      !isSmartActive &&
                      chosen?.smart != true)
                  ? chosen?.node
                  : null),
          firstServerFocus: firstServerFocus,
          attachFocus: snapshot.firstWithServers == index,
          sectionAnchor: sectionAnchor,
          loading: snapshot.loading,
          expired: expired,
          restoreFailed: snapshot.restoreFailed,
          sessionOnly: snapshot.sessionOnly,
          smartSelectionWidget: smartButton,
          firstServerAnchorKey: showHintHere ? firstServerAnchorKey : null,
          firstProtocolAnchorKey: showHintHere ? firstProtocolAnchorKey : null,
          onSubmitUrl: subscription == null &&
                  !expired &&
                  !snapshot.restoreFailed &&
                  onAdd != null
              ? (url) => submitSubscriptionUrlFlow(context, url)
              : null,
          channelForNode: selection.channelForNode,
          // [current] уже найден один раз за сборку секции: не пересобираем
          // список всех узлов на каждую строку списка серверов.
          actualChannelForNode: (node) =>
              !smartOwnsSurface && current != null && identical(current, node)
                  ? selection.channelForRunning(node)
                  : null,
          // Во время уже идущей попытки каналы зафиксированы: иначе выбор
          // «применится» к следующему подключению, а не к текущему.
          onChannelSelected:
              canChoose && state != vpn.ConnectionState.connecting
                  ? selection.chooseProtocol
                  : null,
          busyNodeId: (isSmartActive || manualSwitchNode != null)
              ? null
              : context.read<ConnectionController>().switchingNodeId,
          showSectionDivider: index > 0,
          onSelected: canChoose
              ? (node) async {
                  if (!selection.connection.state.isActive &&
                      !await confirmAndroidVpnDisclosure(context)) {
                    return;
                  }
                  if (!context.mounted ||
                      !context.read<ProvidersController>().all.contains(c)) {
                    return;
                  }
                  final nodes = c.nodes;
                  final index = NodeLookup.indexOf(nodes, node);
                  if (index >= 0) selection.onServerTap(nodes[index]);
                }
              : null,
          onAdd: onAdd,
          onRetry: snapshot.restoreFailed ? c.initialize : null,
          onResetProtectedStorage: snapshot.restoreFailed && !snapshot.loading
              ? () => resetProtectedStorageFlow(context)
              : null,
          onRefresh: snapshot.subscriptionUrl == null ||
                  (snapshot.restoreFailed && !snapshot.sessionOnly)
              ? null
              : () => unawaited(_refreshProvider(context, c)),
          onRemove: subscription == null
              ? null
              : () => removeSubscriptionFlow(context, target: c),
          onManage: subscription != null ||
                  (index == 0 && (expired || c.restoreFailed))
              ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SubscriptionScreen(controller: c),
                    ),
                  )
              : null,
          onCheckServers: !expired &&
                  hasHealthCheck &&
                  subscription != null &&
                  c.nodes.isNotEmpty
              ? () => unawaited(
                    checkServersAndShowResult(
                      context,
                      providerKey: c.storageKey,
                    ),
                  )
              : null,
          onShare: !expired &&
                  subscription != null &&
                  (c.subscriptionUrl ?? '').trim().isNotEmpty
              ? () => unawaited(
                    showDeviceShareSheet(context, initialProvider: c),
                  )
              : null,
          healthReport: healthReport,
        );
      },
    );
  }

  /// Обновляет подписку одного провайдера и тихо обновляет точки доступности.
  Future<void> _refreshProvider(
    BuildContext context,
    SubscriptionController controller,
  ) async {
    final beforeUpdated = controller.lastUpdatedAt;
    final beforeStatus = controller.refreshStatus;
    await refreshSubscriptionFlow(
      context,
      target: controller,
      showError: false,
    );
    if (!context.mounted) return;
    final ranRefresh = controller.lastUpdatedAt != beforeUpdated ||
        controller.refreshStatus != beforeStatus;
    if (!ranRefresh || controller.refreshStatus?.error != null) return;
    if (!checkServersOnRefresh ||
        controller.isExpired ||
        controller.nodes.isEmpty) {
      return;
    }
    await checkServersAndShowResult(
      context,
      providerKey: controller.storageKey,
      quiet: true,
      showNotice: false,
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
    final unavailableText =
        AppLocalizations.of(context)!.smartSelectionUnavailable;
    final source = currentSubscription();
    if (source == null) return;
    final outcome = await selection.onSmartTap(source);
    if (outcome != SmartSelectOutcome.unavailable || !context.mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: unavailableText,
        tone: AppNoticeTone.warning,
      ),
    );
  }
}

/// Снимок данных секции провайдера для точечной пересборки.
///
/// Сравнивает подписку по идентичности: её `operator ==` учитывает только
/// часть полей, а обновление любого другого поля должно перестроить секцию.
@immutable
class _SectionSnapshot {
  const _SectionSnapshot({
    required this.controller,
    required this.subscription,
    required this.expired,
    required this.loading,
    required this.restoreFailed,
    required this.sessionOnly,
    required this.refreshStatus,
    required this.lastUpdatedAt,
    required this.subscriptionUrl,
    required this.urlSignature,
    required this.firstWithServers,
    required this.primaryRestoreFailed,
  });

  factory _SectionSnapshot.from(ProvidersController providers, int index) {
    final all = providers.all;
    final primaryRestoreFailed = providers.primary.restoreFailed;
    if (index >= all.length) {
      return _SectionSnapshot(
        controller: null,
        subscription: null,
        expired: false,
        loading: false,
        restoreFailed: false,
        sessionOnly: false,
        refreshStatus: null,
        lastUpdatedAt: null,
        subscriptionUrl: null,
        urlSignature: '',
        firstWithServers: -1,
        primaryRestoreFailed: primaryRestoreFailed,
      );
    }
    final c = all[index];
    final firstWithServers = all.indexWhere(
      (p) => !p.isExpired && p.nodes.isNotEmpty,
    );
    return _SectionSnapshot(
      controller: c,
      subscription: c.subscription,
      expired: c.isExpired,
      loading: c.isLoading,
      restoreFailed: c.restoreFailed,
      sessionOnly: c.sessionOnly,
      refreshStatus: c.refreshStatus,
      lastUpdatedAt: c.lastUpdatedAt,
      subscriptionUrl: c.subscriptionUrl,
      urlSignature: _urlSignature(c),
      firstWithServers: firstWithServers,
      primaryRestoreFailed: primaryRestoreFailed,
    );
  }

  static String _urlSignature(SubscriptionController c) =>
      '${c.subscriptionUrl ?? ''}|${c.fallbackUrls.join('|')}';

  final SubscriptionController? controller;
  final Subscription? subscription;
  final bool expired;
  final bool loading;
  final bool restoreFailed;
  final bool sessionOnly;
  final ({bool inProgress, SubscriptionError? error})? refreshStatus;
  final DateTime? lastUpdatedAt;
  final String? subscriptionUrl;
  final String urlSignature;
  final int firstWithServers;
  final bool primaryRestoreFailed;

  @override
  bool operator ==(Object other) =>
      other is _SectionSnapshot &&
      identical(other.controller, controller) &&
      identical(other.subscription, subscription) &&
      other.expired == expired &&
      other.loading == loading &&
      other.restoreFailed == restoreFailed &&
      other.sessionOnly == sessionOnly &&
      other.refreshStatus == refreshStatus &&
      other.lastUpdatedAt == lastUpdatedAt &&
      other.subscriptionUrl == subscriptionUrl &&
      other.urlSignature == urlSignature &&
      other.firstWithServers == firstWithServers &&
      other.primaryRestoreFailed == primaryRestoreFailed;

  @override
  int get hashCode => Object.hash(
        identityHashCode(controller),
        identityHashCode(subscription),
        expired,
        loading,
        restoreFailed,
        sessionOnly,
        refreshStatus,
        lastUpdatedAt,
        subscriptionUrl,
        urlSignature,
        firstWithServers,
        primaryRestoreFailed,
      );
}
