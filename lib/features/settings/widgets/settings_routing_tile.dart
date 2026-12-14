import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/models/routing_mode.dart';
import '../../split_tunnel/models/rule_action.dart';
import '../../split_tunnel/widgets/routing_screen.dart';
import '../../split_tunnel/widgets/rule_l10n.dart';
import '../controllers/settings_controller.dart';
import 'settings_card.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Строка «Маршрутизация» в настройках: сводка и переход на отдельный экран.
///
/// Показывает текущий режим и число исключений (приложения и сайты). Строгая
/// изоляция всегда принудительно включает режим «Всё через VPN».
class SettingsRoutingTile extends StatelessWidget {
  /// Создаёт строку.
  const SettingsRoutingTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final split = context.select<SplitTunnelController,
        ({RoutingMode mode, int totalExceptions, int blockExceptions})>(
      // App-правила уже входят в userRules — иначе правило приложения
      // считается в сводке дважды. В строгой изоляции действуют только block.
      (s) => (
        mode: s.mode,
        totalExceptions: s.userRules.length,
        blockExceptions: s.userRules
            .where((r) => r.enabled && r.action == RuleAction.block)
            .length,
      ),
    );
    final strict = context
        .select<SettingsController, bool>((s) => s.strictIsolationEnabled);

    final mode = strict ? RoutingMode.global : split.mode;
    final exceptions = strict ? split.blockExceptions : split.totalExceptions;
    final summary = exceptions == 0
        ? mode.title(l10n)
        : '${mode.title(l10n)} · ${l10n.routingSummaryExceptions(exceptions)}';

    return SettingsCard(
      child: SettingsRow(
        leading: SettingsIconBadge(
          icon: Icons.alt_route_rounded,
          active: strict || mode != RoutingMode.global,
        ),
        title: l10n.settingsSplitTitle,
        subtitle: summary,
        trailing: ExcludeFocus(
          child: ExcludeSemantics(
            child: SettingsValuePill(
              label: mode.shortLabel(l10n),
              icon: Icons.chevron_right_rounded,
              active: strict || mode != RoutingMode.global,
            ),
          ),
        ),
        onTap: () => openRoutingScreen(context),
      ),
    );
  }
}
