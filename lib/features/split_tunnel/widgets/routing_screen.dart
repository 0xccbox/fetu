import 'dart:io' show Platform;

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../../settings/widgets/settings_card.dart';
import '../controllers/split_tunnel_controller.dart';
import 'app_rules_section.dart';
import 'routing_feedback.dart';
import 'routing_lists_tab.dart';
import 'routing_mode_selector.dart';
import 'routing_section_parts.dart';
import 'routing_sites_tab.dart';
import 'routing_tab_bar.dart';

/// Открывает экран маршрутизации поверх текущего.
Future<void> openRoutingScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const RoutingScreen()),
    );

/// Единый экран маршрутизации: режим, исключения (приложения, сайты, списки)
/// и обход домашней сети.
///
/// Всё, что раньше жило в трёх местах (мини-окно режимов, шторка списков и
/// шторка приложений), собрано здесь. Тексты подсказок подстраиваются под
/// режим: в «Только выбранное» отмечается то, что пойдёт через VPN, в
/// остальных — то, что пойдёт мимо него.
class RoutingScreen extends StatefulWidget {
  /// Создаёт экран; [showAppsOverride] подменяет проверку Android в тестах.
  const RoutingScreen({super.key, this.showAppsOverride});

  /// Тестовое переопределение видимости вкладки приложений.
  final bool? showAppsOverride;

  @override
  State<RoutingScreen> createState() => _RoutingScreenState();
}

class _RoutingScreenState extends State<RoutingScreen> {
  RoutingTab? _tab;

  bool get _showApps =>
      widget.showAppsOverride ?? (!kIsWeb && Platform.isAndroid);

  List<RoutingTab> get _tabs => [
        if (_showApps) RoutingTab.apps,
        RoutingTab.sites,
        RoutingTab.lists,
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = context.watch<SplitTunnelController>();
    final tabs = _tabs;
    final tab = tabs.contains(_tab) ? _tab! : tabs.first;

    final counts = {
      RoutingTab.apps: controller.appRules.length,
      RoutingTab.sites: controller.userRules.length,
    };

    return RouteEscapeScope(
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            l10n.settingsSplitTitle,
            style: AppTypography.h3.copyWith(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: SafeArea(
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: CustomScrollView(
              slivers: [
                AdaptiveSliverBody(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (controller.errorCode case final code?)
                            RoutingErrorBanner(
                              message:
                                  UxTerminologyTranslator.splitTunnelErrorLabel(
                                l10n,
                                code,
                              ),
                              isNotice: code.isNotice,
                            ),
                          const _StrictIsolationNote(),
                          RoutingSectionHeader(l10n.routingSectionMode),
                          RoutingModeSelector(
                            selected: controller.mode,
                            onSelected: (mode) => applyRoutingChange(
                              context,
                              controller,
                              () => controller.setRoutingMode(mode),
                            ),
                          ),
                          RoutingTabBar(
                            tabs: tabs,
                            selected: tab,
                            counts: counts,
                            onSelected: (next) => setState(() => _tab = next),
                          ),
                        ],
                      ),
                    ),
                    switch (tab) {
                      RoutingTab.apps => const AppRulesSection(),
                      RoutingTab.sites =>
                        const SliverToBoxAdapter(child: RoutingSitesTab()),
                      RoutingTab.lists =>
                        const SliverToBoxAdapter(child: RoutingListsTab()),
                    },
                    SliverToBoxAdapter(
                      child: SettingsCard(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: PopoverTile.toggle(
                            icon: Icons.router_outlined,
                            title: l10n.routingBypassLanTitle,
                            hint: l10n.routingBypassLanDesc,
                            value: controller.bypassLocalNetwork,
                            onChanged: (v) => applyRoutingChange(
                              context,
                              controller,
                              () => controller.setBypassLocalNetwork(v),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Пояснение: при включённой строгой изоляции режим всегда «Всё через VPN».
class _StrictIsolationNote extends StatelessWidget {
  const _StrictIsolationNote();

  @override
  Widget build(BuildContext context) {
    var strict = false;
    try {
      strict = context.select<SettingsController, bool>(
        (s) => s.strictIsolationEnabled,
      );
    } catch (_) {
      // Контроллер настроек недоступен (например, в изолированном тесте).
    }
    if (!strict) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(child: RoutingHint(l10n.routingStrictNote)),
        ],
      ),
    );
  }
}
