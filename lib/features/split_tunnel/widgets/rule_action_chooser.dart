import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/rule_action.dart';

/// Открывает единое всплывающее меню выбора маршрута для приложения или сайта.
///
/// Возвращает запись `({RuleAction? action})`, если пользователь сделал выбор,
/// и `null`, если меню закрыли без выбора. Значение `action == null` внутри
/// записи означает сброс к общим правилам режима («По режиму»).
Future<({RuleAction? action})?> showRuleActionPopover(
  BuildContext anchor, {
  required String title,
  required RuleAction? currentAction,
  String? defaultHint,
  bool strictIsolation = false,
}) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<({RuleAction? action})>(
    anchor,
    title: title,
    estimatedHeight: PopoverMetrics.estimateHeight(4, extraHintLines: 4),
    builder: (popoverContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.option(
          icon: Icons.auto_awesome_outlined,
          title: l10n.appsPickerStateDefault,
          hint: defaultHint ?? l10n.routingAppActionDefaultHint,
          checked: currentAction == null,
          autofocus: currentAction == null,
          cascadeIndex: 0,
          onTap: () => Navigator.of(popoverContext).pop((action: null)),
        ),
        PopoverTile.option(
          icon: Icons.bolt_outlined,
          title: l10n.appsPickerActionDirect,
          hint: strictIsolation
              ? l10n.routingPackInactive
              : l10n.routingAppActionDirectHint,
          checked: currentAction == RuleAction.direct,
          autofocus: !strictIsolation && currentAction == RuleAction.direct,
          cascadeIndex: 1,
          onTap: strictIsolation
              ? null
              : () =>
                  Navigator.of(popoverContext).pop((action: RuleAction.direct)),
        ),
        PopoverTile.option(
          icon: Icons.vpn_lock_outlined,
          title: l10n.appsPickerActionProxy,
          hint: strictIsolation
              ? l10n.routingPackInactive
              : l10n.routingAppActionProxyHint,
          checked: currentAction == RuleAction.proxy,
          autofocus: !strictIsolation && currentAction == RuleAction.proxy,
          cascadeIndex: 2,
          onTap: strictIsolation
              ? null
              : () =>
                  Navigator.of(popoverContext).pop((action: RuleAction.proxy)),
        ),
        PopoverTile.option(
          icon: Icons.block_outlined,
          title: l10n.appsPickerActionBlock,
          hint: l10n.routingAppActionBlockHint,
          checked: currentAction == RuleAction.block,
          autofocus: currentAction == RuleAction.block,
          cascadeIndex: 3,
          onTap: () =>
              Navigator.of(popoverContext).pop((action: RuleAction.block)),
        ),
      ],
    ),
  );
}

/// Единая пилюля статуса правила («По режиму» / «Напрямую» / «Через VPN» / «Блок»).
class RuleActionPill extends StatelessWidget {
  /// Создаёт пилюлю статуса.
  const RuleActionPill({
    super.key,
    required this.action,
    required this.highlighted,
  });

  /// Назначенное действие (`null` — по правилам режима).
  final RuleAction? action;

  /// Подсвечивать ли пилюлю бренд-акцентом (правило активно и не дублирует режим).
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final label = switch (action) {
      null => l10n.appsPickerStateDefault,
      RuleAction.direct => l10n.appsPickerActionDirect,
      RuleAction.proxy => l10n.appsPickerActionProxy,
      RuleAction.block => l10n.appsPickerActionBlock,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlighted
            ? brand.withValues(alpha: 0.14)
            : theme.colorScheme.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption.copyWith(
          color: highlighted ? brand : context.palette.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
