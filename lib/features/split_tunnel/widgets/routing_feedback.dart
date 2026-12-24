import 'dart:async';

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import 'rule_l10n.dart';

/// Показывает локализованную ошибку контроллера, если она есть.
void showRoutingErrorIfAny(
  BuildContext context,
  SplitTunnelController controller,
) {
  final l10n = AppLocalizations.of(context)!;
  final code = controller.errorCode;
  if (code == null) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content:
            Text(UxTerminologyTranslator.splitTunnelErrorLabel(l10n, code)),
      ),
    );
}

/// Короткое подтверждение «Добавлено: …».
void showRoutingAdded(BuildContext context, String target) {
  final l10n = AppLocalizations.of(context)!;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.routingQuickAdded(target))));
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

/// Применяет новый режим маршрутизации и коротко подтверждает результат.
///
/// На подключённом VPN напоминает обновить уже открытые страницы и
/// приложения: живой reload применяет правила к новым соединениям, а
/// загруженная страница может остаться со старым ответом.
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
  // Пока шёл reload, пользователь мог выбрать другой режим: его подтверждение
  // покажет следующий вызов, а устаревшее не должно вводить в заблуждение.
  if (controller.routingModeRevision != request) return;
  if (controller.errorCode != null) {
    showRoutingErrorIfAny(context, controller);
    return;
  }
  if (!changed) return;
  final l10n = AppLocalizations.of(context)!;
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: l10n.routingModeEnabledNotice(mode.title(l10n)),
      detail: controller.isVpnActive ? l10n.routingModeRefreshHint : null,
    ),
  );
}
