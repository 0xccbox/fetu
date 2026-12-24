import 'dart:typed_data';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/android_shell_channel.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import 'rule_action_chooser.dart';
import 'rule_l10n.dart';

/// Строка выбора правила маршрутизации для одного Android-приложения.
///
/// Если выбранное правило дублирует общий режим (например, «Через VPN» при
/// «Всё через VPN»), строка молча приглушается с короткой подписью, но rule
/// сохраняется для переключения режимов.
class AppPickerTile extends StatefulWidget {
  /// Создаёт строку приложения.
  const AppPickerTile({
    super.key,
    required this.app,
    required this.action,
    required this.loadIcon,
    required this.onSelected,
    this.routingMode = RoutingMode.smart,
    this.strictIsolation = false,
    this.enabled = true,
    this.showPackageId,
  });

  /// Метаданные приложения.
  final InstalledAppInfo app;

  /// Текущее действие пользователя (`null` — по общим правилам).
  final RuleAction? action;

  /// Текущий режим маршрутизации (для определения дублирующих правил).
  final RoutingMode routingMode;

  /// Включена ли строгая изоляция.
  final bool strictIsolation;

  /// Загрузчик PNG-иконки пакета.
  final Future<Uint8List?> Function(String packageName) loadIcon;

  /// Колбэк выбора нового действия (`null` — сброс).
  final ValueChanged<RuleAction?> onSelected;

  /// Доступна ли строка для изменения.
  final bool enabled;

  /// Показывать ли технический ID пакета (`null` — по настройке UX-режима).
  final bool? showPackageId;

  @override
  State<AppPickerTile> createState() => _AppPickerTileState();
}

class _AppPickerTileState extends State<AppPickerTile> {
  final GlobalKey _pillKey = GlobalKey();
  late final Future<Uint8List?> _iconFuture =
      widget.loadIcon(widget.app.packageName);

  Future<void> _openChooser() async {
    final anchor = _pillKey.currentContext ?? context;
    final picked = await showRuleActionPopover(
      anchor,
      title: widget.app.label,
      currentAction: widget.action,
      strictIsolation: widget.strictIsolation,
    );
    if (!mounted || !widget.enabled) return;
    if (picked != null && picked.action != widget.action) {
      widget.onSelected(picked.action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final redundantReason = widget.action?.inactiveReason(
      l10n,
      widget.routingMode,
      strictIsolation: widget.strictIsolation,
    );
    final isRedundant = redundantReason != null;
    final highlighted = widget.action != null && !isRedundant;

    final showPackageId = widget.showPackageId ?? false;

    final subtitleText = redundantReason ??
        ((showPackageId || widget.app.label == widget.app.packageName)
            ? widget.app.packageName
            : null);

    final pillActionLabel = switch (widget.action) {
      null => l10n.appsPickerStateDefault,
      RuleAction.direct => l10n.appsPickerActionDirect,
      RuleAction.proxy => l10n.appsPickerActionProxy,
      RuleAction.block => l10n.appsPickerActionBlock,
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
                ? '${widget.app.label}, $pillActionLabel'
                : '${widget.app.label}, $subtitleText, $pillActionLabel',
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
              leading: _AppIconBox(future: _iconFuture),
              title: Text(
                widget.app.label,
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
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppIconBox extends StatelessWidget {
  const _AppIconBox({required this.future});

  final Future<Uint8List?> future;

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
                Icons.android_rounded,
                size: 20,
                color: context.palette.textSecondary,
              ),
            );
          }
          return Icon(
            Icons.android_rounded,
            size: 20,
            color: context.palette.textSecondary,
          );
        },
      ),
    );
  }
}
