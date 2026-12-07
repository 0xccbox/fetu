import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/sl.dart';
import '../../../../core/platform/android_shell_channel.dart';
import '../../../../design_system/design_system.dart';
import '../controllers/app_picker_controller.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import 'app_picker_tile.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';

/// Вкладка «Приложения» (Android): как идёт трафик каждого приложения.
///
/// Это sliver-группа: встраивается в общий скролл экрана маршрутизации и
/// лениво строит длинный список приложений. Без `QUERY_ALL_PACKAGES`
/// (список — только приложения с выходом в сеть).
class AppRulesSection extends StatefulWidget {
  /// Создаёт секцию; [pickerController] подменяется только в тестах.
  const AppRulesSection({super.key, this.pickerController});

  /// Опциональный контроллер загрузки приложений (для тестов).
  final AppPickerController? pickerController;

  @override
  State<AppRulesSection> createState() => _AppRulesSectionState();
}

class _AppRulesSectionState extends State<AppRulesSection> {
  late final AppPickerController _picker;
  late final bool _ownsPicker;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _manualController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ownsPicker = widget.pickerController == null;
    if (widget.pickerController != null) {
      _picker = widget.pickerController!;
    } else {
      final shell = sl.isRegistered<AndroidShellChannel>()
          ? sl<AndroidShellChannel>()
          : null;
      _picker = AppPickerController(shell: shell);
    }
    unawaited(_picker.load());
  }

  @override
  void dispose() {
    if (_ownsPicker) _picker.dispose();
    _searchController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _setAction(
    SplitTunnelController split,
    String packageName,
    RuleAction? action,
  ) async {
    final ok = await split.setAppRule(packageName, action);
    if (!mounted || ok) return;
    showRoutingErrorIfAny(context, split);
  }

  Future<void> _addManualPackage(SplitTunnelController split) async {
    final pkg = _manualController.text.trim();
    if (pkg.isEmpty) return;
    final ok = await split.setAppRule(pkg, RuleAction.direct);
    if (!mounted) return;
    if (ok) {
      _manualController.clear();
    } else {
      showRoutingErrorIfAny(context, split);
    }
  }

  /// Список: правила для пакетов, которых нет в лаунчере, и установленные приложения.
  List<InstalledAppInfo> _mergedApps(SplitTunnelController split) {
    final launcher = _picker.filteredApps;
    final knownPackages = {for (final app in launcher) app.packageName};
    final q = _picker.searchQuery.trim().toLowerCase();
    final extra = <InstalledAppInfo>[];
    for (final rule in split.appRules) {
      for (final raw in rule.pattern.split(RegExp(r'[,\s]+'))) {
        final pkg = raw.trim();
        if (pkg.isEmpty || !knownPackages.add(pkg)) continue;
        if (q.isNotEmpty && !pkg.toLowerCase().contains(q)) continue;
        extra.add(
          InstalledAppInfo(packageName: pkg, label: pkg, isSystem: false),
        );
      }
    }
    return [...extra, ...launcher];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final split = context.watch<SplitTunnelController>();
    final onlySelected = split.mode == RoutingMode.selective;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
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
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: _picker.setSearchQuery,
                        decoration: InputDecoration(
                          hintText: l10n.appsPickerSearchHint,
                          prefixIcon: const Icon(Icons.search_rounded),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ListenableBuilder(
                      listenable: _picker,
                      builder: (context, _) => FilterChip(
                        label: Text(l10n.appsPickerShowSystem),
                        selected: _picker.includeSystem,
                        onSelected: (v) =>
                            unawaited(_picker.setIncludeSystem(v)),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualController,
                        decoration: InputDecoration(
                          hintText: l10n.appsPickerManualHint,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onSubmitted: (_) => unawaited(_addManualPackage(split)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => unawaited(_addManualPackage(split)),
                        child: Text(l10n.appsPickerManualAdd),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
            final items = _mergedApps(split);
            if (items.isEmpty) {
              return SliverToBoxAdapter(
                child: RoutingEmptyHint(message: l10n.appsPickerEmpty),
              );
            }
            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final app = items[index];
                  return AppPickerTile(
                    key: ValueKey<String>(app.packageName),
                    app: app,
                    action: split.actionForApp(app.packageName),
                    loadIcon: _picker.iconFor,
                    onSelected: (action) =>
                        unawaited(_setAction(split, app.packageName, action)),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}
