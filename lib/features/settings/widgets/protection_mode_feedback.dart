import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';

/// Применяет «Полную защиту» и после успеха коротко подтверждает смену.
///
/// Показывает уведомление только если настройка действительно изменилась:
/// ошибка остаётся на прежних честных поверхностях, отменённый/недоступный
/// переключатель не выдаёт ложный успех. Новых системных уведомлений и
/// звуков не создаёт — это только спокойная подсказка внутри приложения.
Future<void> applyStrictIsolationWithNotice(
  BuildContext context,
  SettingsController settings, {
  required bool enabled,
  required bool tunnelActive,
  required Future<void> Function() change,
}) async {
  if (settings.strictIsolationEnabled == enabled) return;
  await change();
  if (!context.mounted) return;
  if (settings.strictIsolationEnabled != enabled) return;
  final l10n = AppLocalizations.of(context)!;
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: enabled
          ? l10n.strictIsolationStatusOkTitle
          : l10n.strictIsolationStatusOffTitle,
      detail: !enabled
          ? l10n.strictIsolationNoticeOffHint
          : tunnelActive
              ? l10n.strictIsolationToggleHint
              : l10n.strictIsolationNoticePendingHint,
      icon: enabled ? Icons.verified_user_rounded : Icons.shield_outlined,
    ),
  );
}
