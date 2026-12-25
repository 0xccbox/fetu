import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';

/// Показывает локализованную ошибку контроллера, если она есть.
void showRoutingErrorIfAny(
  BuildContext context,
  SplitTunnelController controller,
) {
  final l10n = AppLocalizations.of(context)!;
  final code = controller.errorCode;
  if (code == null) return;
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: UxTerminologyTranslator.splitTunnelErrorLabel(l10n, code),
      tone: AppNoticeTone.error,
    ),
  );
}

/// Короткое подтверждение «Добавлено: …».
void showRoutingAdded(BuildContext context, String target) {
  final l10n = AppLocalizations.of(context)!;
  AppNoticeHost.show(
    context,
    AppNoticeData(message: l10n.routingQuickAdded(target)),
  );
}

/// Применяет изменение и показывает ошибку, если контроллер её вернул.
Future<void> applyRoutingChange(
  BuildContext context,
  SplitTunnelController controller,
  Future<void> Function() change,
) async {
  await change();
  if (context.mounted) showRoutingErrorIfAny(context, controller);
}

/// Применяет новый режим маршрутизации без дублирующего всплывающего окна:
/// выбранная карточка сразу подсвечивается, а напоминание про открытые
/// страницы показывается тихой строкой на экране при включённом VPN.
Future<void> applyRoutingModeChange(
  BuildContext context,
  SplitTunnelController controller,
  RoutingMode mode,
) async {
  final changed = controller.mode != mode;
  final request = controller.routingModeRevision + 1;
  // Отклик на палец — сразу по тапу, а не после сохранения и reload ядра.
  if (changed) unawaited(HapticFeedback.selectionClick());
  await controller.setRoutingMode(mode);
  if (!context.mounted) return;
  if (controller.routingModeRevision != request) return;
  if (controller.errorCode != null) {
    showRoutingErrorIfAny(context, controller);
  }
}
