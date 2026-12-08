import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/models/routing_mode.dart';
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
    final split = context
        .select<SplitTunnelController, ({RoutingMode mode, int exceptions})>(
      // App-правила уже входят в userRules — иначе правило приложения
      // считается в сводке дважды.
      (s) => (mode: s.mode, exceptions: s.userRules.length),
    );
    final strict = context
        .select<SettingsController, bool>((s) => s.strictIsolationEnabled);

    final mode = strict ? RoutingMode.global : split.mode;
    final summary = split.exceptions == 0
        ? mode.title(l10n)
        : '${mode.title(l10n)} · ${l10n.routingSummaryExceptions(split.exceptions)}';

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
