import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/app_reset_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'settings_card.dart';
import 'settings_row.dart';

/// Кнопка полного сброса приложения до состояния новой установки внизу настроек.
class SettingsResetSection extends StatelessWidget {
  /// Создаёт секцию сброса (скрыта, если [AppResetCoordinator] не зарегистрирован).
  const SettingsResetSection({super.key});

  Future<void> _confirmAndReset(
    BuildContext context,
    AppResetCoordinator coordinator,
  ) async {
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
    AppResetCoordinator? coordinator;
    try {
      coordinator = context.watch<AppResetCoordinator>();
    } catch (_) {}
    if (coordinator == null) return const SizedBox.shrink();

    final resetCtrl = coordinator;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final danger = AppColors.errorFor(theme.brightness);
    final busy = resetCtrl.isResetting;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SettingsCard(
        child: SettingsRow(
          leading: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: danger.withOpacity(0.12),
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
                        color: danger.withOpacity(0.12),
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
          onTap: busy ? null : () => _confirmAndReset(context, resetCtrl),
        ),
      ),
    );
  }
}
