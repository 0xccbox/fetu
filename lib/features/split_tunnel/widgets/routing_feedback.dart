import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/split_tunnel_controller.dart';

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
