/// Локализованные подписи сценариев защиты.
library;

import 'package:fetu/l10n/app_localizations.dart';

import '../../split_tunnel/models/routing_mode.dart';
import '../models/connection_scenario.dart';
import '../models/node_channel.dart';

/// Названия, описания и короткие метки сценариев для карточек и уведомлений.
extension ConnectionScenarioL10n on ConnectionScenario {
  /// Отображаемое название сценария.
  String title(AppLocalizations l10n) => switch (preset) {
        ScenarioPreset.home => l10n.scenariosPresetHomeTitle,
        ScenarioPreset.maximum => l10n.scenariosPresetMaximumTitle,
        ScenarioPreset.selective => l10n.scenariosPresetSelectiveTitle,
        ScenarioPreset.custom => _customTitle(l10n),
      };

  /// Короткое пояснение для встроенных сценариев; у своих — null.
  String? description(AppLocalizations l10n) => switch (preset) {
        ScenarioPreset.home => l10n.scenariosPresetHomeDesc,
        ScenarioPreset.maximum => l10n.scenariosPresetMaximumDesc,
        ScenarioPreset.selective => l10n.scenariosPresetSelectiveDesc,
        ScenarioPreset.custom => null,
      };

  /// Короткая подпись режима маршрутизации.
  String routingLabel(AppLocalizations l10n) => switch (routingMode) {
        RoutingMode.global => l10n.routingModeGlobalShort,
        RoutingMode.smart => l10n.routingModeSmartShort,
        RoutingMode.selective => l10n.routingModeSelectiveShort,
      };

  /// Подпись цели подключения: сервер из сценария, умный выбор или последний.
  String serverTargetLabel(AppLocalizations l10n) {
    if (hasPinnedNode) {
      final label = nodeLabel?.trim();
      if (label != null && label.isNotEmpty) {
        return l10n.scenariosChipServerPinned(label);
      }
      return l10n.scenariosChipServerPinnedGeneric;
    }
    return smartSelection
        ? l10n.scenariosChipServerSmart
        : l10n.scenariosChipServerLast;
  }

  /// Техническая подпись закреплённого канала или null для «Авто».
  String? channelLabel() {
    if (!hasPinnedNode) return null;
    final key = channelKey?.trim();
    if (key == null || key.isEmpty) return null;
    final protocol = NodeChannelKey.protocolOf(key);
    if (protocol == null) return null;
    return NodeChannelKey.label(protocol, NodeChannelKey.transportOf(key));
  }

  String _customTitle(AppLocalizations l10n) {
    final name = customName?.trim();
    return name == null || name.isEmpty
        ? l10n.scenariosCustomFallbackTitle
        : name;
  }
}
