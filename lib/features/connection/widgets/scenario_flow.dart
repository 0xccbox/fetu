import 'dart:async';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_list_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../controllers/home_selection_controller.dart';
import '../controllers/node_protocol_preference_controller.dart';
import '../controllers/scenario_controller.dart';
import 'scenario_l10n.dart';
import 'scenarios_sheet.dart';

/// Точка входа сценариев на главном экране: владение контроллером и шторкой.
///
/// Держит `HomeScreen` компактным: экран создаёт [ScenarioEntry] и передаёт
/// колбэк открытия в меню щита защиты (без отдельной иконки в шапке).
class ScenarioEntry {
  ScenarioEntry._(this._controller);

  final ScenarioController _controller;

  /// Создаёт контроллер сценариев из провайдеров текущего экрана.
  static ScenarioEntry create(
    BuildContext context,
    HomeSelectionController selection,
  ) {
    final controller = ScenarioController(
      selection: selection,
      providers: context.read<ProvidersController>(),
      servers: context.read<ServerListController>(),
      settings: context.read<SettingsController>(),
      splitTunnel: context.read<SplitTunnelController>(),
      protocolPreferences: context.read<NodeProtocolPreferenceController>(),
      storage:
          sl.isRegistered<KeyValueStorage>() ? sl<KeyValueStorage>() : null,
      onSmartFallback: () {
        if (context.mounted) _showSmartFallback(context);
      },
    );
    unawaited(controller.initialize());
    return ScenarioEntry._(controller);
  }

  /// Открывает шторку сценариев и показывает уведомление о результате.
  Future<void> open(BuildContext context) async {
    final outcome = await showScenariosSheet(context, _controller);
    if (outcome == null || !context.mounted) return;
    _showOutcome(context, outcome);
  }

  /// Освобождает контроллер сценариев.
  void dispose() => _controller.dispose();

  static void _showSmartFallback(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.scenariosSmartFallbackNotice,
        tone: AppNoticeTone.warning,
        icon: Icons.auto_awesome_rounded,
      ),
    );
  }

  static void _showOutcome(BuildContext context, ScenarioSheetOutcome outcome) {
    final l10n = AppLocalizations.of(context)!;
    final title = outcome.scenario.title(l10n);
    final result = outcome.result;
    final notice = switch (result.status) {
      ScenarioApplyStatus.busy => AppNoticeData(
          message: l10n.scenariosBusyNotice,
          detail: l10n.scenariosBusyHint,
          tone: AppNoticeTone.info,
          icon: Icons.hourglass_top_rounded,
        ),
      ScenarioApplyStatus.noServers => AppNoticeData(
          message: l10n.scenariosNoServersNotice,
          detail: l10n.scenariosNoServersHint,
          tone: AppNoticeTone.warning,
          icon: Icons.info_outline_rounded,
        ),
      ScenarioApplyStatus.startedWithFallback => AppNoticeData(
          message: l10n.scenariosAppliedFallbackNotice(title),
          detail: result.settingsPartial ? l10n.scenariosPartialHint : null,
          tone: AppNoticeTone.warning,
          icon: Icons.alt_route_rounded,
        ),
      ScenarioApplyStatus.started when result.settingsPartial => AppNoticeData(
          message: l10n.scenariosAppliedPartialNotice(title),
          detail: l10n.scenariosPartialHint,
          tone: AppNoticeTone.warning,
          icon: Icons.warning_amber_rounded,
        ),
      ScenarioApplyStatus.started => AppNoticeData(
          message: l10n.scenariosAppliedNotice(title),
          icon: Icons.auto_awesome_rounded,
        ),
    };
    AppNoticeHost.show(context, notice);
  }
}
