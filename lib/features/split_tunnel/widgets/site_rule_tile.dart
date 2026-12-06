import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../settings/widgets/settings_card.dart';
import '../../settings/widgets/settings_row.dart';
import '../models/rule_action.dart';
import '../models/split_rule.dart';
import 'rule_l10n.dart';

/// Строка личного сайта: домен, «Через VPN / Напрямую», тумблер и удаление.
///
/// Тап по строке включает или выключает правило. Технические типы правил
/// (regex, CIDR) здесь намеренно не показываются.
class SiteRuleTile extends StatelessWidget {
  /// Создаёт строку сайта.
  const SiteRuleTile({
    super.key,
    required this.rule,
    required this.onToggle,
    required this.onDelete,
  });

  /// Отображаемое правило.
  final SplitRule rule;

  /// Включение или выключение правила.
  final ValueChanged<bool> onToggle;

  /// Удаление правила.
  final VoidCallback onDelete;

  /// Иконка по действию правила.
  static IconData _icon(RuleAction action) => switch (action) {
        RuleAction.proxy => Icons.vpn_lock_outlined,
        RuleAction.direct => Icons.bolt_outlined,
        RuleAction.block => Icons.block_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SettingsRow(
      leading: SettingsIconBadge(icon: _icon(rule.action)),
      title: rule.pattern,
      subtitle: rule.action.label(l10n),
      onTap: () => onToggle(!rule.enabled),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: rule.enabled
                ? l10n.ruleEnabledSemantic(rule.pattern)
                : l10n.ruleDisabledSemantic(rule.pattern),
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: AppSwitch(value: rule.enabled),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: l10n.splitTooltipDeleteRule,
            onPressed: onDelete,
          ),
        ],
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
      indent: 62,
      color: Theme.of(context).dividerColor.withOpacity(0.3),
    );
    return SettingsCard(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) divider,
            children[i],
          ],
        ],
      ),
    );
  }
}
