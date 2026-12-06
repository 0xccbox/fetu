import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/di/sl.dart';
import '../../../core/platform/android_shell_channel.dart';

import '../../../design_system/layout/app_breakpoints.dart';
import '../../servers/controllers/server_list_controller.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/widgets/subscription_actions.dart';
import '../controllers/connection_controller.dart';
import '../controllers/home_selection_controller.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../controllers/quick_action_coordinator.dart';
import '../widgets/connection_status_panel.dart';
import '../widgets/home_app_bar.dart';
import '../widgets/home_connection_header.dart';
import '../widgets/home_protection_banner.dart';
import '../widgets/home_provider_section.dart';
import '../widgets/home_wide_row.dart';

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
  final _sectionKeys = <String, GlobalKey>{};
  late final HomeSelectionController _selection;
  QuickActionCoordinator? _quickActions;

  @override
  void initState() {
    super.initState();
    _selection = HomeSelectionController(
      providers: context.read<ProvidersController>(),
      servers: context.read<ServerListController>(),
      protocolPreferences: context.read<NodeProtocolPreferenceController>(),
      connection: context.read<ConnectionController>(),
    );
    // Плитка, ярлыки и виджет будят приложение быстрым действием (Android).
    if (sl.isRegistered<AndroidShellChannel>()) {
      _quickActions = QuickActionCoordinator(
        shell: sl<AndroidShellChannel>(),
        selection: _selection,
        providers: context.read<ProvidersController>(),
      );
      unawaited(_quickActions!.start());
    }
  }

  @override
  void dispose() {
    unawaited(_quickActions?.dispose());
    _selection.dispose();
    _mobileScroll.dispose();
    _wideScroll.dispose();
    _firstServer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final providers = context.watch<ProvidersController>();
    final controllers = providers.all;
    final hasServers =
        controllers.any((c) => !c.isExpired && c.nodes.isNotEmpty);
    final activeKeys = {for (final c in controllers) c.storageKey};
    _sectionKeys.removeWhere((key, _) => !activeKeys.contains(key));
    for (final c in controllers) {
      _sectionKeys.putIfAbsent(c.storageKey, GlobalKey.new);
    }
    final (isActive, hasError) = context.select(
      (ConnectionController c) => (c.state.isActive, c.errorCode != null),
    );
    final onAdd = providers.primary.restoreFailed
        ? null
        : () => addSubscriptionFlow(context);

    final keyboardInset =
        hasServers ? 0.0 : MediaQuery.viewInsetsOf(context).bottom;
    final lists = [
      for (var i = 0; i < controllers.length; i++)
        HomeProviderSection(
          index: i,
          selection: _selection,
          firstServerFocus: _firstServer,
          sectionAnchor: _sectionKeys[controllers[i].storageKey]!,
        ),
      if (keyboardInset > 0)
        SliverToBoxAdapter(child: SizedBox(height: keyboardInset)),
    ];

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: HomeAppBar(onAddSubscription: providers.isLoading ? null : onAdd),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final insets = MediaQuery.viewPaddingOf(context);
            final wide = constraints.maxWidth - insets.horizontal >
                AppBreakpoints.medium;
            final header = HomeHeaderGeometry.of(
              context,
              showsError: hasError,
              showsStats: isActive,
            );
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final pinned = !wide &&
                constraints.maxHeight >=
                    _pinnedBaseHeight + _pinnedHeightPerTextScale * textScale;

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
                  child: Column(
                    children: [
                      panel,
                      HomeProtectionBanner(),
                    ],
                  ),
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
                const SliverToBoxAdapter(child: HomeProtectionBanner()),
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
