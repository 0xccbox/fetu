import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/sl.dart';
import '../../../../core/platform/android_shell_channel.dart';
import '../../../../design_system/design_system.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/app_picker_controller.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/rule_action.dart';
import 'app_picker_tile.dart';

/// Открывает шторку выбора Android-приложений для Split Tunneling.
Future<void> showAppPickerSheet(
  BuildContext context, {
  AppPickerController? pickerController,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.88,
      child: AppPickerSheet(pickerController: pickerController),
    ),
  );
}

/// Шторка Per-App Split Tunneling (Google Play compliant, без `QUERY_ALL_PACKAGES`).
class AppPickerSheet extends StatefulWidget {
  /// Создаёт шторку приложений.
  const AppPickerSheet({super.key, this.pickerController});

  /// Опциональный контроллер загрузки приложений (для тестов).
  final AppPickerController? pickerController;

  @override
  State<AppPickerSheet> createState() => _AppPickerSheetState();
}

class _AppPickerSheetState extends State<AppPickerSheet> {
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
    final code = split.errorCode;
    if (code == null) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            UxTerminologyTranslator.splitTunnelErrorLabel(l10n, code),
          ),
        ),
      );
  }

  Future<void> _addManualPackage(
    SplitTunnelController split,
    RuleAction action,
  ) async {
    final pkg = _manualController.text.trim();
    if (pkg.isEmpty) return;
    final ok = await split.setAppRule(pkg, action);
    if (!mounted) return;
    if (ok) {
      _manualController.clear();
    } else {
      final code = split.errorCode;
      if (code != null) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                UxTerminologyTranslator.splitTunnelErrorLabel(l10n, code),
              ),
            ),
          );
      }
    }
  }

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

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.appsPickerTitle,
                        style: AppTypography.h4.copyWith(
                          color: context.palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        l10n.appsPickerGooglePlayNote,
                        style: AppTypography.caption.copyWith(
                          color: context.palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                    onSelected: (v) => unawaited(_picker.setIncludeSystem(v)),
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
                    onSubmitted: (_) =>
                        unawaited(_addManualPackage(split, RuleAction.direct)),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () =>
                        unawaited(_addManualPackage(split, RuleAction.direct)),
                    child: Text(l10n.appsPickerManualAdd),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _picker,
              builder: (context, _) {
                if (_picker.isLoading) {
                  return Center(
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
                  );
                }
                final items = _mergedApps(split);
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      l10n.appsPickerEmpty,
                      style: AppTypography.bodySmall.copyWith(
                        color: context.palette.textSecondary,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
