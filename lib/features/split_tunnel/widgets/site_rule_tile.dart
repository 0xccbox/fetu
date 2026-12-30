import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import 'routing_section_parts.dart';
import 'rule_action_chooser.dart';
import 'rule_l10n.dart';

/// Единая строка сайта (настроенного, из каталога или нового) с выбором
/// действия через общее всплывающее меню («По режиму», «Напрямую», «Через VPN», «Блок»).
class SiteActionTile extends StatefulWidget {
  /// Создаёт строку сайта.
  const SiteActionTile({
    super.key,
    required this.title,
    required this.action,
    required this.onSelected,
    this.subtitle,
    this.icon = Icons.public_rounded,
    this.routingMode = RoutingMode.smart,
    this.strictIsolation = false,
    this.enabled = true,
    this.hasConfiguredRule = false,
  });

  /// Название сервиса или домена.
  final String title;

  /// Короткий домен или подсказка под названием.
  final String? subtitle;

  /// Иконка строки.
  final IconData icon;

  /// Назначенное действие (`null` — по правилам режима).
  final RuleAction? action;

  /// Текущий режим маршрутизации (для спокойного приглушения дублей).
  final RoutingMode routingMode;

  /// Включена ли строгая изоляция.
  final bool strictIsolation;

  /// Разрешено ли редактирование строки.
  final bool enabled;

  /// Есть ли уже сохранённое правило (позволяет удалить выключенную zombie-запись).
  final bool hasConfiguredRule;

  /// Колбэк выбора нового действия (`null` — сбросить к «По режиму»).
  final ValueChanged<RuleAction?> onSelected;

  @override
  State<SiteActionTile> createState() => _SiteActionTileState();
}

class _SiteActionTileState extends State<SiteActionTile> {
  final GlobalKey _pillKey = GlobalKey();

  Future<void> _openChooser() async {
    final anchor = _pillKey.currentContext ?? context;
    final l10n = AppLocalizations.of(context)!;
    final picked = await showRuleActionPopover(
      anchor,
      title: widget.title,
      currentAction: widget.action,
      defaultHint: l10n.routingSiteActionDefaultHint,
      strictIsolation: widget.strictIsolation,
    );
    if (!mounted || !widget.enabled) return;
    if (picked == null) return;
    if (picked.action != widget.action ||
        (widget.hasConfiguredRule && picked.action == null)) {
      widget.onSelected(picked.action);
    }
  }

  static IconData _iconForAction(RuleAction? action, IconData fallback) =>
      switch (action) {
        RuleAction.proxy => Icons.vpn_lock_outlined,
        RuleAction.direct => Icons.bolt_outlined,
        RuleAction.block => Icons.block_outlined,
        RuleAction.server => Icons.dns_outlined,
        null => fallback,
      };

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
    final subtitleText = redundantReason ?? widget.subtitle;
    final pillActionLabel = switch (widget.action) {
      null => l10n.appsPickerStateDefault,
      RuleAction.direct => l10n.appsPickerActionDirect,
      RuleAction.proxy => l10n.appsPickerActionProxy,
      RuleAction.block => l10n.appsPickerActionBlock,
      RuleAction.server => l10n.appsPickerActionServer,
    };

    return Opacity(
      opacity: !widget.enabled ? 0.45 : (isRedundant ? 0.62 : 1.0),
      child: ExcludeFocus(
        excluding: !widget.enabled,
        child: FocusHighlightBox(
          borderRadius: BorderRadius.circular(12),
          child: Semantics(
            button: true,
            enabled: widget.enabled,
            label: subtitleText == null
                ? '${widget.title}, $pillActionLabel'
                : '${widget.title}, $subtitleText, $pillActionLabel',
            excludeSemantics: true,
            onTap: widget.enabled ? _openChooser : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: widget.enabled ? _openChooser : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      RoutingIconBadge(
                        icon: _iconForAction(widget.action, widget.icon),
                        active: highlighted && widget.enabled,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMedium.copyWith(
                                color: context.palette.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (subtitleText != null) ...[
                              const SizedBox(height: 1),
                              Text(
                                subtitleText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(
                                  color: context.palette.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 0,
                        child: ConstrainedBox(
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
                    ],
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

/// Карточка-группа строк сайтов с разделителями.
class SiteRuleList extends StatelessWidget {
  /// Создаёт список из готовых строк [children].
  const SiteRuleList({super.key, required this.children});

  /// Строки списка.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final divider = Divider(
      height: 1,
      indent: 58,
      color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
    );
    return RoutingSurfaceCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++)
              AppStaggeredReveal(
                index: i,
                offset: const Offset(0, 0.04),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i > 0) divider,
                    children[i],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
