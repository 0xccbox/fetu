import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import '../services/app_update_checker.dart';
import 'about_link_launcher.dart';
import 'settings_card.dart';
import 'settings_row.dart';

/// Отдельная строка-кнопка проверки обновлений на экране настроек.
///
/// Не прячется в раскрывающемся разделе: одно нажатие запускает проверку, а
/// если новая версия уже найдена — сразу открывает её загрузку.
class SettingsUpdateTile extends StatefulWidget {
  /// Создаёт строку обновлений.
  ///
  /// [playBuild] позволяет подменить канал сборки в тестах.
  const SettingsUpdateTile({
    super.key,
    this.playBuild = AppConstants.playBuild,
  });

  /// Признак сборки для Google Play (без обращения к GitHub).
  final bool playBuild;

  @override
  State<SettingsUpdateTile> createState() => _SettingsUpdateTileState();
}

class _SettingsUpdateTileState extends State<SettingsUpdateTile> {
  AppUpdateController? _ownedController;

  AppUpdateController _resolveController(BuildContext context) {
    final provided = context.watch<AppUpdateController?>();
    if (provided != null) return provided;
    return _ownedController ??=
        AppUpdateController(playBuild: widget.playBuild);
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (widget.playBuild) {
      return SettingsCard(
        child: SettingsRow(
          leading: const SettingsIconBadge(icon: Icons.system_update_outlined),
          title: l10n.settingsUpdateOpenPlay,
          onTap: () => openExternalHttps(AppConstants.playStoreUrl),
        ),
      );
    }

    final controller = _resolveController(context);
    final brightness = Theme.of(context).brightness;
    final brand = AppColors.brandFor(brightness);
    final errorColor = AppColors.errorFor(brightness);

    return SettingsCard(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final result = controller.result;
          final checking = controller.isChecking;
          final available = result.status == AppUpdateStatus.available;

          final (icon, iconActive) = switch (result.status) {
            AppUpdateStatus.available => (Icons.download_rounded, true),
            AppUpdateStatus.upToDate => (
                Icons.check_circle_outline_rounded,
                true,
              ),
            _ => (Icons.system_update_outlined, false),
          };
          final title = available
              ? l10n.settingsUpdateAvailable(result.latestVersion ?? '')
              : l10n.settingsUpdateCheckButton;
          final (subtitle, subtitleColor) = switch (result.status) {
            AppUpdateStatus.idle => (null, null),
            AppUpdateStatus.checking => (l10n.settingsUpdateChecking, null),
            AppUpdateStatus.upToDate => (l10n.settingsUpdateUpToDate, brand),
            AppUpdateStatus.available => (
                l10n.settingsUpdateTapToDownload,
                brand,
              ),
            AppUpdateStatus.error => (l10n.settingsUpdateError, errorColor),
          };

          final trailing = checking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : available
                  ? _UpdateActionPill(
                      label: l10n.settingsUpdateDownloadShort,
                      icon: Icons.download_rounded,
                      active: true,
                    )
                  : _UpdateActionPill(
                      label: result.status == AppUpdateStatus.error
                          ? l10n.settingsUpdateActionRetry
                          : l10n.settingsUpdateActionCheck,
                    );

          final row = SettingsRow(
            leading: SettingsIconBadge(icon: icon, active: iconActive),
            title: title,
            subtitle: subtitle,
            subtitleColor: subtitleColor,
            enabled: !checking,
            trailing: ExcludeFocus(
              child: ExcludeSemantics(child: trailing),
            ),
            onTap: checking
                ? null
                : available
                    ? () => openExternalHttps(controller.downloadUrl)
                    : controller.checkNow,
          );
          if (result.status != AppUpdateStatus.error) return row;
          // Подписанный список недоступен: версию не предлагаем, но даём
          // открыть официальную страницу релизов GitHub вручную.
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row,
              SettingsRow(
                leading: const SettingsIconBadge(
                  icon: Icons.open_in_new_rounded,
                ),
                title: l10n.settingsUpdateOpenReleases,
                onTap: () => openExternalHttps(
                  AppConstants.latestReleaseWebUrl,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UpdateActionPill extends StatelessWidget {
  const _UpdateActionPill({
    required this.label,
    this.icon,
    this.active = false,
  });

  final String label;
  final IconData? icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = active
        ? AppColors.brandFor(theme.brightness)
        : scheme.onSurface.withValues(alpha: 0.85);
    final maxPillWidth =
        (MediaQuery.sizeOf(context).width * 0.36).clamp(64.0, 160.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxPillWidth),
      child: AnimatedContainer(
        duration: AppMotion.resolve(context, AppMotion.standard),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? tint.withValues(alpha: 0.14)
              : scheme.onSurface.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: tint),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: tint,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
