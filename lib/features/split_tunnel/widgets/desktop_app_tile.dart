import 'dart:typed_data';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/desktop_app_entry.dart';
import '../models/exit_server_option.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import 'desktop_app_chooser.dart';
import 'rule_action_chooser.dart';
import 'rule_l10n.dart';

/// Строка программы компьютера: иконка, название, подпись и пилюля действия.
///
/// Тап открывает меню, где видно, какие процессы и папка войдут в правило.
class DesktopAppTile extends StatefulWidget {
  /// Создаёт строку программы.
  const DesktopAppTile({
    super.key,
    required this.entry,
    required this.action,
    required this.includeFolder,
    required this.loadIcon,
    required this.onSelected,
    this.routingMode = RoutingMode.smart,
    this.strictIsolation = false,
    this.enabled = true,
    this.exitServerId,
    this.exitLabel,
    this.availableServers = const <ExitServerOption>[],
  });

  /// Описание программы.
  final DesktopAppEntry entry;

  /// Текущее действие правила (`null` — по общим правилам).
  final RuleAction? action;

  /// Идентификатор закреплённого сервера для действия [RuleAction.server].
  final String? exitServerId;

  /// Подпись выбранного сервера для пилюли.
  final String? exitLabel;

  /// Серверы, доступные для выбора в меню «Через сервер…».
  final List<ExitServerOption> availableServers;

  /// Учитывает ли текущее правило папку программы.
  final bool includeFolder;

  /// Загрузчик PNG-иконки по ключу.
  final Future<Uint8List?> Function(String? iconKey) loadIcon;

  /// Колбэк выбора действия и учёта папки.
  final void Function(
    RuleAction? action,
    bool includeFolder, {
    String? exitServerId,
  }) onSelected;

  /// Текущий режим маршрутизации (для определения дублирующих правил).
  final RoutingMode routingMode;

  /// Включена ли строгая изоляция.
  final bool strictIsolation;

  /// Доступна ли строка для изменения.
  final bool enabled;

  @override
  State<DesktopAppTile> createState() => _DesktopAppTileState();
}

class _DesktopAppTileState extends State<DesktopAppTile> {
  final GlobalKey _pillKey = GlobalKey();
  late Future<Uint8List?> _iconFuture;

  @override
  void initState() {
    super.initState();
    _iconFuture = widget.loadIcon(widget.entry.iconKey);
  }

  @override
  void didUpdateWidget(covariant DesktopAppTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.iconKey != widget.entry.iconKey) {
      _iconFuture = widget.loadIcon(widget.entry.iconKey);
    }
  }

  Future<void> _openChooser() async {
    final anchor = _pillKey.currentContext ?? context;
    final picked = await showDesktopAppChooser(
      anchor,
      entry: widget.entry,
      currentAction: widget.action,
      includeFolder: widget.includeFolder,
      currentExitServerId: widget.exitServerId,
      availableServers: widget.availableServers,
      strictIsolation: widget.strictIsolation,
    );
    if (!mounted || !widget.enabled || picked == null) return;
    widget.onSelected(
      picked.action,
      picked.includeFolder,
      exitServerId: picked.exitServerId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final entry = widget.entry;
    final redundantReason = widget.action?.inactiveReason(
      l10n,
      widget.routingMode,
      strictIsolation: widget.strictIsolation,
    );
    final isRedundant = redundantReason != null;
    final highlighted = widget.action != null && !isRedundant;
    final selectedServer = _selectedServer();
    final serverMissing = widget.action == RuleAction.server &&
        (widget.exitServerId == null ||
            widget.exitServerId!.trim().isEmpty ||
            selectedServer == null ||
            !selectedServer.selectable);

    final subtitleText = redundantReason ??
        (serverMissing
            ? l10n.appsPickerServerUnavailableHint
            : _defaultSubtitle(l10n, entry, widget.action != null));

    final pillActionLabel = switch (widget.action) {
      null => l10n.appsPickerStateDefault,
      RuleAction.direct => l10n.appsPickerActionDirect,
      RuleAction.proxy => l10n.appsPickerActionProxy,
      RuleAction.block => l10n.appsPickerActionBlock,
      RuleAction.server => widget.exitLabel ??
          selectedServer?.name ??
          l10n.appsPickerServerUnavailable,
    };

    return Opacity(
      opacity: !widget.enabled ? 0.45 : (isRedundant ? 0.62 : 1.0),
      child: ExcludeFocus(
        excluding: !widget.enabled,
        child: FocusHighlightBox(
          borderRadius: BorderRadius.circular(14),
          child: Semantics(
            button: true,
            enabled: widget.enabled,
            label: subtitleText == null
                ? '${entry.label}, $pillActionLabel'
                : '${entry.label}, $subtitleText, $pillActionLabel',
            excludeSemantics: true,
            onTap: widget.enabled ? _openChooser : null,
            child: ListTile(
              enabled: widget.enabled,
              onTap: widget.enabled ? _openChooser : null,
              minTileHeight: 54,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 3,
              ),
              leading: _DesktopIconBox(
                future: _iconFuture,
                isRunning: entry.isRunning,
              ),
              title: Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                  color: context.palette.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: subtitleText != null
                  ? Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: context.palette.textSecondary,
                      ),
                    )
                  : null,
              trailing: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: KeyedSubtree(
                  key: _pillKey,
                  child: RuleActionPill(
                    action: widget.action,
                    highlighted: highlighted,
                    exitLabel: pillActionLabel,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  ExitServerOption? _selectedServer() {
    final id = widget.exitServerId?.trim() ?? '';
    if (id.isEmpty) return null;
    for (final option in widget.availableServers) {
      if (option.id == id) return option;
    }
    return null;
  }

  String? _defaultSubtitle(
    AppLocalizations l10n,
    DesktopAppEntry entry,
    bool configured,
  ) {
    if (configured) {
      return l10n.desktopAppsProcessCount(entry.processNames.length);
    }
    final primary = entry.primaryProcess;
    if (entry.label.toLowerCase() != primary.toLowerCase() &&
        primary.isNotEmpty) {
      return primary;
    }
    if (entry.isRunning) return l10n.desktopAppsRunningSubtitle;
    return entry.processNames.length > 1
        ? l10n.desktopAppsProcessCount(entry.processNames.length)
        : null;
  }
}

class _DesktopIconBox extends StatelessWidget {
  const _DesktopIconBox({required this.future, required this.isRunning});

  final Future<Uint8List?> future;
  final bool isRunning;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: FutureBuilder<Uint8List?>(
        future: future,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes != null && bytes.isNotEmpty) {
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, error, stackTrace) => Icon(
                isRunning ? Icons.memory_rounded : Icons.widgets_outlined,
                size: 20,
                color: context.palette.textSecondary,
              ),
            );
          }
          return Icon(
            isRunning ? Icons.memory_rounded : Icons.widgets_outlined,
            size: 20,
            color: context.palette.textSecondary,
          );
        },
      ),
    );
  }
}
