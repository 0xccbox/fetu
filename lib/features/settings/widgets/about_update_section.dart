import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import '../services/app_update_checker.dart';
import 'about_link_launcher.dart';
import 'settings_card.dart';
import 'settings_row.dart';

/// Строки обновлений в группе «О приложении»: проверка версии со статусом
/// и, если есть новая версия, отдельная строка загрузки.
class AboutUpdateSection extends StatelessWidget {
  /// Создаёт блок поверх [controller]; [divider] разделяет строки.
  const AboutUpdateSection({
    super.key,
    required this.controller,
    required this.divider,
  });

  /// Контроллер проверки обновлений.
  final AppUpdateController controller;

  /// Разделитель между проверкой и строкой загрузки.
  final Widget divider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (AppConstants.playBuild) {
      return SettingsRow(
        leading: const SettingsIconBadge(icon: Icons.system_update_outlined),
        title: l10n.settingsUpdateOpenPlay,
        onTap: () => openExternalHttps(AppConstants.playStoreUrl),
      );
    }
    final brightness = Theme.of(context).brightness;
    final brand = AppColors.brandFor(brightness);
    final errorColor = AppColors.errorFor(brightness);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final result = controller.result;
        final checking = controller.isChecking;
        final available = result.status == AppUpdateStatus.available;
        final (statusText, statusColor) = switch (result.status) {
          AppUpdateStatus.idle => (
              l10n.settingsVersion(AppVersionResolver.fullVersion),
              null,
            ),
          AppUpdateStatus.checking => (l10n.settingsUpdateChecking, null),
          AppUpdateStatus.upToDate => (l10n.settingsUpdateUpToDate, brand),
          AppUpdateStatus.available => (
              l10n.settingsUpdateAvailable(result.latestVersion ?? ''),
              brand,
            ),
          AppUpdateStatus.error => (l10n.settingsUpdateError, errorColor),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SettingsRow(
              leading: SettingsIconBadge(
                icon: Icons.system_update_outlined,
                active: available,
              ),
              title: l10n.settingsUpdateCheckButton,
              subtitle: statusText,
              subtitleColor: statusColor,
              enabled: !checking,
              trailing: checking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: checking ? null : controller.checkNow,
            ),
            if (available) ...[
              divider,
              SettingsRow(
                leading: const SettingsIconBadge(
                  icon: Icons.download_rounded,
                  active: true,
                ),
                title: l10n.settingsUpdateDownload,
                onTap: () => openExternalHttps(
                  result.releaseUrl ?? AppConstants.latestReleaseWebUrl,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
