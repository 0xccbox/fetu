import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/desktop_app_entry.dart';
import '../models/rule_action.dart';

/// Открывает меню программы компьютера: что войдёт в правило (процессы и
/// папка программы) и выбор действия.
///
/// Возвращает `({action, includeFolder})` или `null`, если меню закрыли.
/// `action == null` означает сброс к общему режиму.
Future<({RuleAction? action, bool includeFolder})?> showDesktopAppChooser(
  BuildContext anchor, {
  required DesktopAppEntry entry,
  required RuleAction? currentAction,
  required bool includeFolder,
  bool strictIsolation = false,
}) {
  final l10n = AppLocalizations.of(anchor)!;
  final hasFolder = entry.hasFolder || includeFolder;
  var folderIncluded = includeFolder;
  return showAnchoredPopover<({RuleAction? action, bool includeFolder})>(
    anchor,
    title: entry.label,
    subtitle: entry.executablePath.isNotEmpty ? entry.executablePath : null,
    estimatedHeight: PopoverMetrics.estimateHeight(
      4 + (hasFolder ? 1 : 0),
      extraHintLines: hasFolder ? 4 : 3,
    ),
    builder: (popoverContext) => StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RuleCoverageSummary(entry: entry),
          const SizedBox(height: 6),
          if (hasFolder)
            PopoverTile.toggle(
              icon: Icons.folder_outlined,
              title: l10n.desktopAppsIncludeFolder,
              hint: l10n.desktopAppsIncludeFolderHint,
              value: folderIncluded,
              onChanged: (value) => setState(() => folderIncluded = value),
              cascadeIndex: 0,
            ),
          PopoverTile.option(
            icon: Icons.auto_awesome_outlined,
            title: l10n.appsPickerStateDefault,
            hint: l10n.routingAppActionDefaultHint,
            checked: currentAction == null,
            autofocus: currentAction == null,
            cascadeIndex: 1,
            onTap: () => Navigator.of(popoverContext)
                .pop((action: null, includeFolder: folderIncluded)),
          ),
          PopoverTile.option(
            icon: Icons.bolt_outlined,
            title: l10n.appsPickerActionDirect,
            hint: strictIsolation
                ? l10n.routingPackInactive
                : l10n.routingAppActionDirectHint,
            checked: currentAction == RuleAction.direct,
            autofocus: !strictIsolation && currentAction == RuleAction.direct,
            cascadeIndex: 2,
            onTap: strictIsolation
                ? null
                : () => Navigator.of(popoverContext).pop(
                      (
                        action: RuleAction.direct,
                        includeFolder: folderIncluded
                      ),
                    ),
          ),
          PopoverTile.option(
            icon: Icons.vpn_lock_outlined,
            title: l10n.appsPickerActionProxy,
            hint: strictIsolation
                ? l10n.routingPackInactive
                : l10n.routingAppActionProxyHint,
            checked: currentAction == RuleAction.proxy,
            autofocus: !strictIsolation && currentAction == RuleAction.proxy,
            cascadeIndex: 3,
            onTap: strictIsolation
                ? null
                : () => Navigator.of(popoverContext).pop(
                      (action: RuleAction.proxy, includeFolder: folderIncluded),
                    ),
          ),
          PopoverTile.option(
            icon: Icons.block_outlined,
            title: l10n.appsPickerActionBlock,
            hint: l10n.routingAppActionBlockHint,
            checked: currentAction == RuleAction.block,
            autofocus: currentAction == RuleAction.block,
            cascadeIndex: 4,
            onTap: () => Navigator.of(popoverContext).pop(
              (action: RuleAction.block, includeFolder: folderIncluded),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RuleCoverageSummary extends StatelessWidget {
  const _RuleCoverageSummary({required this.entry});

  final DesktopAppEntry entry;

  static const int _visibleProcesses = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final names = entry.processNames;
    final hidden = names.length - _visibleProcesses;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.desktopAppsRuleCovers,
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final name in names.take(_visibleProcesses))
                _ProcessChip(label: name, theme: theme),
              if (hidden > 0)
                _ProcessChip(
                  label: l10n.desktopAppsMoreProcesses(hidden),
                  theme: theme,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProcessChip extends StatelessWidget {
  const _ProcessChip({required this.label, required this.theme});

  final String label;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption.copyWith(
          color: context.palette.textPrimary,
        ),
      ),
    );
  }
}
