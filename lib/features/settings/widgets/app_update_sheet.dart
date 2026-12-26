import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import 'about_link_launcher.dart';

/// Открывает компактную шторку обновления с переходом версий и статусом подписи.
Future<void> showAppUpdateSheet(
  BuildContext context,
  AppUpdateController controller,
) {
  final palette = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surface,
    barrierColor: AppColors.overlay,
    constraints: const BoxConstraints(maxWidth: 460),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => AppUpdateSheet(controller: controller),
  );
}

/// Шторка подтверждения перехода к официальной загрузке новой версии Fetu.
class AppUpdateSheet extends StatelessWidget {
  /// Создаёт шторку поверх [controller].
  const AppUpdateSheet({super.key, required this.controller});

  /// Контроллер состояния обновления.
  final AppUpdateController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = context.palette;
    final brand = AppColors.brandFor(brightness);
    final currentVersion = AppVersionResolver.version;
    final nextVersion = controller.result.latestVersion ?? '';
    final verified = controller.isSignatureVerified;
    final radius = BorderRadius.circular(14);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.textSecondary.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.brandContainerDark
                    : AppColors.brandContainerLight,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: brand.withValues(alpha: 0.28)),
              ),
              child: Icon(Icons.system_update_rounded, size: 28, color: brand),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.updateSheetTitle,
              textAlign: TextAlign.center,
              style: AppTypography.h3.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (nextVersion.isNotEmpty) ...[
              const SizedBox(height: 12),
              _VersionTransition(
                from: currentVersion,
                to: nextVersion,
                brand: brand,
              ),
            ],
            const SizedBox(height: 14),
            Text(
              l10n.updateSheetBody,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(
                color: palette.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            if (verified)
              _StatusNote(
                icon: Icons.verified_outlined,
                color: brand,
                text: l10n.updateSheetVerifiedBadge,
              )
            else
              _StatusNote(
                icon: Icons.info_outline_rounded,
                color: palette.textSecondary,
                text: l10n.updateSheetFallbackNote,
              ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FocusHighlightBox(
                borderRadius: radius,
                borderColor: palette.textPrimary,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: brand,
                    foregroundColor: AppColors.onBrandFor(brightness),
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(borderRadius: radius),
                    textStyle: AppTypography.labelLarge.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ).copyWith(
                    side: const WidgetStatePropertyAll(BorderSide.none),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 20),
                  label: Text(l10n.settingsUpdateDownload),
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(openExternalHttps(controller.downloadUrl));
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FocusHighlightBox(
                borderRadius: radius,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: palette.textSecondary,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(borderRadius: radius),
                    textStyle: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ).copyWith(
                    side: const WidgetStatePropertyAll(BorderSide.none),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(controller.dismissBanner());
                  },
                  child: Text(l10n.updateSheetLater),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VersionTransition extends StatelessWidget {
  const _VersionTransition({
    required this.from,
    required this.to,
    required this.brand,
  });

  final String from;
  final String to;
  final Color brand;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              from,
              style: AppTypography.monoSmall.copyWith(
                color: palette.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Icon(
          Icons.arrow_forward_rounded,
          size: 16,
          color: palette.textSecondary,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: brand.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: brand.withValues(alpha: 0.3)),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              to,
              style: AppTypography.monoSmall.copyWith(
                color: brand,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusNote extends StatelessWidget {
  const _StatusNote({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
