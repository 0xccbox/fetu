import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_error_actions.dart';

/// Открывает компактное мини-окно «Что можно сделать» рядом с кнопкой «Ещё».
///
/// Использует общий компонент [showAnchoredPopover] и [PopoverTile.action],
/// чтобы выбор действий при ошибке выглядел так же аккуратно и привычно,
/// как выбор протокола («Авто») и настройки защиты.
Future<void> showConnectionErrorActionsPopover(
  BuildContext anchor, {
  required String message,
  required ConnectionErrorOffer offer,
  VoidCallback? onFix,
  VoidCallback? onRetry,
  VoidCallback? onCheckServers,
  VoidCallback? onDismiss,
}) async {
  final l10n = AppLocalizations.of(anchor)!;
  final itemCount = (offer.fix && onFix != null ? 1 : 0) +
      (offer.retry && onRetry != null ? 1 : 0) +
      (offer.checkServers && onCheckServers != null ? 1 : 0) +
      (offer.dismiss && onDismiss != null ? 1 : 0);
  if (itemCount == 0) return;

  final selected = await showAnchoredPopover<_ErrorPopoverAction>(
    anchor,
    title: l10n.homeErrorSheetTitle,
    subtitle: message,
    subtitleMaxLines: 4,
    estimatedHeight: PopoverMetrics.estimateHeight(
      itemCount,
      extraHintLines: itemCount * 2 + 2,
    ),
    builder: (context) {
      var idx = 0;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offer.fix && onFix != null)
            PopoverTile.action(
              icon: Icons.build_outlined,
              title: l10n.homeErrorActionFixTitle,
              hint: l10n.homeErrorActionFixSubtitle,
              cascadeIndex: idx++,
              autofocus: true,
              onTap: () => Navigator.of(context).pop(_ErrorPopoverAction.fix),
            ),
          if (offer.retry && onRetry != null)
            PopoverTile.action(
              icon: Icons.refresh_rounded,
              title: l10n.homeErrorActionRetryTitle,
              hint: l10n.homeErrorActionRetrySubtitle,
              cascadeIndex: idx++,
              autofocus: !(offer.fix && onFix != null),
              onTap: () => Navigator.of(context).pop(_ErrorPopoverAction.retry),
            ),
          if (offer.checkServers && onCheckServers != null)
            PopoverTile.action(
              icon: Icons.fact_check_outlined,
              title: l10n.homeErrorActionCheckServersTitle,
              hint: l10n.homeErrorActionCheckServersSubtitle,
              cascadeIndex: idx++,
              onTap: () =>
                  Navigator.of(context).pop(_ErrorPopoverAction.checkServers),
            ),
          if (offer.dismiss && onDismiss != null)
            PopoverTile.action(
              icon: Icons.check_rounded,
              title: l10n.homeErrorActionDismissTitle,
              hint: l10n.homeErrorActionDismissSubtitle,
              cascadeIndex: idx++,
              onTap: () =>
                  Navigator.of(context).pop(_ErrorPopoverAction.dismiss),
            ),
        ],
      );
    },
  );
  if (selected == null || !anchor.mounted) return;
  switch (selected) {
    case _ErrorPopoverAction.fix:
      onFix?.call();
    case _ErrorPopoverAction.retry:
      onRetry?.call();
    case _ErrorPopoverAction.checkServers:
      onCheckServers?.call();
    case _ErrorPopoverAction.dismiss:
      onDismiss?.call();
  }
}

enum _ErrorPopoverAction { fix, retry, checkServers, dismiss }
