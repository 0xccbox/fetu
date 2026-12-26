import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/captive_portal_coordinator.dart';
import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/connection_controller.dart';
import '../models/connection_error.dart';
import '../models/exit_network_identity.dart';
import 'connection_error_action_pill.dart';

/// Информационный и управляющий баннер безопасности на главном экране.
///
/// Показывает:
/// 1. Неожиданную смену выходного IP/страны в строгой изоляции (с подтверждением).
/// 2. Активную блокировку Kill Switch после сбоя туннеля с кнопкой разблокировки.
/// 3. Обнаружение Wi-Fi Captive Portal с 1-тап паузой / возвратом VPN.
class HomeProtectionBanner extends StatelessWidget {
  /// Создаёт баннер.
  ///
  /// [showGenericKillSwitch] позволяет скрыть общую карточку Kill Switch на
  /// экранах, где её уже показывает [StatusDashboardCard] (без дубля).
  const HomeProtectionBanner({
    super.key,
    this.showGenericKillSwitch = true,
    this.showProtectionPauses = true,
  });

  /// Показывать ли общую карточку Kill Switch при отсутствии смены выходного IP.
  final bool showGenericKillSwitch;

  /// Показывать ли паузы защиты (смену IP и Kill Switch). На главном экране
  /// они живут прямо внутри дашборда, чтобы не было двух карточек подряд.
  final bool showProtectionPauses;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final isKillSwitchHold = context.select<ConnectionController, bool>(
      (c) => c.errorCode == ConnectionError.killSwitchActive,
    );
    final insecureTls = context.select<ConnectionController, bool>(
      (c) => c.currentNode?.usesInsecureTls ?? false,
    );
    // Баннер перестраивается только при смене значимых полей координаторов,
    // а не на каждое их уведомление.
    StrictIsolationCoordinator? strict;
    ExitIpMismatch? mismatch;
    try {
      strict = context.read<StrictIsolationCoordinator>();
      mismatch = context.select<StrictIsolationCoordinator, ExitIpMismatch?>(
        (s) => s.ipMismatch,
      );
    } catch (_) {}
    CaptivePortalCoordinator? captive;
    _CaptiveSnapshot? captiveState;
    try {
      captive = context.read<CaptivePortalCoordinator>();
      captiveState =
          context.select<CaptivePortalCoordinator, _CaptiveSnapshot?>(
        (c) => (!c.isPortalDetected && !c.isPausedForLogin)
            ? null
            : _CaptiveSnapshot(
                paused: c.isPausedForLogin,
                ssid: c.portalSsid,
                systemLockdown: c.systemLockdownBlocksLogin,
                requiresConsent: c.requiresExplicitConsent,
              ),
      );
    } catch (_) {}

    final showMismatch = showProtectionPauses && mismatch != null;
    final showKillSwitchCard = showProtectionPauses &&
        showGenericKillSwitch &&
        isKillSwitchHold &&
        !showMismatch;
    final showCaptive = captiveState != null && captive != null;

    if (!showMismatch && !showKillSwitchCard && !showCaptive && !insecureTls) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        children: [
          if (showMismatch)
            _AlertCard(
              icon: Icons.verified_user_outlined,
              tint: AppColors.errorFor(brightness),
              title: l10n.strictIsolationMismatchTitle,
              subtitle: isKillSwitchHold
                  ? l10n.strictIsolationMismatchSubtitle(
                      '${mismatch.previous.countryCode} (${mismatch.previous.maskedIp})',
                      '${mismatch.current.countryCode} (${mismatch.current.maskedIp})',
                    )
                  : l10n.strictIsolationMismatchDisconnectedSubtitle(
                      '${mismatch.previous.countryCode} (${mismatch.previous.maskedIp})',
                      '${mismatch.current.countryCode} (${mismatch.current.maskedIp})',
                    ),
              actionLabel: l10n.strictIsolationConfirmNewExit,
              onAction: () => strict!.confirmNewExitAndReconnect(),
              secondaryLabel: isKillSwitchHold
                  ? l10n.killSwitchBannerUnlockAction
                  : l10n.strictIsolationDismissBanner,
              onSecondary: () => strict!.dismissMismatchAndDisconnect(),
            ),
          if (showKillSwitchCard)
            _AlertCard(
              icon: Icons.gpp_maybe_outlined,
              tint: AppColors.errorFor(brightness),
              title: l10n.killSwitchBannerTitle,
              subtitle: l10n.killSwitchBannerSubtitle,
              actionLabel: l10n.killSwitchBannerUnlockAction,
              onAction: () =>
                  context.read<ConnectionController>().disconnectFromUser(),
            ),
          if ((showMismatch || showKillSwitchCard) && showCaptive)
            const SizedBox(height: 8),
          if (showCaptive)
            _buildCaptiveCard(context, l10n, captive, captiveState),
          if ((showMismatch || showKillSwitchCard || showCaptive) &&
              insecureTls)
            const SizedBox(height: 8),
          if (insecureTls)
            _AlertCard(
              icon: Icons.lock_open_rounded,
              tint: AppColors.warningFor(brightness),
              title: l10n.insecureTlsBannerTitle,
              subtitle: l10n.insecureTlsBannerSubtitle,
            ),
        ],
      ),
    );
  }

  Widget _buildCaptiveCard(
    BuildContext context,
    AppLocalizations l10n,
    CaptivePortalCoordinator captive,
    _CaptiveSnapshot state,
  ) {
    final warningTint = AppColors.warningFor(Theme.of(context).brightness);
    final ssid = state.ssid;
    final title = ssid != null && ssid.isNotEmpty
        ? l10n.captiveBannerNamedTitle(ssid)
        : l10n.captiveBannerTitle;

    if (state.paused) {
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
      subtitle: state.systemLockdown
          ? l10n.captiveBannerSubtitleSystemLockdown
          : state.requiresConsent
              ? l10n.captiveBannerSubtitleKillSwitch
              : l10n.captiveBannerSubtitleNeedPause,
      actionLabel: state.systemLockdown
          ? l10n.captiveBannerActionVpnSettings
          : l10n.captiveBannerActionPause,
      onAction: () => captive.pauseVpnForLogin(),
      secondaryLabel: l10n.captiveBannerDismiss,
      onSecondary: captive.dismiss,
    );
  }
}

/// Значимые для баннера поля [CaptivePortalCoordinator].
@immutable
class _CaptiveSnapshot {
  const _CaptiveSnapshot({
    required this.paused,
    required this.ssid,
    required this.systemLockdown,
    required this.requiresConsent,
  });

  final bool paused;
  final String? ssid;
  final bool systemLockdown;
  final bool requiresConsent;

  @override
  bool operator ==(Object other) =>
      other is _CaptiveSnapshot &&
      other.paused == paused &&
      other.ssid == ssid &&
      other.systemLockdown == systemLockdown &&
      other.requiresConsent == requiresConsent;

  @override
  int get hashCode =>
      Object.hash(paused, ssid, systemLockdown, requiresConsent);
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: 0.55)),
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
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ConnectionErrorActionPill(
                  primary: true,
                  label: actionLabel!,
                  onPressed: onAction,
                ),
                if (secondaryLabel != null && onSecondary != null)
                  ConnectionErrorActionPill(
                    label: secondaryLabel!,
                    onPressed: onSecondary,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
