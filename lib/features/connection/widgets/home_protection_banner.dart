import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/captive_portal_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/connection_controller.dart';
import '../models/connection_error.dart';

/// Информационный и управляющий баннер безопасности на главном экране.
///
/// Показывает:
/// 1. Активную блокировку Kill Switch после сбоя туннеля с кнопкой разблокировки.
/// 2. Обнаружение Wi-Fi Captive Portal с 1-тап паузой / возвратом VPN.
class HomeProtectionBanner extends StatelessWidget {
  /// Создаёт баннер.
  const HomeProtectionBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final isKillSwitchHold = context.select<ConnectionController, bool>(
      (c) => c.errorCode == ConnectionError.killSwitchActive,
    );
    CaptivePortalCoordinator? captive;
    try {
      captive = context.watch<CaptivePortalCoordinator>();
    } catch (_) {}

    final showCaptive = captive != null &&
        (captive.isPortalDetected || captive.isPausedForLogin);

    if (!isKillSwitchHold && !showCaptive) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        children: [
          if (isKillSwitchHold)
            _AlertCard(
              icon: Icons.gpp_maybe_outlined,
              tint: AppColors.errorFor(brightness),
              title: l10n.killSwitchBannerTitle,
              subtitle: l10n.killSwitchBannerSubtitle,
              actionLabel: l10n.killSwitchBannerUnlockAction,
              onAction: () => context.read<ConnectionController>().disconnect(),
            ),
          if (isKillSwitchHold && showCaptive) const SizedBox(height: 8),
          if (showCaptive) _buildCaptiveCard(context, l10n, captive),
        ],
      ),
    );
  }

  Widget _buildCaptiveCard(
    BuildContext context,
    AppLocalizations l10n,
    CaptivePortalCoordinator captive,
  ) {
    final warningTint = AppColors.warningFor(Theme.of(context).brightness);
    final ssid = captive.portalSsid;
    final title = ssid != null && ssid.isNotEmpty
        ? l10n.captiveBannerNamedTitle(ssid)
        : l10n.captiveBannerTitle;

    if (captive.isPausedForLogin) {
      return _AlertCard(
        icon: Icons.wifi_lock_rounded,
        tint: warningTint,
        title: title,
        subtitle: l10n.captiveBannerSubtitlePaused,
        actionLabel: l10n.captiveBannerActionResume,
        onAction: () => captive.resumeVpnNow(),
        secondaryLabel: l10n.captiveBannerDismiss,
        onSecondary: captive.dismiss,
      );
    }

    return _AlertCard(
      icon: Icons.login_rounded,
      tint: warningTint,
      title: title,
      subtitle: captive.requiresExplicitConsent
          ? l10n.captiveBannerSubtitleKillSwitch
          : l10n.captiveBannerSubtitleNeedPause,
      actionLabel: l10n.captiveBannerActionPause,
      onAction: () => captive.pauseVpnForLogin(),
      secondaryLabel: l10n.captiveBannerDismiss,
      onSecondary: captive.dismiss,
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint.withOpacity(isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withOpacity(0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: tint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.labelMedium.copyWith(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: AppTypography.bodySmall.copyWith(
              color: context.palette.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonal(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                child: Text(actionLabel),
              ),
              if (secondaryLabel != null && onSecondary != null)
                TextButton(
                  onPressed: onSecondary,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  child: Text(secondaryLabel!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
