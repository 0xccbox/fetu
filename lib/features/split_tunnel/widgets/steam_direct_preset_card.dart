import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/desktop_app_picker_controller.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import '../services/desktop_app_catalog.dart';
import '../services/process_name_list.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';
import 'rule_action_chooser.dart';

/// Цель быстрого пресета Steam: процессы клиента и маска папок библиотек.
typedef SteamPresetTarget = ({
  List<String> processNames,
  String? pathRegex,
  bool folderKnown,
});

/// Собирает цель пресета из каталога и найденного на компьютере Steam.
///
/// Игры запускаются собственными исполняемыми файлами (`cs2.exe` и т.д.) из
/// `steamapps/common`, поэтому одних имён `steam.exe` мало — нужна маска папок
/// библиотек из `DesktopAppResolver`. Если папка не найдена, `pathRegex` равен
/// `null`: контроллер сохранит уже настроенную пользователем маску, а не сотрёт.
SteamPresetTarget resolveSteamPresetTarget(DesktopAppPickerController picker) {
  final preset = DesktopAppCatalog.byId('steam');
  final presetNames =
      preset?.processNames ?? const <String>['steam.exe', 'steam'];
  for (final candidate in [...picker.apps, ...picker.running]) {
    if (!candidate.matchesProcessNames(presetNames)) continue;
    return (
      processNames: ProcessNameList.merge([
        ...presetNames,
        ...candidate.processNames,
      ]),
      pathRegex: candidate.hasFolder ? candidate.pathRegex : null,
      folderKnown: candidate.hasFolder,
    );
  }
  return (
    processNames: ProcessNameList.merge(presetNames),
    pathRegex: null,
    folderKnown: false,
  );
}

/// Карточка одного нажатия «Steam и игры напрямую» над списком программ.
///
/// Повторяет состояние уже существующего правила Steam и умеет его сбрасывать.
/// В режиме «только выбранные через VPN» не создаёт дублирующее правило — там
/// трафик и так идёт напрямую по умолчанию. При строгой изоляции отключена.
class SteamDirectPresetCard extends StatefulWidget {
  /// Создаёт карточку быстрого пресета Steam.
  const SteamDirectPresetCard({
    super.key,
    required this.picker,
    required this.routingMode,
    required this.strictIsolation,
  });

  /// Контроллер найденных программ (источник папок Steam и иконки).
  final DesktopAppPickerController picker;

  /// Эффективный режим маршрутизации секции.
  final RoutingMode routingMode;

  /// Включена ли строгая изоляция (прямые правила приостановлены).
  final bool strictIsolation;

  @override
  State<SteamDirectPresetCard> createState() => _SteamDirectPresetCardState();
}

class _SteamDirectPresetCardState extends State<SteamDirectPresetCard> {
  bool _busy = false;

  Future<void> _save({required bool direct}) async {
    if (_busy || widget.strictIsolation) return;
    final target = resolveSteamPresetTarget(widget.picker);
    final split = context.read<SplitTunnelController>();
    setState(() => _busy = true);
    final ok = await split.setDesktopAppRule(
      processNames: target.processNames,
      action: direct ? RuleAction.direct : null,
      pathRegex: direct ? target.pathRegex : null,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) showRoutingErrorIfAny(context, split);
  }

  @override
  Widget build(BuildContext context) {
    // Карточка обязана перестраиваться по завершении сканирования папок
    // независимо от того, обернули ли её внешним ListenableBuilder.
    return ListenableBuilder(
      listenable: widget.picker,
      builder: (context, _) => _buildCard(context),
    );
  }

  Widget _buildCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final split = context.watch<SplitTunnelController>();
    final target = resolveSteamPresetTarget(widget.picker);
    final rule = split.desktopAppRuleFor(target.processNames);
    final hasEnabledRule = rule != null && rule.enabled;
    final isDirectActive = hasEnabledRule && rule.action == RuleAction.direct;
    // Обещать обход VPN для игр можно только по маске папки, уже сохранённой
    // в самом правиле, а не по факту нахождения папки в каталоге после нажатия.
    final hasFolderOnRule = rule?.pathRegex?.isNotEmpty ?? false;
    final willApplyFolder =
        (target.pathRegex?.isNotEmpty ?? false) || hasFolderOnRule;
    final canAddFolderNow = isDirectActive &&
        !hasFolderOnRule &&
        (target.pathRegex?.isNotEmpty ?? false);

    final String subtitle;
    final Widget trailing;
    if (widget.strictIsolation) {
      subtitle = l10n.strictIsolationToggleHint;
      trailing = const RuleActionPill(action: null, highlighted: false);
    } else if (isDirectActive) {
      subtitle = hasFolderOnRule
          ? l10n.steamDirectPresetSubtitleActiveGames
          : l10n.steamDirectPresetSubtitleActiveClientOnly;
      trailing = Wrap(
        spacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const RuleActionPill(action: RuleAction.direct, highlighted: true),
          if (canAddFolderNow)
            TextButton(
              onPressed: _busy ? null : () => _save(direct: true),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: brand,
              ),
              child: Text(l10n.appsPickerActionDirect),
            ),
          TextButton(
            onPressed: _busy ? null : () => _save(direct: false),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: brand,
            ),
            child: Text(l10n.appsPickerActionDefault),
          ),
        ],
      );
    } else if (widget.routingMode == RoutingMode.selective && !hasEnabledRule) {
      subtitle = l10n.routingRuleAlreadyDirect;
      trailing =
          const RuleActionPill(action: RuleAction.direct, highlighted: false);
    } else {
      subtitle = willApplyFolder
          ? l10n.steamDirectPresetSubtitleApplyGames
          : l10n.steamDirectPresetSubtitleApplyClientOnly;
      trailing = TextButton(
        onPressed: _busy ? null : () => _save(direct: true),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: brand,
        ),
        child: Text(l10n.appsPickerActionDirect),
      );
    }

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.steamDirectPresetTitle,
          style: AppTypography.labelMedium.copyWith(
            color: context.palette.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: AppTypography.caption.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
      ],
    );

    final badge = RoutingIconBadge(
      icon: Icons.sports_esports_rounded,
      active: isDirectActive && !widget.strictIsolation,
      size: 20,
    );
    final stackControls = MediaQuery.textScalerOf(context).scale(14) > 19;

    return RoutingSurfaceCard(
      borderRadius: 16,
      borderColor: isDirectActive && !widget.strictIsolation
          ? brand.withValues(alpha: 0.35)
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: stackControls
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      badge,
                      const SizedBox(width: 10),
                      Expanded(child: texts),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: trailing,
                  ),
                ],
              )
            : Row(
                children: [
                  badge,
                  const SizedBox(width: 10),
                  Expanded(child: texts),
                  const SizedBox(width: 8),
                  trailing,
                ],
              ),
      ),
    );
  }
}
