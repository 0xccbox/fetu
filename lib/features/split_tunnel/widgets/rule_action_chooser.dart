import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/exit_server_option.dart';
import '../models/rule_action.dart';

/// Открывает единое всплывающее меню выбора маршрута для приложения или сайта.
///
/// Возвращает запись `({RuleAction? action, String? exitServerId})`, если
/// пользователь сделал выбор, и `null`, если меню закрыли без выбора.
/// `action == null` внутри записи означает сброс к общим правилам режима
/// («По режиму»). Для `RuleAction.server` обязателен [exitServerId].
///
/// [availableServers] пуст для сайтов и `.srs`-списков: «Через сервер…»
/// доступен только приложениям Android и программам компьютера.
Future<({RuleAction? action, String? exitServerId})?> showRuleActionPopover(
  BuildContext anchor, {
  required String title,
  required RuleAction? currentAction,
  String? currentExitServerId,
  List<ExitServerOption> availableServers = const <ExitServerOption>[],
  String? defaultHint,
  bool strictIsolation = false,
}) async {
  final l10n = AppLocalizations.of(anchor)!;
  final hasServerChoice = availableServers.isNotEmpty;
  return showAnchoredPopover<({RuleAction? action, String? exitServerId})>(
    anchor,
    title: title,
    estimatedHeight: PopoverMetrics.estimateHeight(
      4 + (hasServerChoice ? 1 : 0),
      extraHintLines: 4,
    ),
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
          onTap: () => Navigator.of(popoverContext)
              .pop((action: null, exitServerId: null)),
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
              : () => Navigator.of(popoverContext)
                  .pop((action: RuleAction.direct, exitServerId: null)),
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
              : () => Navigator.of(popoverContext)
                  .pop((action: RuleAction.proxy, exitServerId: null)),
        ),
        if (hasServerChoice)
          PopoverTile.option(
            icon: Icons.dns_outlined,
            title: l10n.appsPickerActionServerTitle,
            hint: strictIsolation
                ? l10n.appsPickerServerStrictHint
                : l10n.appsPickerActionServerHint,
            checked: currentAction == RuleAction.server,
            autofocus: !strictIsolation && currentAction == RuleAction.server,
            cascadeIndex: 3,
            onTap: strictIsolation
                ? null
                : () async {
                    final picked = await showExitServerPicker(
                      popoverContext,
                      title: title,
                      currentExitServerId: currentExitServerId,
                      servers: availableServers,
                    );
                    if (picked == null || !popoverContext.mounted) return;
                    Navigator.of(popoverContext)
                        .pop((action: RuleAction.server, exitServerId: picked));
                  },
          ),
        PopoverTile.option(
          icon: Icons.block_outlined,
          title: l10n.appsPickerActionBlock,
          hint: l10n.routingAppActionBlockHint,
          checked: currentAction == RuleAction.block,
          autofocus: currentAction == RuleAction.block,
          cascadeIndex: hasServerChoice ? 4 : 3,
          onTap: () => Navigator.of(popoverContext)
              .pop((action: RuleAction.block, exitServerId: null)),
        ),
      ],
    ),
  );
}

/// Вложенный список серверов для правила «Через сервер…».
///
/// Возвращает id выбранного сервера или `null`, если список закрыли.
Future<String?> showExitServerPicker(
  BuildContext anchor, {
  required String title,
  required String? currentExitServerId,
  required List<ExitServerOption> servers,
}) async {
  final l10n = AppLocalizations.of(anchor)!;
  final currentMissing = currentExitServerId != null &&
      currentExitServerId.isNotEmpty &&
      !servers.any((server) => server.id == currentExitServerId);
  final rows = servers.length + (currentMissing ? 1 : 0);
  return showAnchoredPopover<String>(
    anchor,
    title: l10n.appsPickerServerPickTitle,
    subtitle: title,
    estimatedHeight: PopoverMetrics.estimateHeight(
      rows.clamp(1, 6),
      extraHintLines: 2,
    ),
    builder: (popoverContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (currentMissing)
          PopoverTile.option(
            icon: Icons.error_outline_rounded,
            title: l10n.appsPickerServerUnavailable,
            hint: l10n.appsPickerServerUnavailableHint,
            checked: true,
            onTap: null,
            cascadeIndex: 0,
          ),
        for (var i = 0; i < servers.length; i++)
          PopoverTile.option(
            icon: Icons.dns_outlined,
            title: servers[i].name,
            hint: servers[i].selectable
                ? null
                : (servers[i].unavailableReason ??
                    l10n.appsPickerServerUnavailable),
            checked: servers[i].id == currentExitServerId,
            autofocus: servers[i].id == currentExitServerId,
            cascadeIndex: i + (currentMissing ? 1 : 0),
            onTap: servers[i].selectable
                ? () => Navigator.of(popoverContext).pop(servers[i].id)
                : null,
          ),
      ],
    ),
  );
}

/// Единая пилюля статуса правила («По режиму» / «Напрямую» / «Через VPN» /
/// «Через сервер: …» / «Блок»).
class RuleActionPill extends StatelessWidget {
  /// Создаёт пилюлю статуса.
  const RuleActionPill({
    super.key,
    required this.action,
    required this.highlighted,
    this.exitLabel,
  });

  /// Назначенное действие (`null` — по правилам режима).
  final RuleAction? action;

  /// Подпись закреплённого сервера для действия [RuleAction.server].
  final String? exitLabel;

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
      RuleAction.server => exitLabel ?? l10n.appsPickerActionServer,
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
