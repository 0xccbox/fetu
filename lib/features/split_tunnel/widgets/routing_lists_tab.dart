import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import 'custom_rulesets_section.dart';
import 'geo_bases_card.dart';
import 'provider_routing_card.dart';
import 'routing_section_parts.dart';

/// Вкладка «Списки»: единые профили сервисов, готовые геобазы с кнопкой
/// скачивания, домашняя сеть и пользовательские `.srs`-списки.
class RoutingListsTab extends StatelessWidget {
  /// Создаёт вкладку.
  const RoutingListsTab({super.key, this.strictIsolation});

  /// Принудительный режим строгой изоляции (если null, берётся из [SettingsController]).
  final bool? strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SplitTunnelController>();
    final strict = strictIsolation ?? false;
    final effectiveMode = strict ? RoutingMode.global : controller.mode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoutingHint(_listsHint(l10n, effectiveMode)),
        ProviderRoutingSection(
          controller: controller,
          strictIsolation: strict,
        ),
        GeoBasesSection(
          controller: controller,
          strictIsolation: strict,
        ),
        CustomRuleSetsSection(
          controller: controller,
          strictIsolation: strict,
        ),
      ],
    );
  }

  static String _listsHint(AppLocalizations l10n, RoutingMode mode) =>
      switch (mode) {
        RoutingMode.global => l10n.routingListsHintGlobal,
        RoutingMode.smart => l10n.routingListsHintSmart,
        RoutingMode.selective => l10n.routingListsHintSelective,
      };
}
