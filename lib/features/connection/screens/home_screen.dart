import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_list_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_node.dart';
import '../../subscription/screens/subscription_screen.dart';
import '../../subscription/services/node_lookup.dart';
import '../../subscription/widgets/home_server_list.dart';
import '../../subscription/widgets/server_location.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../controllers/connection_controller.dart';
import '../controllers/node_protocol_chooser.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../models/connection_state.dart' as vpn;
import '../models/server_node.dart' show ProtocolType, ServerNode;
import '../widgets/connect_hint_sliver.dart';
import '../widgets/connection_status_panel.dart';
import '../widgets/home_app_bar.dart';
import '../widgets/home_connection_header.dart';
import '../widgets/home_wide_row.dart';
import '../widgets/provider_links_bar.dart';
import '../widgets/smart_selection_button.dart';

/// Главный экран со сворачиваемой панелью подключения и списком серверов.
class HomeScreen extends StatefulWidget {
  /// Создаёт главный экран приложения.
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _wideBreakpoint = 600.0;

  final _mobileScroll = ScrollController();
  final _wideScroll = ScrollController();
  final _firstServer = FocusNode();
  final _sectionKeys = <GlobalKey>[];

  ({
    Subscription source,
    SubscriptionNode node,
    bool smart,
    ProtocolType? protocol
  })? _selection;
  int _selectionRevision = 0;

  @override
  void dispose() {
    _mobileScroll.dispose();
    _wideScroll.dispose();
    _firstServer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final providers = context.watch<ProvidersController>();
    final controllers = providers.all;
    final subscriptions = providers.primary;
    final servers = context.watch<ServerListController>();
    final protocolPreferences =
        context.watch<NodeProtocolPreferenceController>();
    final connection = context.read<ConnectionController>();
    // Смена метрик не перестраивает каркас экрана или список серверов.
    final nodes = [
      for (final c in controllers)
        if (!c.isExpired) ...c.nodes,
    ];
    while (_sectionKeys.length < controllers.length) {
      _sectionKeys.add(GlobalKey());
    }
    final (state, hasError, activeIndex, switchingNodeId) = context.select(
      (ConnectionController c) {
        final origin = c.currentNodeOrigin;
        return (
          c.state,
          c.errorCode != null,
          origin is SubscriptionNode ? NodeLookup.indexOf(nodes, origin) : -1,
          c.switchingNodeId,
        );
      },
    );
    final selection = _selection;
    final showCurrent =
        state.isActive || state == vpn.ConnectionState.disconnecting;
    // Отмечаем только исходную карточку, даже если ID узлов совпадают.
    final current = showCurrent && activeIndex >= 0 ? nodes[activeIndex] : null;
    final isSmartActive = showCurrent &&
        (connection.isCurrentNodeSmart || selection?.smart == true);

    /// Подписка, которой принадлежит узел.
    Subscription? sourceOf(SubscriptionNode node) {
      for (final c in controllers) {
        if (c.isExpired) continue;
        if (c.nodes.any((candidate) => identical(candidate, node))) {
          return c.subscription;
        }
      }
      return null;
    }

    bool canSelect(Subscription source) {
      final owner = providers.ownerOf(source);
      return owner != null &&
          !source.isExpired &&
          !owner.isLoading &&
          !state.isTransitioning &&
          switchingNodeId == null;
    }

    /// Протокол узла, выбранный пользователем (null — автоматический).
    ProtocolType? protocolForNode(SubscriptionNode node) {
      final preferred = protocolPreferences.preferenceFor(node.id);
      return preferred != null &&
              node.supportedProtocolTypes.contains(preferred)
          ? preferred
          : null;
    }

    /// Фактический протокол активного узла; null, если узел не активен.
    ProtocolType? actualProtocolForNode(SubscriptionNode node) =>
        showCurrent && identical(current, node)
            ? connection.currentNode?.protocol
            : null;

    /// Кандидаты подключения узла в порядке применения.
    ///
    /// Приоритет предпочтения: ручное закрепление → подсказка умного
    /// выбора от бэкенда → лучший канал для текущей сети («Авто») →
    /// порядок провайдера.
    Future<List<ServerNode>> candidatesFor(SubscriptionNode node) async {
      final selection = _selection;
      final smartHint = selection != null &&
              selection.smart &&
              identical(selection.node, node)
          ? selection.protocol
          : null;
      final preferred = protocolForNode(node) ??
          smartHint ??
          await servers.autoProtocolFor(
            node,
            subscription: sourceOf(node),
          );
      return node.toProtocolCandidates(preferred: preferred);
    }

    Future<void> switchToNode(
      SubscriptionNode node, {
      bool smart = false,
    }) async {
      // Revision фиксируется до сетевого зонда «Авто»: если пользователь
      // успел выбрать другой узел, устаревшее переключение отменяется,
      // чтобы не перетереть свежий выбор.
      final revision = _selectionRevision;
      final candidates = await candidatesFor(node);
      if (!mounted ||
          _selectionRevision != revision ||
          !identical(_selection?.node, node)) {
        return;
      }
      if (candidates.isEmpty || !connection.state.isActive) return;
      final switched = await connection.switchNode(
        candidates.first,
        fallbackNodes: candidates.skip(1).toList(growable: false),
        relayCandidates:
            sourceOf(node)?.resolveRelayCandidates(node) ?? const [],
        origin: node,
        isSmart: smart,
      );
      if (switched) await servers.rememberServer(node);
    }

    void select(
      SubscriptionNode node, {
      bool smart = false,
      ProtocolType? protocol,
    }) {
      final source = sourceOf(node);
      if (source == null || !canSelect(source)) return;
      final active = state.isActive;
      if (active && identical(current, node) && _selection?.smart == smart) {
        return;
      }
      setState(() {
        _selectionRevision++;
        _selection = (
          source: source,
          node: node,
          smart: smart,
          protocol: protocol,
        );
      });
      if (active) unawaited(switchToNode(node, smart: smart));
    }

    /// Подключает сервер одним тапом: закрепляет выбор и запускает туннель.
    Future<void> connectTo(
      SubscriptionNode node, {
      bool smart = false,
      ProtocolType? protocol,
    }) async {
      final source = sourceOf(node);
      if (source == null || !canSelect(source)) return;
      setState(() {
        _selectionRevision++;
        _selection = (
          source: source,
          node: node,
          smart: smart,
          protocol: protocol,
        );
      });
      final revision = _selectionRevision;
      // Запуск закрепляет выбор, даже если подключение завершится ошибкой.
      unawaited(servers.rememberServer(node));
      // Подбор канала «Авто» — сетевой зонд; если за это время пользователь
      // выбрал другой узел, подключение отменяется.
      final candidates = await candidatesFor(node);
      if (!mounted ||
          _selectionRevision != revision ||
          connection.state.isActive) {
        return;
      }
      await connection.toggle(
        resolveNode:
            candidates.isNotEmpty ? () => candidates.first : node.toServerNode,
        resolveCandidates: candidates.isNotEmpty
            ? () => candidates
            : node.toProtocolCandidates,
        resolveRelays: () => source.resolveRelayCandidates(node),
        origin: node,
        isSmart: smart,
      );
    }

    /// Тап по серверу: подключить, переключить (с отменой) или отключить.
    void onServerTap(SubscriptionNode node) {
      final source = sourceOf(node);
      if (source == null) return;
      if (!state.isActive) {
        unawaited(connectTo(node, smart: false));
        return;
      }
      if (identical(current, node) && !isSmartActive) {
        unawaited(connection.toggle());
        return;
      }
      if (!canSelect(source)) return;
      select(node, smart: false);
    }

    /// Выбор канала узла: активному узлу — живое переключение.
    Future<void> chooseProtocol(
      SubscriptionNode node,
      ProtocolType? protocol,
    ) async {
      if (switchingNodeId != null) return;
      final origin = connection.currentNodeOrigin;
      await NodeProtocolChooser(
        connection: connection,
        preferences: protocolPreferences,
      ).choose(
        node: node,
        protocol: protocol,
        originIndex:
            origin is SubscriptionNode ? NodeLookup.indexOf(nodes, origin) : -1,
        nodeIndex: nodes.indexWhere((c) => identical(c, node)),
        autoProtocol: () =>
            servers.autoProtocolFor(node, subscription: sourceOf(node)),
        isStale: () => !mounted || connection.switchingNodeId != null,
      );
    }

    Future<void> smartSelect(Subscription source) async {
      if (servers.isMeasuring || !canSelect(source)) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      final revision = _selectionRevision;
      SubscriptionNode? best;
      try {
        best = await servers.selectSmartServer(source);
      } catch (error) {
        if (kDebugMode) {
          debugPrint(
            '[HomeScreen] Smart selection failed: ${error.runtimeType}',
          );
        }
      }
      // Сетевой замер не должен переопределять более свежий ручной выбор.
      if (!context.mounted ||
          _selectionRevision != revision ||
          !canSelect(source)) {
        return;
      }
      if (best == null) {
        if (ModalRoute.of(context)?.isCurrent != true) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(l10n.smartSelectionUnavailable)),
          );
        return;
      }
      // Подсказка канала от бэкенда — первым кандидатом подключения.
      final hint = servers.lastSmartResult?.protocolHint;
      if (connection.state.isActive) {
        select(best, smart: true, protocol: hint);
      } else {
        unawaited(connectTo(best, smart: true, protocol: hint));
      }
    }

    final isAdvancedMode = context.select(
      (SettingsController s) => s.mode == UiExperienceMode.advanced,
    );
    final onAdd =
        subscriptions.restoreFailed ? null : () => addSubscriptionFlow(context);
    void manageSubscription() => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SubscriptionScreen()),
        );

    /// Секция одного провайдера: его серверы, сообщение и действия.
    Widget sectionFor(int index) {
      final c = controllers[index];
      final isPrimary = index == 0;
      final subscription = c.subscription;
      final expired = c.isExpired;
      final canChoose = subscription != null && canSelect(subscription);
      final explicit = !expired &&
              selection != null &&
              identical(subscription, selection.source)
          ? selection.node
          : null;
      // Без ручного выбора умный выбор опирается на последний сервер.
      final selected = explicit ?? servers.defaultNode(subscription);
      final providerMessage = subscription?.providerMessage;
      final links = ProviderLinksBar.forBranding(subscription?.branding);
      final isThisProviderActive =
          current != null && sourceOf(current) == subscription;
      final isSmartSelected = (isThisProviderActive && isSmartActive) ||
          (!showCurrent &&
              selection?.smart == true &&
              selected != null &&
              identical(selected, servers.lastSmartResult?.server.node) &&
              identical(subscription, selection?.source));
      final smartButton = !expired &&
              subscription != null &&
              subscription.isSmartSelectionEnabled
          ? SmartSelectionButton(
              isSelected: isSmartSelected,
              isLoading: servers.isMeasuring,
              statusText: servers.lastSmartResult?.reasonText,
              activeServerName: isThisProviderActive && isSmartActive
                  ? serverDisplayName(current)
                  : null,
              onTap: canChoose
                  ? () {
                      if (isThisProviderActive && isSmartActive) {
                        unawaited(connection.toggle());
                      } else {
                        smartSelect(subscription);
                      }
                    }
                  : null,
            )
          : null;
      return HomeServerList(
        providerInfo: (providerMessage != null || links.isNotEmpty)
            ? ProviderLinksBar(message: providerMessage, links: links)
            : null,
        updateStatus: subscriptionUpdateStatusMessage(l10n, c.refreshStatus),
        subscription: subscription,
        activeNode: isSmartActive ? null : current,
        selectedNode:
            state == vpn.ConnectionState.connecting ? selection?.node : null,
        firstServerFocus: _firstServer,
        attachFocus: isPrimary,
        sectionAnchor: _sectionKeys[index],
        loading: c.isLoading,
        expired: expired,
        restoreFailed: c.restoreFailed,
        sessionOnly: c.sessionOnly,
        smartSelectionWidget: smartButton,
        subtitleForNode: isAdvancedMode ? advancedNodeSubtitle : null,
        mode: isAdvancedMode
            ? UiExperienceMode.advanced
            : UiExperienceMode.simple,
        protocolForNode: protocolForNode,
        actualProtocolForNode: actualProtocolForNode,
        onProtocolSelected: canChoose ? chooseProtocol : null,
        busyNodeId: switchingNodeId,
        onSelected: canChoose ? onServerTap : null,
        onAdd: onAdd,
        onRetry: c.restoreFailed ? c.initialize : null,
        onRefresh:
            c.subscriptionUrl == null || (c.restoreFailed && !c.sessionOnly)
                ? null
                : c.refresh,
        onRemove: subscription == null
            ? null
            : () => removeSubscriptionFlow(context, target: c),
        onManage: isPrimary && (expired || c.restoreFailed)
            ? manageSubscription
            : null,
      );
    }

    final lists = [
      ConnectHintSliver(
        connected: state.isActive,
        hasServers: nodes.isNotEmpty,
      ),
      for (var i = 0; i < controllers.length; i++) sectionFor(i),
    ];

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: HomeAppBar(
        onAddSubscription: providers.isLoading ? null : onAdd,
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final insets = MediaQuery.viewPaddingOf(context);
            final wide =
                constraints.maxWidth - insets.horizontal > _wideBreakpoint;
            final header = HomeHeaderGeometry.of(
              context,
              showsError: hasError,
              showsStats: state.isActive,
            );
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final pinned =
                !wide && constraints.maxHeight >= 240 + 130 * textScale;

            const panel = ConnectionStatusPanel();
            const compact = CompactStatusBar();

            if (wide) {
              return HomeWideRow(
                left: CustomScrollView(
                  key: const PageStorageKey('wide-servers'),
                  controller: _wideScroll,
                  slivers: lists,
                ),
                middle: const VerticalDivider(width: 1),
                right: const SingleChildScrollView(
                  primary: false,
                  child: panel,
                ),
              );
            }

            return CustomScrollView(
              key: const PageStorageKey('mobile-home'),
              controller: _mobileScroll,
              slivers: [
                if (pinned)
                  HomeConnectionHeader(
                    geometry: header,
                    expanded: panel,
                    compact: compact,
                  )
                else
                  const SliverToBoxAdapter(child: panel),
                ...lists,
                // Даже единственный сервер должен докручиваться до свёрнутой шапки.
                if (pinned)
                  SliverLayoutBuilder(
                    builder: (context, constraints) => SliverToBoxAdapter(
                      child: SizedBox(
                        height: (constraints.viewportMainAxisExtent +
                                header.collapseExtent -
                                constraints.precedingScrollExtent)
                            .clamp(0.0, constraints.viewportMainAxisExtent),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
