import 'dart:typed_data';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../core/platform/android_shell_channel.dart';
import '../../../../design_system/design_system.dart';
import '../models/rule_action.dart';

/// Строка выбора правила маршрутизации для одного Android-приложения.
class AppPickerTile extends StatefulWidget {
  /// Создаёт строку приложения.
  const AppPickerTile({
    super.key,
    required this.app,
    required this.action,
    required this.loadIcon,
    required this.onSelected,
  });

  /// Метаданные приложения.
  final InstalledAppInfo app;

  /// Текущее действие пользователя (`null` — по общим правилам).
  final RuleAction? action;

  /// Загрузчик PNG-иконки пакета.
  final Future<Uint8List?> Function(String packageName) loadIcon;

  /// Колбэк выбора нового действия (`null` — сброс).
  final ValueChanged<RuleAction?> onSelected;

  @override
  State<AppPickerTile> createState() => _AppPickerTileState();
}

class _AppPickerTileState extends State<AppPickerTile> {
  final GlobalKey _pillKey = GlobalKey();
  late final Future<Uint8List?> _iconFuture =
      widget.loadIcon(widget.app.packageName);

  Future<void> _openChooser() async {
    final anchor = _pillKey.currentContext ?? context;
    final l10n = AppLocalizations.of(context)!;
    final picked = await showAnchoredPopover<({RuleAction? action})>(
      anchor,
      title: widget.app.label,
      estimatedHeight: PopoverMetrics.estimateHeight(4),
      builder: (popoverContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PopoverTile.option(
            icon: Icons.auto_awesome_outlined,
            title: l10n.appsPickerStateDefault,
            checked: widget.action == null,
            autofocus: widget.action == null,
            cascadeIndex: 0,
            onTap: () => Navigator.of(popoverContext).pop((action: null)),
          ),
          PopoverTile.option(
            icon: Icons.bolt_outlined,
            title: l10n.appsPickerActionDirect,
            checked: widget.action == RuleAction.direct,
            autofocus: widget.action == RuleAction.direct,
            cascadeIndex: 1,
            onTap: () =>
                Navigator.of(popoverContext).pop((action: RuleAction.direct)),
          ),
          PopoverTile.option(
            icon: Icons.vpn_lock_outlined,
            title: l10n.appsPickerActionProxy,
            checked: widget.action == RuleAction.proxy,
            autofocus: widget.action == RuleAction.proxy,
            cascadeIndex: 2,
            onTap: () =>
                Navigator.of(popoverContext).pop((action: RuleAction.proxy)),
          ),
          PopoverTile.option(
            icon: Icons.block_outlined,
            title: l10n.appsPickerActionBlock,
            checked: widget.action == RuleAction.block,
            autofocus: widget.action == RuleAction.block,
            cascadeIndex: 3,
            onTap: () =>
                Navigator.of(popoverContext).pop((action: RuleAction.block)),
          ),
        ],
      ),
    );
    if (picked != null && picked.action != widget.action) {
      widget.onSelected(picked.action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final actionLabel = switch (widget.action) {
      null => l10n.appsPickerStateDefault,
      RuleAction.direct => l10n.appsPickerActionDirect,
      RuleAction.proxy => l10n.appsPickerActionProxy,
      RuleAction.block => l10n.appsPickerActionBlock,
    };
    final active = widget.action != null;

    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        onTap: _openChooser,
        minTileHeight: 58,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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
        subtitle: Text(
          widget.app.packageName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
        trailing: Container(
          key: _pillKey,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? brand.withOpacity(0.14)
                : theme.colorScheme.onSurface.withOpacity(0.07),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            actionLabel,
            style: AppTypography.caption.copyWith(
              color: active ? brand : context.palette.textSecondary,
              fontWeight: FontWeight.w600,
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
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.06),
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
