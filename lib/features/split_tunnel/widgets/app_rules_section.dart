import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/sl.dart';
import '../../../../core/platform/android_shell_channel.dart';
import '../controllers/app_picker_controller.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import '../models/split_rule.dart';
import '../services/smart_search_matcher.dart';
import 'app_picker_tile.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';

/// Вкладка «Приложения» (Android): чистый поиск, раздельные обычные и системные
/// компоненты, плюс секция «Настроенные» наверху без лишних рамок.
class AppRulesSection extends StatefulWidget {
  /// Создаёт секцию; [pickerController] подменяется только в тестах.
  const AppRulesSection({
    super.key,
    this.pickerController,
    this.strictIsolation,
    this.showPackageIds,
  });

  /// Опциональный контроллер загрузки приложений (для тестов).
  final AppPickerController? pickerController;

  /// Активна ли строгая изоляция (приложения недоступны для редактирования).
  final bool? strictIsolation;

  /// Показывать ли технические ID пакетов (если null, определяется на строке).
  final bool? showPackageIds;

  @override
  State<AppRulesSection> createState() => _AppRulesSectionState();
}

class _AppRulesSectionState extends State<AppRulesSection> {
  late final AppPickerController _picker;
  late final bool _ownsPicker;
  final TextEditingController _searchController = TextEditingController();
  AndroidShellChannel? _shell;
  bool _warmedSystemMeta = false;

  @override
  void initState() {
    super.initState();
    _ownsPicker = widget.pickerController == null;
    _shell = sl.isRegistered<AndroidShellChannel>()
        ? sl<AndroidShellChannel>()
        : null;
    if (widget.pickerController != null) {
      _picker = widget.pickerController!;
    } else {
      _picker = AppPickerController(shell: _shell);
    }
    unawaited(_initialLoad());
  }

  Future<void> _initialLoad() async {
    if (!_picker.hasLoaded && !_picker.isLoading) {
      await _picker.load();
    }
    if (!mounted || _warmedSystemMeta || _shell == null) return;
    final split = context.read<SplitTunnelController>();
    final hasUnknown = split.appRules.any(
      (rule) => SplitRule.splitPattern(rule.pattern)
          .any((pkg) => _picker.appInfoFor(pkg) == null),
    );
    if (!hasUnknown) return;
    _warmedSystemMeta = true;
    try {
      final all = await _shell!.getInstalledApps(includeSystem: true);
      if (mounted) _picker.mergeKnownApps(all);
    } on Object {
      // Игнорируем ошибку подгрузки метаданных системных приложений.
    }
  }

  @override
  void dispose() {
    if (_ownsPicker) _picker.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _setAction(
    SplitTunnelController split,
    String packageName,
    RuleAction? action, {
    String? exitServerId,
  }) async {
    final ok = await split.setAppRule(
      packageName,
      action,
      exitServerId: exitServerId,
    );
    if (!mounted || ok) return;
    showRoutingErrorIfAny(context, split);
  }

  /// Разделяет список на настроенные приложения (всегда сверху) и каталог
  /// текущей вкладки («Обычные» либо «Системные»).
  ({
    List<InstalledAppInfo> configured,
    List<InstalledAppInfo> catalog,
  }) _partitionApps(SplitTunnelController split) {
    final prepared = SmartSearchMatcher.prepare(_picker.searchQuery);
    final configured = <InstalledAppInfo>[];
    final configuredPackages = <String>{};

    for (final rule in split.appRules) {
      for (final pkg in SplitRule.splitPattern(rule.pattern)) {
        if (!configuredPackages.add(pkg)) continue;
        final known = _picker.appInfoFor(pkg) ??
            InstalledAppInfo(packageName: pkg, label: pkg, isSystem: false);
        if (known.isSystem != _picker.includeSystem) continue;
        if (!prepared.isEmpty &&
            AppPickerController.scoreAppMatch(known, prepared) <= 0) {
          continue;
        }
        configured.add(known);
      }
    }

    final catalog = [
      for (final app in _picker.filteredApps)
        if (!configuredPackages.contains(app.packageName)) app,
    ];
    return (configured: configured, catalog: catalog);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final split = context.watch<SplitTunnelController>();
    final theme = Theme.of(context);
    final strict = widget.strictIsolation ?? false;
    final effectiveMode = strict ? RoutingMode.global : split.mode;
    final onlySelected = effectiveMode == RoutingMode.selective;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Opacity(
            opacity: strict ? 0.50 : 1.0,
            child: ExcludeFocus(
              excluding: strict,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RoutingHint(
                    onlySelected
                        ? l10n.routingAppsHintOnly
                        : l10n.routingAppsHintExcept,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: ListenableBuilder(
                      listenable: _picker,
                      builder: (context, _) => _SearchAndSystemRow(
                        controller: _searchController,
                        hintText: l10n.appsPickerSearchHint,
                        systemLabel: l10n.appsPickerShowSystem,
                        includeSystem: _picker.includeSystem,
                        enabled: !strict,
                        onQueryChanged: _picker.setSearchQuery,
                        onToggleSystem: () => unawaited(
                          _picker.setIncludeSystem(!_picker.includeSystem),
                        ),
                        fillColor: theme.colorScheme.onSurface.withValues(
                          alpha: 0.05,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: _picker,
          builder: (context, _) {
            if (_picker.isLoading) {
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        l10n.appsPickerLoading,
                        style: AppTypography.caption.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final parts = _partitionApps(split);
            if (parts.configured.isEmpty && parts.catalog.isEmpty) {
              return SliverToBoxAdapter(
                child: RoutingEmptyHint(
                  message: _picker.includeSystem && _picker.searchQuery.isEmpty
                      ? l10n.routingAppsSystemEmpty
                      : l10n.appsPickerEmpty,
                ),
              );
            }

            final rows = <Widget>[
              if (parts.configured.isNotEmpty) ...[
                RoutingSectionHeader(l10n.routingAppsConfiguredSection),
                for (final app in parts.configured)
                  _buildTile(app, split, effectiveMode, strict),
              ],
              if (parts.catalog.isNotEmpty) ...[
                if (_picker.includeSystem || parts.configured.isNotEmpty)
                  RoutingSectionHeader(
                    _picker.includeSystem
                        ? l10n.routingAppsSystemSection
                        : l10n.routingAppsCatalogSection,
                  ),
                for (final app in parts.catalog)
                  _buildTile(app, split, effectiveMode, strict),
              ],
            ];

            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (_, index) => AppStaggeredReveal(
                  index: index,
                  offset: const Offset(0, 0.05),
                  child: rows[index],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTile(
    InstalledAppInfo app,
    SplitTunnelController split,
    RoutingMode effectiveMode,
    bool strict,
  ) {
    final rule = split.independentAppRuleFor(app.packageName);
    final exitId = rule?.exitServerId;
    final option = split.exitServerOption(exitId);
    final exitLabel = rule?.action == RuleAction.server ? option?.name : null;
    return AppPickerTile(
      key: ValueKey<String>(app.packageName),
      app: app,
      action: split.actionForApp(app.packageName),
      exitServerId: exitId,
      exitLabel: exitLabel,
      availableServers: split.exitServerOptions,
      routingMode: effectiveMode,
      strictIsolation: strict,
      loadIcon: _picker.iconFor,
      enabled: !strict,
      showPackageId: widget.showPackageIds,
      onSelected: (action, {String? exitServerId}) => unawaited(
        _setAction(
          split,
          app.packageName,
          action,
          exitServerId: exitServerId,
        ),
      ),
    );
  }
}

class _SearchAndSystemRow extends StatelessWidget {
  const _SearchAndSystemRow({
    required this.controller,
    required this.hintText,
    required this.systemLabel,
    required this.includeSystem,
    required this.enabled,
    required this.onQueryChanged,
    required this.onToggleSystem,
    required this.fillColor,
  });

  final TextEditingController controller;
  final String hintText;
  final String systemLabel;
  final bool includeSystem;
  final bool enabled;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onToggleSystem;
  final Color fillColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final stackControls = MediaQuery.textScalerOf(context).scale(14) > 19;

    final field = DpadSingleLineFieldScope(
      controller: controller,
      child: TextField(
        controller: controller,
        enabled: enabled,
        onChanged: onQueryChanged,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          isDense: true,
          filled: true,
          fillColor: fillColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );

    final systemButton = FocusHighlightBox(
      borderRadius: BorderRadius.circular(14),
      child: Semantics(
        button: true,
        toggled: includeSystem,
        enabled: enabled,
        label: systemLabel,
        excludeSemantics: true,
        onTap: enabled ? onToggleSystem : null,
        child: Material(
          color: includeSystem ? brand.withValues(alpha: 0.14) : fillColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: includeSystem
                  ? brand.withValues(alpha: 0.32)
                  : AppColors.transparent,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onToggleSystem : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.settings_applications_outlined,
                      size: 18,
                      color: includeSystem
                          ? brand
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        systemLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSmall.copyWith(
                          color: includeSystem
                              ? brand
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (stackControls) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: systemButton,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: 8),
        systemButton,
      ],
    );
  }
}
