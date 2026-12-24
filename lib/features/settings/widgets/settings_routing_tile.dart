import 'package:material_ui/material_ui.dart';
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

/// Строка «Маршрутизация» в настройках: текущий режим и переход на экран.
///
/// Режим показывается один раз — в капсуле справа, без дубля в подзаголовке.
/// Строгая изоляция всегда принудительно включает режим «Всё через VPN».
class SettingsRoutingTile extends StatelessWidget {
  /// Создаёт строку.
  const SettingsRoutingTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final splitMode = context.select<SplitTunnelController, RoutingMode>(
      (s) => s.mode,
    );
    final strict = context
        .select<SettingsController, bool>((s) => s.strictIsolationEnabled);

    final mode = strict ? RoutingMode.global : splitMode;

    return SettingsCard(
      child: SettingsRow(
        leading: SettingsIconBadge(
          icon: Icons.alt_route_rounded,
          active: strict,
        ),
        title: l10n.settingsSplitTitle,
        // Режим уже показан в капсуле справа — не дублируем его в подзаголовке.
        subtitle: l10n.settingsSplitSubtitle,
        trailing: ExcludeFocus(
          child: ExcludeSemantics(
            child: SettingsValuePill(
              label: mode.shortLabel(l10n),
              icon: Icons.chevron_right_rounded,
              active: strict,
            ),
          ),
        ),
        onTap: () => openRoutingScreen(context),
      ),
    );
  }
}
