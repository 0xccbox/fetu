import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import '../services/app_update_checker.dart';
import 'about_link_launcher.dart';

/// Блок обновлений в шторке «О приложении»: строка проверки со статусом
/// и, если есть новая версия, строка «Скачать обновление».
class AboutUpdateSection extends StatelessWidget {
  /// Создаёт блок поверх [controller].
  const AboutUpdateSection({super.key, required this.controller});

  /// Контроллер проверки обновлений.
  final AppUpdateController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (AppConstants.playBuild) {
      return PopoverTile.action(
        icon: Icons.system_update_outlined,
        title: l10n.settingsUpdateOpenPlay,
        autofocus: true,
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
        final (statusText, statusColor) = switch (result.status) {
          AppUpdateStatus.idle => (null, null),
          AppUpdateStatus.checking => (l10n.settingsUpdateChecking, null),
          AppUpdateStatus.upToDate => (l10n.settingsUpdateUpToDate, brand),
          AppUpdateStatus.available => (
              l10n.settingsUpdateAvailable(result.latestVersion ?? ''),
              brand,
            ),
          AppUpdateStatus.error => (l10n.settingsUpdateError, errorColor),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PopoverTile.action(
              icon: Icons.system_update_outlined,
              title: l10n.settingsUpdateCheckButton,
              hint: statusText,
              hintColor: statusColor,
              busy: checking,
              autofocus: true,
              onTap: checking ? null : controller.checkNow,
            ),
            if (result.status == AppUpdateStatus.available)
              PopoverTile.action(
                icon: Icons.download_rounded,
                title: l10n.settingsUpdateDownload,
                onTap: () => openExternalHttps(
                  result.releaseUrl ?? AppConstants.latestReleaseWebUrl,
                ),
              ),
          ],
        );
      },
    );
  }
}
