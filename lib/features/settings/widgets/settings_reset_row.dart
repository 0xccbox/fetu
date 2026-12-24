import 'package:material_ui/material_ui.dart';

import '../../../../core/di/modules/app_reset_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'settings_row.dart';

/// Строка «Полный сброс приложения» внутри группы «Система».
///
/// Отдельной карточки в самом низу настроек больше нет: сброс — системная
/// операция и живёт среди остальных системных пунктов. Красный бейдж и капсула
/// «Сбросить» сохраняют предупреждающий вид, а подтверждение — обязательное.
class SettingsResetRow extends StatelessWidget {
  /// Создаёт строку сброса поверх [coordinator].
  const SettingsResetRow({super.key, required this.coordinator});

  /// Координатор полного сброса приложения.
  final AppResetCoordinator coordinator;

  Future<void> _confirmAndReset(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final dangerColor = AppColors.errorFor(brightness);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsResetConfirmTitle),
        content: Text(l10n.settingsResetConfirmBody),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: dangerColor),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsResetConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final ok = await coordinator.resetAll();
    if (!context.mounted) return;
    if (ok) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.settingsResetFailedMessage)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final danger = AppColors.errorFor(theme.brightness);

    return ListenableBuilder(
      listenable: coordinator,
      builder: (context, _) {
        final busy = coordinator.isResetting;
        return SettingsRow(
          leading: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.restart_alt_rounded,
              color: danger,
              size: 18,
            ),
          ),
          title: l10n.settingsResetTitle,
          subtitle: l10n.settingsResetSubtitle,
          enabled: !busy,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.settingsResetButton,
                        style: AppTypography.caption.copyWith(
                          color: danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            ),
          ),
          onTap: busy ? null : () => _confirmAndReset(context),
        );
      },
    );
  }
}
