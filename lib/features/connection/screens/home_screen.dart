import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_list_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../subscription/controllers/subscription_controller.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_node.dart';
import '../../subscription/screens/subscription_screen.dart';
import '../../subscription/services/node_lookup.dart';
import '../../subscription/widgets/home_server_list.dart';
import '../../subscription/widgets/server_location.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../controllers/connection_controller.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../models/connection_state.dart' as vpn;
import '../models/server_node.dart' show ProtocolType, ServerNode;
import '../widgets/compact_connect_button.dart';
import '../widgets/connection_panel.dart';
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
  static const _scrollDuration = Duration(milliseconds: 300);

  final _mobileScroll = ScrollController();
  final _wideScroll = ScrollController();
  final _firstServer = FocusNode();
  final _serversAnchor = GlobalKey();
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

  Future<void> _showServers({
    required bool wide,
    required double? offset,
  }) async {
    final scroll = wide ? _wideScroll : _mobileScroll;
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    final position = scroll.position;
    final anchor = _firstServer.context ?? _serversAnchor.currentContext;
    if (offset == null && anchor != null) {
      await Scrollable.ensureVisible(
        anchor,
        duration: _scrollDuration,
        curve: Curves.easeOutCubic,
      );
    } else if (offset != null && (wide || position.pixels < offset)) {
      final target = offset.clamp(0.0, position.maxScrollExtent);
      if (position.pixels != target) {
        await scroll.animateTo(
          target,
          duration: _scrollDuration,
          curve: Curves.easeOutCubic,
        );
      }
    }
    if (mounted && _firstServer.context != null) _firstServer.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final subscriptions = context.watch<SubscriptionController>();
    final servers = context.watch<ServerListController>();
    final protocolPreferences =
        context.watch<NodeProtocolPreferenceController>();
    final connection = context.read<ConnectionController>();
    // Смена метрик не перестраивает каркас экрана или список серверов.
    final subscription = subscriptions.subscription;
    final expired = subscriptions.isExpired;
    final nodes = expired ? const <SubscriptionNode>[] : subscriptions.nodes;
    final (
      state,
      activeName,
      activeCountry,
      hasError,
      activeIndex,
      switchingNodeId
    ) = context.select(
      (ConnectionController c) {
        final node = c.currentNode;
        final origin = c.currentNodeOrigin;
        final cleanName = node == null ? '' : stripLeadingFlags(node.name);
        return (
          c.state,
          node == null ? null : (cleanName.isEmpty ? node.id : cleanName),
          node?.countryCode,
          c.errorCode != null,
          origin is SubscriptionNode ? NodeLookup.indexOf(nodes, origin) : -1,
          c.switchingNodeId,
        );
      },
    );
    final hasServers = nodes.isNotEmpty;
    final pending = state.isTransitioning ||
        switchingNodeId != null ||
        (subscriptions.isLoading && !state.isActive);
    final selection = _selection;
    final explicit = !expired &&
            selection != null &&
            identical(subscription, selection.source)
        ? selection.node
        : null;
    // Без ручного выбора «Старт» берёт последний запущенный сервер или первый.
    final selected = explicit ?? servers.defaultNode(subscription);
    final showCurrent =
        state.isActive || state == vpn.ConnectionState.disconnecting;
    // Отмечаем только исходную карточку, даже если ID узлов совпадают.
    final current = showCurrent && activeIndex >= 0 ? nodes[activeIndex] : null;
    final nodeName = showCurrent
        ? activeName
        : selected == null
            ? null
            : serverDisplayName(selected);
    final nodeCountry = showCurrent ? activeCountry : selected?.country;
    final label = switch (state) {
      vpn.ConnectionState.connecting => l10n.statusConnecting,
      vpn.ConnectionState.disconnecting => l10n.statusDisconnecting,
      vpn.ConnectionState.connected => l10n.homeDisconnect,
      _ when subscriptions.restoreFailed && !hasServers => l10n.homeRetry,
      _ => l10n.nodeConnect,
    };
    final actionIcon = subscriptions.restoreFailed && !hasServers
        ? Icons.refresh_rounded
        : Icons.power_settings_new;
    final branding = subscription?.branding;
    final links = ProviderLinksBar.forBranding(branding);
    final providerMessage = subscription?.providerMessage;

    bool canSelect(Subscription source) =>
        identical(subscriptions.subscription, source) &&
        !source.isExpired &&
        !subscriptions.isLoading &&
        !state.isTransitioning &&
        switchingNodeId == null;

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
            subscription: subscription,
          );
      return node.toProtocolCandidates(preferred: preferred);
    }

    Future<void> switchToNode(SubscriptionNode node) async {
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
        relayCandidates: subscription?.resolveRelayCandidates(node) ?? const [],
        origin: node,
      );
      if (switched) await servers.rememberServer(node);
    }

    void select(
      SubscriptionNode node, {
      bool smart = false,
      ProtocolType? protocol,
    }) {
      if (subscription == null || !canSelect(subscription)) return;
      final active = state.isActive;
      if (active && identical(current, node)) return;
      setState(() {
        _selectionRevision++;
        _selection = (
          source: subscription,
          node: node,
          smart: smart,
          protocol: protocol,
        );
      });
      if (active) unawaited(switchToNode(node));
    }

    Future<void> chooseProtocol(
      SubscriptionNode node,
      ProtocolType? protocol,
    ) async {
      if (switchingNodeId != null) return;
      final origin = connection.currentNodeOrigin;
      final originIndex =
          origin is SubscriptionNode ? NodeLookup.indexOf(nodes, origin) : -1;
      final nodeIndex =
          nodes.indexWhere((candidate) => identical(candidate, node));
      final active = connection.state.isActive &&
          originIndex >= 0 &&
          originIndex == nodeIndex;
      if (!active) {
        await protocolPreferences.setPreference(node.id, protocol);
        return;
      }
      final switched = await connection.switchProtocol(protocol);
      if (switched) {
        await protocolPreferences.setPreference(node.id, protocol);
      }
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
      select(
        best,
        smart: true,
        protocol: servers.lastSmartResult?.protocolHint,
      );
    }

    final canChoose = subscription != null && canSelect(subscription);
    final smartButton =
        !expired && subscription != null && subscription.isSmartSelectionEnabled
            ? SmartSelectionButton(
                isSelected: !showCurrent &&
                    selection?.smart == true &&
                    selected != null &&
                    identical(selected, servers.lastSmartResult?.server.node),
                isLoading: servers.isMeasuring,
                statusText: servers.lastSmartResult?.reasonText,
                onTap: canChoose ? () => smartSelect(subscription) : null,
              )
            : null;
    final updateStatus = subscriptionUpdateStatusMessage(
      l10n,
      subscriptions.refreshStatus,
    );
    final onAdd =
        subscriptions.restoreFailed ? null : () => addSubscriptionFlow(context);
    void manageSubscription() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const SubscriptionScreen(),
          ),
        );
    final isAdvancedMode = context.select(
      (SettingsController s) => s.mode == UiExperienceMode.advanced,
    );
    final list = HomeServerList(
      providerInfo: links.isEmpty && providerMessage == null
          ? null
          : ProviderLinksBar(links: links, message: providerMessage),
      updateStatus: updateStatus,
      subscription: subscription,
      activeNode: current,
      selectedNode: showCurrent ? null : selected,
      firstServerFocus: _firstServer,
      sectionAnchor: _serversAnchor,
      loading: subscriptions.isLoading,
      expired: expired,
      restoreFailed: subscriptions.restoreFailed,
      sessionOnly: subscriptions.sessionOnly,
      smartSelectionWidget: smartButton,
      latencyForNode: servers.latencyForNodeInstance,
      subtitleForNode: isAdvancedMode ? advancedNodeSubtitle : null,
      mode:
          isAdvancedMode ? UiExperienceMode.advanced : UiExperienceMode.simple,
      protocolForNode: protocolForNode,
      actualProtocolForNode: actualProtocolForNode,
      onProtocolSelected: canChoose ? chooseProtocol : null,
      busyNodeId: switchingNodeId,
      onSelected: canChoose ? select : null,
      onAdd: onAdd,
      onRefresh: subscriptions.subscriptionUrl == null ||
              (subscriptions.restoreFailed && !subscriptions.sessionOnly)
          ? null
          : subscriptions.refresh,
      onRemove:
          subscription == null ? null : () => removeSubscriptionFlow(context),
      onManage:
          expired || subscriptions.restoreFailed ? manageSubscription : null,
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: HomeAppBar(
        title: branding?.appName,
        onAddSubscription: subscriptions.isLoading ? null : onAdd,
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
              showsMetrics: showCurrent,
              showsError: hasError,
            );
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final shortViewport = constraints.maxHeight < 240 + 130 * textScale;
            final pinned = !wide && !shortViewport;
            final offset = wide ? 0.0 : (pinned ? header.collapseExtent : null);

            Future<void> primaryAction() async {
              if (connection.state.isTransitioning ||
                  switchingNodeId != null ||
                  (subscriptions.isLoading && !connection.state.isActive)) {
                return;
              }
              final node = selected;
              var candidates = const <ServerNode>[];
              if (!connection.state.isActive) {
                if (subscriptions.restoreFailed && !hasServers) {
                  return subscriptions.initialize();
                }
                if (!hasServers ||
                    subscriptions.subscription?.isExpired == true) {
                  return addSubscriptionFlow(context);
                }
                if (node == null) {
                  return _showServers(wide: wide, offset: offset);
                }
                if (subscription == null || !canSelect(subscription)) return;
                // Запуск подключения закрепляет текущий выбор, даже при ошибке.
                _selectionRevision++;
                final revision = _selectionRevision;
                unawaited(servers.rememberServer(node));
                // Подбор канала «Авто» — сетевой зонд; если за это время
                // пользователь выбрал другой узел, подключение отменяется.
                candidates = await candidatesFor(node);
                if (!mounted || _selectionRevision != revision) return;
              }
              await connection.toggle(
                resolveNode: candidates.isNotEmpty
                    ? () => candidates.first
                    : node?.toServerNode,
                resolveCandidates: candidates.isNotEmpty
                    ? () => candidates
                    : node?.toProtocolCandidates,
                resolveRelays: node != null && subscription != null
                    ? () => subscription.resolveRelayCandidates(node)
                    : null,
                origin: node,
              );
            }

            final panel = ConnectionPanel(
              nodeName: nodeName,
              alignTop: pinned,
              actionLabel: label,
              actionIcon: actionIcon,
              onAction: pending ? null : primaryAction,
            );
            final compact = CompactConnectButton(
              label: label,
              icon: actionIcon,
              nodeName: nodeName,
              nodeCountry: nodeCountry,
              onPressed: pending ? null : primaryAction,
            );

            if (wide) {
              return HomeWideRow(
                left: CustomScrollView(
                  key: const PageStorageKey('wide-servers'),
                  controller: _wideScroll,
                  slivers: [list],
                ),
                middle: const VerticalDivider(width: 1),
                right: SingleChildScrollView(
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
                  SliverToBoxAdapter(child: panel),
                list,
                // Даже единственный сервер должен докручиваться до свёрнутой шапки.
                if (pinned)
                  SliverLayoutBuilder(
                    builder: (context, sliverConstraints) => SliverToBoxAdapter(
                      child: SizedBox(
                        height: (sliverConstraints.viewportMainAxisExtent +
                                header.collapseExtent -
                                sliverConstraints.precedingScrollExtent)
                            .clamp(
                          0.0,
                          sliverConstraints.viewportMainAxisExtent,
                        ),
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
