import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/app/data_disclosure_dialog.dart';
import '../../../core/constants/server_constants.dart';
import '../../../core/di/modules/connection_fix_coordinator.dart';
import '../../../core/di/modules/protection_template_controller.dart';
import '../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../core/di/sl.dart';
import '../../../core/platform/android_shell_channel.dart';
import '../../../design_system/components/app_notice.dart';
import '../../../design_system/components/app_refresh_indicator.dart';
import '../../../design_system/layout/app_breakpoints.dart';
import '../../../l10n/app_localizations.dart';
import '../../servers/controllers/server_health_controller.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/screens/settings_screen.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/controllers/subscription_controller.dart';
import '../../subscription/models/provider_refresh_summary.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../controllers/connection_controller.dart';
import '../controllers/home_selection_controller.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../controllers/quick_action_coordinator.dart';
import '../widgets/connection_status_panel.dart';
import '../widgets/connection_status_view.dart';
import '../widgets/home_app_bar.dart';
import '../widgets/home_connection_header.dart';
import '../widgets/home_protection_banner.dart';
import '../widgets/home_provider_section.dart';
import '../widgets/home_tour_overlay.dart';
import '../widgets/home_wide_row.dart';
import '../widgets/protection_pause_offer.dart';
import '../widgets/server_health_actions.dart';

/// Главный экран со сворачиваемой панелью подключения и списком серверов.
///
/// Тонкий оркестратор раскладки: узкое окно — одна колонка со сворачиваемой
/// шапкой, широкое (от [AppBreakpoints.medium]) — список слева, статус справа.
/// Логика выбора и подключения — в [HomeSelectionController].
class HomeScreen extends StatefulWidget {
  /// Создаёт главный экран приложения.
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Минимальная высота окна под закреплённую шапку: база + запас на масштаб текста.
  static const _pinnedBaseHeight = 240.0;
  static const _pinnedHeightPerTextScale = 130.0;

  final _mobileScroll = ScrollController();
  final _wideScroll = ScrollController();
  final _firstServer = FocusNode();
  final _tourServerKey = GlobalKey();
  final _tourProtocolKey = GlobalKey();
  final _fallbackListTopKey = GlobalKey();
  final _sectionKeys = <String, GlobalKey>{};
  late final AppLifecycleListener _lifecycle;
  late final HomeSelectionController _selection;
  QuickActionCoordinator? _quickActions;
  bool _hadServers = false;

  @override
  void initState() {
    super.initState();
    _selection = HomeSelectionController(
      providers: context.read<ProvidersController>(),
      servers: context.read<ServerListController>(),
      protocolPreferences: context.read<NodeProtocolPreferenceController>(),
      connection: context.read<ConnectionController>(),
    );
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (mounted) context.read<ServerHealthController?>()?.pruneExpired();
      },
    );
    // Плитка, ярлыки и виджет будят приложение быстрым действием (Android).
    if (sl.isRegistered<AndroidShellChannel>()) {
      _quickActions = QuickActionCoordinator(
        shell: sl<AndroidShellChannel>(),
        selection: _selection,
        providers: context.read<ProvidersController>(),
        confirmConnection: () => confirmAndroidVpnDisclosure(context),
      );
      unawaited(_quickActions!.start());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_quickActions?.dispose());
    _selection.dispose();
    _mobileScroll.dispose();
    _wideScroll.dispose();
    _firstServer.dispose();
    super.dispose();
  }

  void _focusFirstServer() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (_firstServer.context == null || _firstServer.enclosingScope == null) {
      return;
    }
    if (!_firstServer.canRequestFocus) return;
    final current = FocusManager.instance.primaryFocus;
    if (current != null && current is! FocusScopeNode) return;
    _firstServer.requestFocus();
  }

  Future<void> _refreshProviders(ProvidersController providers) async {
    if (!await confirmSubscriptionDataDisclosure(context) || !mounted) return;
    // Дожидаемся загрузки списка дополнительных провайдеров, иначе жест
    // в первые секунды после старта обновит только основной.
    try {
      await providers.ready;
    } catch (e) {
      // Первичная загрузка одного из провайдеров сорвалась — всё равно
      // обновляем то, что уже доступно, вместо зависшего индикатора.
      if (kDebugMode) {
        debugPrint('[HomeScreen] providers ready failed: ${e.runtimeType}');
      }
    }
    if (!mounted) return;
    final summary = await providers.refreshAll();
    if (!mounted) return;
    final checkAfterRefresh =
        context.read<SettingsController>().checkServersOnRefresh;
    if (!checkAfterRefresh) {
      _showRefreshSummary(summary);
      return;
    }
    final media = MediaQuery.of(context);
    final priority = visibleProviderKeys(
      _sectionKeys,
      [
        for (final c in providers.all)
          if (!c.isExpired && c.nodes.isNotEmpty) c.storageKey,
      ],
      media.size.height,
      topInset: media.padding.top + kToolbarHeight,
    );
    if (!summary.isEmpty && summary.failed == 0) {
      // Объединяем обновление и проверку серверов в одну пилюлю в шапке.
      unawaited(
        checkServersAndShowResult(
          context,
          priorityOwners: priority,
          reuseIfFreshWithin: ServerConstants.healthReuseWindow,
          quiet: true,
          refreshCompleted: true,
        ),
      );
      return;
    }
    // При частичном/полном сбое не перетираем предупреждение зелёной пилюлей —
    // точки на флагах всё равно тихо обновляются в фоне.
    cancelPendingHealthNotice();
    _showRefreshSummary(summary);
    unawaited(
      checkServersAndShowResult(
        context,
        priorityOwners: priority,
        reuseIfFreshWithin: ServerConstants.healthReuseWindow,
        quiet: true,
        showNotice: false,
      ),
    );
  }

  Future<void> _refreshAllSubscriptions() {
    if (!mounted) return Future<void>.value();
    return _refreshProviders(context.read<ProvidersController>());
  }

  void _showRefreshSummary(ProviderRefreshSummary summary) {
    final l10n = AppLocalizations.of(context)!;
    final notice = switch (summary) {
      ProviderRefreshSummary(isEmpty: true) => AppNoticeData(
          message: l10n.providersRefreshEmpty,
          detail: l10n.providersRefreshEmptyHint,
          tone: AppNoticeTone.info,
          icon: Icons.refresh_rounded,
        ),
      ProviderRefreshSummary(failed: 0) => AppNoticeData(
          message: l10n.providersRefreshDone,
        ),
      ProviderRefreshSummary(updated: 0) => AppNoticeData(
          message: l10n.providersRefreshFailed,
          detail: l10n.providersRefreshFailedHint,
          tone: AppNoticeTone.warning,
        ),
      _ => AppNoticeData(
          message: l10n.providersRefreshPartial(
            summary.updated,
            summary.total,
          ),
          tone: AppNoticeTone.warning,
        ),
    };
    AppNoticeHost.show(context, notice);
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Состав провайдеров меняется редко — берём кэшированный список по
    // идентичности, а не слушаем все уведомления провайдеров целиком.
    final controllers =
        context.select<ProvidersController, List<SubscriptionController>>(
      (providers) => providers.all,
    );
    final hasServers = context.select<ProvidersController, bool>(
      (providers) => providers.all.any(
        (c) => !c.isExpired && c.nodes.isNotEmpty,
      ),
    );
    final firstServerProviderIndex = context.select<ProvidersController, int>(
      (providers) => providers.all.indexWhere(
        (c) => !c.isExpired && c.nodes.isNotEmpty,
      ),
    );
    final hasMultiProtocol = context.select<ProvidersController, bool>(
      (providers) {
        if (firstServerProviderIndex < 0 ||
            firstServerProviderIndex >= providers.all.length) {
          return false;
        }
        return providers.all[firstServerProviderIndex].nodes.any(
          (node) => node.channels.length >= 2,
        );
      },
    );
    final isLoading = context.select<ProvidersController, bool>(
      (providers) => providers.isLoading,
    );
    final primaryRestoreFailed = context.select<ProvidersController, bool>(
      (providers) => providers.primary.restoreFailed,
    );
    if (hasServers && !_hadServers) {
      _hadServers = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusFirstServer());
    } else if (!hasServers) {
      _hadServers = false;
    }
    final activeKeys = {for (final c in controllers) c.storageKey};
    _sectionKeys.removeWhere((key, _) => !activeKeys.contains(key));
    for (final c in controllers) {
      _sectionKeys.putIfAbsent(c.storageKey, GlobalKey.new);
    }
    final errorCode = ConnectionStatusView.watchEffectiveError(context);
    final hasError = errorCode != null;
    final hasFixCoordinator = context.select(
      (ConnectionFixCoordinator? coordinator) => coordinator != null,
    );
    final hasHealthCheck = context.select(
      (ServerHealthController? controller) => controller != null,
    );
    final canRetry = context.select<ConnectionController, bool>(
      (c) => c.canRetryLastConnection,
    );
    final canFix = context.select<ConnectionController, bool>(
      (c) => c.canStartConnectionFix,
    );
    final mismatch = context.select(
      (StrictIsolationCoordinator? strict) => strict?.ipMismatch,
    );
    final hasIpMismatch = mismatch != null;
    final headerError = resolveHeaderErrorInfo(
      l10n,
      errorCode: errorCode,
      mismatch: mismatch,
      canRetry: canRetry,
      canFix: hasFixCoordinator && canFix,
      canCheckServers: hasHealthCheck && hasServers,
    );
    final errorOffer = headerError.offer;
    final errorMessage = headerError.message;
    final onAdd =
        primaryRestoreFailed ? null : () => addSubscriptionFlow(context);

    final keyboardInset =
        hasServers ? 0.0 : MediaQuery.viewInsetsOf(context).bottom;
    final lists = [
      for (var i = 0; i < controllers.length; i++)
        HomeProviderSection(
          index: i,
          selection: _selection,
          firstServerFocus: _firstServer,
          sectionAnchor: _sectionKeys[controllers[i].storageKey]!,
          firstServerAnchorKey:
              i == firstServerProviderIndex ? _tourServerKey : null,
          firstProtocolAnchorKey:
              i == firstServerProviderIndex ? _tourProtocolKey : null,
        ),
      if (keyboardInset > 0)
        SliverToBoxAdapter(child: SizedBox(height: keyboardInset)),
    ];

    final listTopAnchorKey = firstServerProviderIndex >= 0 &&
            firstServerProviderIndex < controllers.length
        ? _sectionKeys[controllers[firstServerProviderIndex].storageKey]!
        : _fallbackListTopKey;

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.f5): _RefreshHomeIntent(),
        SingleActivator(LogicalKeyboardKey.keyR, control: true):
            _RefreshHomeIntent(),
        SingleActivator(LogicalKeyboardKey.keyR, meta: true):
            _RefreshHomeIntent(),
        SingleActivator(LogicalKeyboardKey.comma, control: true):
            _OpenSettingsIntent(),
        SingleActivator(LogicalKeyboardKey.comma, meta: true):
            _OpenSettingsIntent(),
        SingleActivator(LogicalKeyboardKey.settings): _OpenSettingsIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _RefreshHomeIntent: CallbackAction<_RefreshHomeIntent>(
            onInvoke: (_) {
              if (ModalRoute.of(context)?.isCurrent != true) return null;
              unawaited(_refreshProviders(context.read<ProvidersController>()));
              return null;
            },
          ),
          _OpenSettingsIntent: CallbackAction<_OpenSettingsIntent>(
            onInvoke: (_) {
              if (ModalRoute.of(context)?.isCurrent != true) return null;
              _openSettings();
              return null;
            },
          ),
        },
        child: HomeTourOverlay(
          hasServers: hasServers,
          hasMultiProtocol: hasMultiProtocol,
          serverAnchorKey: _tourServerKey,
          protocolAnchorKey: _tourProtocolKey,
          listTopAnchorKey: listTopAnchorKey,
          scrollControllers: [_mobileScroll, _wideScroll],
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            appBar: HomeAppBar(
              onAddSubscription: isLoading ? null : onAdd,
            ),
            body: FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final insets = MediaQuery.viewPaddingOf(context);
                    final wide = constraints.maxWidth - insets.horizontal >
                        AppBreakpoints.medium;
                    final hasTemplates = context.select(
                      (ProtectionTemplateController? c) => c != null,
                    );
                    final activeTemplate = context.select(
                      (ProtectionTemplateController? c) => c?.active,
                    );
                    final header = HomeHeaderGeometry.of(
                      context,
                      showsError: hasError || hasIpMismatch,
                      showsFix: errorOffer.fix,
                      showsTemplates: hasTemplates,
                      errorOffer: errorOffer,
                      errorMessage: errorMessage,
                      width: constraints.maxWidth,
                    );
                    final textScale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final pinned = !wide &&
                        constraints.maxHeight >=
                            _pinnedBaseHeight +
                                _pinnedHeightPerTextScale * textScale;

                    const panel = ConnectionStatusPanel();
                    const compact = CompactStatusBar();

                    if (wide) {
                      return HomeWideRow(
                        left: FocusTraversalGroup(
                          policy: ReadingOrderTraversalPolicy(),
                          child: AppRefreshIndicator(
                            onRefresh: _refreshAllSubscriptions,
                            child: CustomScrollView(
                              key: const PageStorageKey('wide-servers'),
                              controller: _wideScroll,
                              slivers: lists,
                            ),
                          ),
                        ),
                        middle: const VerticalDivider(width: 1),
                        right: FocusTraversalGroup(
                          policy: ReadingOrderTraversalPolicy(),
                          child: const SingleChildScrollView(
                            primary: false,
                            child: Column(
                              children: [
                                panel,
                                HomeProtectionBanner(
                                  showGenericKillSwitch: false,
                                  showProtectionPauses: false,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return AppRefreshIndicator(
                      onRefresh: _refreshAllSubscriptions,
                      child: CustomScrollView(
                        key: const PageStorageKey('mobile-home'),
                        controller: _mobileScroll,
                        slivers: [
                          if (pinned)
                            HomeConnectionHeader(
                              geometry: header,
                              expanded: panel,
                              compact: compact,
                              showsTemplates: hasTemplates,
                              activeTemplate: activeTemplate,
                            )
                          else
                            const SliverToBoxAdapter(child: panel),
                          const SliverToBoxAdapter(
                            child: HomeProtectionBanner(
                              showGenericKillSwitch: false,
                              showProtectionPauses: false,
                            ),
                          ),
                          ...lists,
                          // Даже единственный сервер должен докручиваться до свёрнутой шапки.
                          if (pinned)
                            SliverLayoutBuilder(
                              builder: (context, constraints) =>
                                  SliverToBoxAdapter(
                                child: SizedBox(
                                  height: (constraints.viewportMainAxisExtent +
                                          header.collapseExtent -
                                          constraints.precedingScrollExtent)
                                      .clamp(
                                    0.0,
                                    constraints.viewportMainAxisExtent,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RefreshHomeIntent extends Intent {
  const _RefreshHomeIntent();
}

class _OpenSettingsIntent extends Intent {
  const _OpenSettingsIntent();
}
