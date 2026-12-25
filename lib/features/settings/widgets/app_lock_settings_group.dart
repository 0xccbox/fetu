import 'dart:async';

import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/widgets/pin_setup_sheet.dart';
import 'package:fetu/features/settings/widgets/settings_card.dart';
import 'package:fetu/features/settings/widgets/settings_group.dart';
import 'package:fetu/features/settings/widgets/settings_row.dart';
import 'package:fetu/features/settings/widgets/settings_value_pill.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Группа «Защита приложения»: PIN на вход и скрытие превью в недавних.
class AppLockSettingsGroup extends StatelessWidget {
  /// Создаёт группу.
  const AppLockSettingsGroup({super.key, required this.divider});

  /// Разделитель строк группы.
  final Widget divider;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppLockController?>();
    if (controller == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final settings = controller.settings;
    final isAndroid = PlatformCapabilities.current().supportsSensitiveContent;
    final subtitle = switch ((settings.enabled, settings.mode)) {
      (false, _) => l10n.appLockEntrySubtitleOff,
      (true, AppLockMode.deviceAuth) => l10n.appLockEntrySubtitleDevice,
      (true, AppLockMode.pin) when settings.biometricWithPin =>
        l10n.appLockEntrySubtitlePinAndBio,
      (true, AppLockMode.pin) => l10n.appLockEntrySubtitlePin,
    };
    final entryIcon =
        settings.enabled && settings.mode == AppLockMode.deviceAuth
            ? Icons.fingerprint_rounded
            : Icons.pin_outlined;
    return SettingsGroup(
      icon: Icons.lock_outline_rounded,
      title: l10n.appLockGroupTitle,
      summary: settings.enabled ? l10n.appLockOn : l10n.appLockOff,
      divider: divider,
      rows: [
        SettingsRow(
          leading: SettingsIconBadge(icon: entryIcon),
          title: l10n.appLockEntryTitle,
          subtitle: subtitle,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: SettingsValuePill(
                label: settings.enabled ? l10n.appLockOn : l10n.appLockOff,
                icon: Icons.chevron_right_rounded,
                active: settings.enabled,
              ),
            ),
          ),
          onTap: () => unawaited(showPinSetupSheet(context)),
        ),
        if (isAndroid) ...[
          divider,
          SettingsRow(
            leading: const SettingsIconBadge(
              icon: Icons.visibility_off_outlined,
            ),
            title: l10n.appLockHideRecentsTitle,
            subtitle: l10n.appLockHideRecentsSubtitle,
            toggled: settings.hideInRecents,
            trailing: ExcludeFocus(
              child: ExcludeSemantics(
                child: AppSwitch(
                  value: settings.hideInRecents,
                  onChanged: (value) =>
                      unawaited(controller.setHideInRecents(value)),
                ),
              ),
            ),
            onTap: () => unawaited(
              controller.setHideInRecents(!settings.hideInRecents),
            ),
          ),
        ],
      ],
    );
  }
}
