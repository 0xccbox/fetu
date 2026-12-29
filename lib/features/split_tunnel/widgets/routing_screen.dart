import 'dart:async';

import 'package:fetu/core/constants/split_tunnel_constants.dart';
import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/desktop_apps_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/models/protection_template.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../settings/controllers/settings_controller.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/app_picker_controller.dart';
import '../controllers/desktop_app_picker_controller.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import 'app_rules_section.dart';
import 'desktop_app_rules_section.dart';
import 'provider_suggestion_banner.dart';
import 'regional_direct_card.dart';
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

/// Единый экран маршрутизации: режим, исключения (приложения, сайты, списки),
/// готовые геобазы и профили провайдеров.
class RoutingScreen extends StatefulWidget {
  /// Создаёт экран; [showAppsOverride] подменяет проверку Android в тестах.
  const RoutingScreen({
    super.key,
    this.showAppsOverride,
    @visibleForTesting this.capabilities,
  });

  /// Тестовое переопределение видимости вкладки приложений.
  final bool? showAppsOverride;

  /// Тестовое переопределение платформенных возможностей.
  @visibleForTesting
  final PlatformCapabilities? capabilities;

  @override
  State<RoutingScreen> createState() => _RoutingScreenState();
}

class _RoutingScreenState extends State<RoutingScreen> {
  RoutingTab? _tab;
  int _tabDirection = 1;
  DesktopAppPickerController? _desktopPicker;
  AppPickerController? _appPicker;

  @override
  void dispose() {
    _desktopPicker?.dispose();
    _appPicker?.dispose();
    super.dispose();
  }

  PlatformCapabilities get _capabilities =>
      widget.capabilities ?? PlatformCapabilities.current();

  bool get _showApps =>
      widget.showAppsOverride ?? _capabilities.supportsAppRouting;

  bool get _useDesktopApps =>
      widget.showAppsOverride == null && _capabilities.supportsDesktopApps;

  List<RoutingTab> get _tabs => [
        if (_showApps) RoutingTab.apps,
        RoutingTab.sites,
        RoutingTab.lists,
      ];

  Future<void> _selectRoutingMode(
    BuildContext context,
    SplitTunnelController controller,
    RoutingMode mode, {
    required bool strict,
  }) async {
    if (strict && mode == RoutingMode.global) return;
    if (strict && mode != RoutingMode.global) {
      if (sl.isRegistered<ProtectionTemplateController>()) {
        final template = mode == RoutingMode.selective
            ? ProtectionTemplate.selective
            : ProtectionTemplate.smart;
        final res = await sl<ProtectionTemplateController>().select(template);
        if (context.mounted && res.partial) {
          final l10n = AppLocalizations.of(context)!;
          AppNoticeHost.show(
            context,
            AppNoticeData(
              message: l10n.templatePartialHint,
              tone: AppNoticeTone.warning,
            ),
          );
        }
        return;
      }
      await applyRoutingModeChange(context, controller, mode);
      if (context.mounted &&
          controller.mode == mode &&
          controller.errorCode == null) {
        SettingsController? settings;
        try {
          settings = context.read<SettingsController>();
        } catch (_) {
          // Контроллер настроек недоступен в изолированном тесте.
        }
        await settings?.setStrictIsolationEnabled(false);
      }
      return;
    }
    await applyRoutingModeChange(context, controller, mode);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = context.watch<SplitTunnelController>();
    var strict = false;
    try {
      strict = context.select<SettingsController, bool>(
        (s) => s.strictIsolationEnabled,
      );
    } catch (_) {
      // Контроллер настроек недоступен в изолированном тесте.
    }
    // Технические имена пакетов скрыты по умолчанию для простоты экрана;
    // если у приложения нет названия, строка покажет ID пакета сама.
    const showPackageIds = false;
    final tabs = _tabs;
    final tab = tabs.contains(_tab) ? _tab! : tabs.first;

    final counts = {
      RoutingTab.apps: controller.appRules.length,
      RoutingTab.sites: controller.siteRules.length,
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
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                          if (controller.droppedInlineRules > 0)
                            RoutingErrorBanner(
                              message: l10n.routingInlineLimitOverflow(
                                controller.droppedInlineRules,
                                SplitTunnelConstants.maxInlineRules,
                              ),
                              isNotice: true,
                            ),
                          if (controller.skippedRulesOnLoad > 0)
                            RoutingErrorBanner(
                              message: l10n.routingRulesSkippedOnLoad(
                                controller.skippedRulesOnLoad,
                              ),
                              isNotice: true,
                            ),
                          if (controller.pendingProviderSuggestion
                              case final suggestion?)
                            ProviderSuggestionBanner(
                              suggestion: suggestion,
                              onApply: () => unawaited(
                                applyRoutingChange(
                                  context,
                                  controller,
                                  controller.applyPendingSuggestion,
                                ),
                              ),
                              onDismiss: controller.dismissPendingSuggestion,
                            ),
                          RoutingSectionHeader(l10n.routingSectionMode),
                          RoutingModeSelector(
                            selected:
                                strict ? RoutingMode.global : controller.mode,
                            lockedToGlobal: false,
                            onSelected: (mode) => _selectRoutingMode(
                              context,
                              controller,
                              mode,
                              strict: strict,
                            ),
                          ),
                          if (controller.isVpnActive && !strict)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                              child: Text(
                                l10n.routingModeRefreshHint,
                                style: AppTypography.bodySmall.copyWith(
                                  color: context.palette.textSecondary,
                                ),
                              ),
                            ),
                          if (!strict && controller.mode == RoutingMode.smart)
                            RegionalDirectCard(
                              controller: controller,
                              strictIsolation: strict,
                            ),
                          RoutingTabBar(
                            tabs: tabs,
                            selected: tab,
                            counts: counts,
                            onSelected: (next) {
                              if (next == tab) return;
                              setState(() {
                                _tabDirection =
                                    tabs.indexOf(next) >= tabs.indexOf(tab)
                                        ? 1
                                        : -1;
                                _tab = next;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    switch (tab) {
                      RoutingTab.apps => _SliverTabReveal(
                          key: ValueKey<RoutingTab>(tab),
                          child: _useDesktopApps
                              ? DesktopAppRulesSection(
                                  pickerController: _desktopPicker ??=
                                      DesktopAppPickerController(
                                    channel: DesktopAppsChannel(),
                                  ),
                                  strictIsolation: strict,
                                )
                              : AppRulesSection(
                                  pickerController: _appPicker ??=
                                      AppPickerController(
                                    shell:
                                        sl.isRegistered<AndroidShellChannel>()
                                            ? sl<AndroidShellChannel>()
                                            : null,
                                  ),
                                  strictIsolation: strict,
                                  showPackageIds: showPackageIds,
                                ),
                        ),
                      RoutingTab.sites => SliverToBoxAdapter(
                          child: _TabContentReveal(
                            key: ValueKey<RoutingTab>(tab),
                            direction: _tabDirection,
                            child: RoutingSitesTab(strictIsolation: strict),
                          ),
                        ),
                      RoutingTab.lists => SliverToBoxAdapter(
                          child: _TabContentReveal(
                            key: ValueKey<RoutingTab>(tab),
                            direction: _tabDirection,
                            child: RoutingListsTab(strictIsolation: strict),
                          ),
                        ),
                    },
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

/// Мягкое появление содержимого вкладки: проявление и лёгкий сдвиг в сторону
/// выбранной вкладки. Новый ключ на каждую вкладку запускает анимацию один раз.
class _TabContentReveal extends StatefulWidget {
  const _TabContentReveal({
    super.key,
    required this.direction,
    required this.child,
  });

  final int direction;
  final Widget child;

  @override
  State<_TabContentReveal> createState() => _TabContentRevealState();
}

class _TabContentRevealState extends State<_TabContentReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slide =
        _controller.drive(CurveTween(curve: AppMotion.standardCurve)).drive(
              Tween<Offset>(
                begin: Offset(0.035 * widget.direction, 0.012),
                end: Offset.zero,
              ),
            );
    return FadeTransition(
      opacity: _controller.drive(
        CurveTween(curve: AppMotion.enterCurve),
      ),
      child: SlideTransition(position: slide, child: widget.child),
    );
  }
}

/// Вариант для sliver-вкладки «Приложения»: мягкое проявление без сдвига.
class _SliverTabReveal extends StatefulWidget {
  const _SliverTabReveal({super.key, required this.child});

  final Widget child;

  @override
  State<_SliverTabReveal> createState() => _SliverTabRevealState();
}

class _SliverTabRevealState extends State<_SliverTabReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverFadeTransition(
      opacity: _controller.drive(
        CurveTween(curve: AppMotion.enterCurve),
      ),
      sliver: widget.child,
    );
  }
}
