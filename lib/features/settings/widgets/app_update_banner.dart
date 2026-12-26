import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import 'app_update_sheet.dart';

/// Ненавязчивая карточка уведомления о выходе новой версии приложения.
///
/// Живёт в нижней зоне главного экрана, не перекрывая список серверов и не
/// конкурируя с баннерами безопасности. Нажатие на «Обновить» открывает
/// шторку с версией и переходом к официальной загрузке; крестик скрывает
/// уведомление только для этой версии.
class AppUpdateBanner extends StatelessWidget {
  /// Создаёт баннер обновления.
  const AppUpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppUpdateController?>();
    if (controller == null) return const SizedBox.shrink();

    final duration = AppMotion.resolve(context, AppMotion.medium);
    final show = controller.shouldShowBanner;
    final version = controller.result.latestVersion ?? '';
    final verified = controller.isSignatureVerified;

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.enterCurve,
      switchOutCurve: AppMotion.exitCurve,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: show
          ? _BannerBody(
              key: ValueKey('update-banner-$version'),
              version: version,
              verified: verified,
              onUpdate: () => showAppUpdateSheet(context, controller),
              onDismiss: controller.dismissBanner,
            )
          : const SizedBox.shrink(key: ValueKey('update-banner-empty')),
    );
  }
}

class _BannerBody extends StatelessWidget {
  const _BannerBody({
    super.key,
    required this.version,
    required this.verified,
    required this.onUpdate,
    required this.onDismiss,
  });

  final String version;
  final bool verified;
  final VoidCallback onUpdate;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = context.palette;
    final brand = AppColors.brandFor(brightness);
    final surface = Color.alphaBlend(
      brand.withValues(alpha: isDark ? 0.14 : 0.08),
      palette.surface,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final compactWidth = MediaQuery.sizeOf(context).width < 400;
    final stackAction = compactWidth || textScale > 1.2;

    final badge = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: brand.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.system_update_rounded, size: 20, color: brand),
    );

    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.updateBannerTitle(version),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.labelMedium.copyWith(
            color: palette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (verified) ...[
              Icon(Icons.verified_outlined, size: 13, color: brand),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                verified
                    ? l10n.updateBannerSubtitleVerified
                    : l10n.updateBannerSubtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final actionButton = FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      borderColor: palette.textPrimary,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: AppColors.onBrandFor(brightness),
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: AppTypography.labelMedium.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ).copyWith(
          side: const WidgetStatePropertyAll(BorderSide.none),
        ),
        onPressed: onUpdate,
        child: Text(l10n.updateBannerAction),
      ),
    );

    final closeButton = FocusHighlightBox(
      borderRadius: BorderRadius.circular(24),
      child: IconButton(
        style: const ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide.none),
        ),
        icon: Icon(Icons.close_rounded, size: 20, color: palette.textSecondary),
        tooltip: l10n.updateBannerDismiss,
        onPressed: onDismiss,
      ),
    );

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: brand.withValues(alpha: 0.35)),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.shadowSoft,
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
                  child: stackAction
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                badge,
                                const SizedBox(width: 12),
                                Expanded(child: copy),
                                closeButton,
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                0,
                                10,
                                10,
                                2,
                              ),
                              child: actionButton,
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            badge,
                            const SizedBox(width: 12),
                            Expanded(child: copy),
                            const SizedBox(width: 8),
                            actionButton,
                            closeButton,
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
