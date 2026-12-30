import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/platform/desktop_apps_channel.dart';
import '../controllers/desktop_app_picker_controller.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/desktop_app_entry.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import '../services/smart_search_matcher.dart';
import 'desktop_app_tile.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'steam_direct_preset_card.dart';

/// Вкладка «Приложения» на Windows/Linux: установленные программы с иконками,
/// поиск по названию и алиасам, «Настроенные» сверху и переключатель
/// «Запущенные» для редких программ вне списка установленных.
class DesktopAppRulesSection extends StatefulWidget {
  /// Создаёт секцию; [pickerController] подменяется только в тестах.
  const DesktopAppRulesSection({
    super.key,
    this.pickerController,
    this.strictIsolation,
  });

  /// Опциональный контроллер списка программ (для тестов).
  final DesktopAppPickerController? pickerController;

  /// Активна ли строгая изоляция (прямые правила недоступны).
  final bool? strictIsolation;

  @override
  State<DesktopAppRulesSection> createState() => _DesktopAppRulesSectionState();
}

class _DesktopAppRulesSectionState extends State<DesktopAppRulesSection> {
  late final DesktopAppPickerController _picker;
  late final bool _ownsPicker;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ownsPicker = widget.pickerController == null;
    _picker = widget.pickerController ??
        DesktopAppPickerController(channel: DesktopAppsChannel());
    if (_ownsPicker || !_picker.hasLoaded) {
      unawaited(_picker.load());
    }
  }

  @override
  void dispose() {
    if (_ownsPicker) _picker.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _apply(
    DesktopAppEntry entry,
    RuleAction? action,
    bool includeFolder,
    SplitRule? existing, {
    String? exitServerId,
  }) async {
    final split = context.read<SplitTunnelController>();
    final String? pathRegex;
    if (action == null) {
      pathRegex = null;
    } else if (!includeFolder) {
      pathRegex = '';
    } else {
      pathRegex = entry.pathRegex ?? existing?.pathRegex ?? '';
    }
    final ok = await split.setDesktopAppRule(
      processNames: entry.processNames,
      action: action,
      pathRegex: pathRegex,
      exitServerId: exitServerId,
    );
    if (!mounted || ok) return;
    showRoutingErrorIfAny(context, split);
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
                        ? l10n.desktopAppsHintOnly
                        : l10n.desktopAppsHintExcept,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: ListenableBuilder(
                      listenable: _picker,
                      builder: (context, _) => _DesktopSearchRow(
                        controller: _searchController,
                        hintText: l10n.desktopAppsSearchHint,
                        runningLabel: l10n.desktopAppsShowRunning,
                        showRunning: _picker.showRunning,
                        enabled: !strict,
                        onQueryChanged: _picker.setSearchQuery,
                        onToggleRunning: () => _picker.setShowRunning(
                          !_picker.showRunning,
                        ),
                        fillColor: theme.colorScheme.onSurface.withValues(
                          alpha: 0.05,
                        ),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: _picker,
                    builder: (context, _) {
                      if (_picker.searchQuery.trim().isNotEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: SteamDirectPresetCard(
                          picker: _picker,
                          routingMode: effectiveMode,
                          strictIsolation: strict,
                        ),
                      );
                    },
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
                        l10n.desktopAppsLoading,
                        style: AppTypography.caption.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final parts = _partition(split);
            if (parts.configured.isEmpty &&
                parts.catalog.isEmpty &&
                !_picker.showRunning) {
              return SliverToBoxAdapter(
                child: RoutingEmptyHint(message: l10n.desktopAppsEmpty),
              );
            }
            if (parts.configured.isEmpty &&
                parts.catalog.isEmpty &&
                _picker.showRunning) {
              return SliverToBoxAdapter(
                child: RoutingEmptyHint(message: l10n.desktopAppsEmptyRunning),
              );
            }

            final rows = <Widget>[
              if (parts.configured.isNotEmpty) ...[
                RoutingSectionHeader(l10n.routingAppsConfiguredSection),
                for (final row in parts.configured)
                  DesktopAppTile(
                    key: ValueKey<String>('rule:${row.rule.id}'),
                    entry: row.entry,
                    action: row.rule.action,
                    exitServerId: row.rule.exitServerId,
                    exitLabel:
                        split.exitServerOption(row.rule.exitServerId)?.name,
                    availableServers: split.exitServerOptions,
                    includeFolder: row.rule.pathRegex?.isNotEmpty == true,
                    routingMode: effectiveMode,
                    strictIsolation: strict,
                    enabled: !strict,
                    loadIcon: _picker.iconFor,
                    onSelected: (action, includeFolder, {exitServerId}) =>
                        unawaited(
                      _apply(
                        row.entry,
                        action,
                        includeFolder,
                        row.rule,
                        exitServerId: exitServerId,
                      ),
                    ),
                  ),
              ],
              if (parts.catalog.isNotEmpty) ...[
                RoutingSectionHeader(
                  _picker.showRunning
                      ? l10n.desktopAppsRunningSection
                      : l10n.desktopAppsCatalogSection,
                ),
                for (final entry in parts.catalog)
                  DesktopAppTile(
                    key: ValueKey<String>('app:${entry.id}'),
                    entry: entry,
                    action: split.actionForDesktopApp(entry.processNames),
                    availableServers: split.exitServerOptions,
                    includeFolder: entry.hasFolder,
                    routingMode: effectiveMode,
                    strictIsolation: strict,
                    enabled: !strict,
                    loadIcon: _picker.iconFor,
                    onSelected: (action, includeFolder, {exitServerId}) =>
                        unawaited(
                      _apply(
                        entry,
                        action,
                        includeFolder,
                        null,
                        exitServerId: exitServerId,
                      ),
                    ),
                  ),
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

  ({List<_ConfiguredApp> configured, List<DesktopAppEntry> catalog}) _partition(
    SplitTunnelController split,
  ) {
    final prepared = SmartSearchMatcher.prepare(_picker.searchQuery);
    final configured = <_ConfiguredApp>[];
    final configuredNames = <String>{};
    final seenIds = <String>{};

    for (final rule in split.appRules) {
      if (rule.type != RuleType.process) continue;
      final entry = _picker.entryForRule(rule);
      if (!seenIds.add(entry.id)) continue;
      configuredNames.addAll(
        entry.processNames.map((name) => name.toLowerCase()),
      );
      if (!prepared.isEmpty &&
          DesktopAppPickerController.scoreEntry(entry, prepared) <= 0) {
        continue;
      }
      configured.add(_ConfiguredApp(entry: entry, rule: rule));
    }

    final source =
        _picker.showRunning ? _picker.filteredRunning : _picker.filteredApps;
    final catalog = [
      for (final entry in source)
        if (!entry.matchesProcessNames(configuredNames)) entry,
    ];
    return (configured: configured, catalog: catalog);
  }
}

class _ConfiguredApp {
  const _ConfiguredApp({required this.entry, required this.rule});

  final DesktopAppEntry entry;
  final SplitRule rule;
}

class _DesktopSearchRow extends StatelessWidget {
  const _DesktopSearchRow({
    required this.controller,
    required this.hintText,
    required this.runningLabel,
    required this.showRunning,
    required this.enabled,
    required this.onQueryChanged,
    required this.onToggleRunning,
    required this.fillColor,
  });

  final TextEditingController controller;
  final String hintText;
  final String runningLabel;
  final bool showRunning;
  final bool enabled;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onToggleRunning;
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

    final toggleButton = FocusHighlightBox(
      borderRadius: BorderRadius.circular(14),
      child: Semantics(
        button: true,
        toggled: showRunning,
        enabled: enabled,
        label: runningLabel,
        excludeSemantics: true,
        onTap: enabled ? onToggleRunning : null,
        child: Material(
          color: showRunning ? brand.withValues(alpha: 0.14) : fillColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: showRunning
                  ? brand.withValues(alpha: 0.32)
                  : AppColors.transparent,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onToggleRunning : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.memory_rounded,
                      size: 18,
                      color: showRunning
                          ? brand
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        runningLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSmall.copyWith(
                          color: showRunning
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
          Align(alignment: AlignmentDirectional.centerEnd, child: toggleButton),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: 8),
        toggleButton,
      ],
    );
  }
}
