import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/di/modules/connection_fix_coordinator.dart';
import '../../../core/di/modules/protection_template_controller.dart';
import '../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../servers/controllers/server_health_controller.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../controllers/connection_controller.dart';
import '../models/connection_error.dart';
import '../models/connection_metrics.dart';
import '../models/connection_state.dart' as vpn;
import 'connection_error_actions.dart';
import 'connection_fix_sheet.dart';
import 'connection_status_view.dart';
import 'protection_pause_offer.dart';
import 'protection_template_feedback.dart';
import 'server_health_actions.dart';
import 'status_dashboard_card.dart';

export 'home_header_geometry.dart';

/// Живой индикатор состояния: точка со свечением или янтарным «дыханием».
class StatusOrb extends StatefulWidget {
  /// Создаёт индикатор заданного тона и диаметра.
  const StatusOrb({super.key, required this.tone, this.size = 12});

  /// Смысловой тон индикатора.
  final StatusTone tone;

  /// Диаметр точки.
  final double size;

  @override
  State<StatusOrb> createState() => _StatusOrbState();
}

class _StatusOrbState extends State<StatusOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(StatusOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final animate = widget.tone == StatusTone.progress &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!animate && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.tone.color(Theme.of(context));
    final glow = widget.tone == StatusTone.on;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.slow),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(
              alpha: 0.55 + 0.45 * (1 - _pulse.value * 0.6),
            ),
            boxShadow: [
              if (glow)
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: widget.size * 1.2,
                  spreadRadius: widget.size * 0.12,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Круглый значок состояния: щит в тоне статуса или пульс при переходе.
/// Развёрнутая шапка: единый дашборд статуса и телеметрии.
class ConnectionStatusPanel extends StatelessWidget {
  /// Создаёт панель статуса.
  const ConnectionStatusPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final view = ConnectionStatusView.watch(context);
    // Без серверов подсказка «нажмите на сервер» бессмысленна — зовём добавить.
    final needsSubscription = context.select(
      (ProvidersController p) =>
          !p.all.any((c) => !c.isExpired && c.nodes.isNotEmpty),
    );
    final connection = context.read<ConnectionController>();
    final hasFix = context.select(
      (ConnectionFixCoordinator? coordinator) => coordinator != null,
    );
    final hasHealthCheck = context.select(
      (ServerHealthController? controller) => controller != null,
    );
    final canRetry = context.select<ConnectionController, bool>(
      (c) => c.canRetryLastConnection,
    );
    final canFix = context.select<ConnectionController, bool>(
      (c) => c.canStartConnectionFix,
    );
    final fixBusy = context.select(
      (ConnectionFixCoordinator? coordinator) =>
          coordinator?.isRunning ?? false,
    );
    final strict = context.read<StrictIsolationCoordinator?>();
    final mismatch = context.select(
      (StrictIsolationCoordinator? s) => s?.ipMismatch,
    );
    final hasIpMismatch = mismatch != null;
    final isKillSwitchHold =
        view.effectiveError == ConnectionError.killSwitchActive;
    final canUnlockKillSwitch = isKillSwitchHold && !hasIpMismatch;
    final templateCtrl = context.read<ProtectionTemplateController?>();
    final activeTemplate = context.select(
      (ProtectionTemplateController? c) => c?.active,
    );
    final pauseSpec = ProtectionPauseSpec.resolve(
      l10n,
      active: view.active,
      errorCode: view.effectiveError,
      mismatch: mismatch,
      canRetry: canRetry,
    );
    final onPausePrimary = pauseSpec == null
        ? null
        : pauseSpec.isMismatch && strict != null
            ? () => unawaited(strict.confirmNewExitAndReconnect())
            : canRetry
                ? () => unawaited(connection.retryLastConnection())
                : () => unawaited(connection.disconnectFromUser());
    final onPauseSecondary =
        pauseSpec == null || pauseSpec.secondaryLabel == null
            ? null
            : pauseSpec.isMismatch && strict != null
                ? () => unawaited(strict.dismissMismatchAndDisconnect())
                : () => unawaited(connection.disconnectFromUser());
    final offer = ConnectionErrorOffer.of(
      error: view.effectiveError,
      canRetry: canRetry,
      canDismiss: true,
      canFix: hasFix && canFix,
      canCheckServers: hasHealthCheck && !needsSubscription,
      canUnlockKillSwitch: canUnlockKillSwitch,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: StatusDashboardCard(
        view: view,
        needsSubscription: needsSubscription,
        onRetry: offer.retry
            ? () => unawaited(connection.retryLastConnection())
            : null,
        onDismissError: offer.dismiss ? connection.clearError : null,
        onFix: offer.fix
            ? () {
                final coordinator = context.read<ConnectionFixCoordinator?>();
                if (coordinator == null) return;
                unawaited(showConnectionFixSheet(context, coordinator));
              }
            : null,
        onCheckServers: offer.checkServers
            ? () => unawaited(checkServersAndShowResult(context))
            : null,
        onUnlockKillSwitch: offer.unlockKillSwitch
            ? () => unawaited(connection.disconnectFromUser())
            : null,
        onCancelConnecting: view.tone == StatusTone.progress &&
                (view.state == vpn.ConnectionState.connecting || view.preparing)
            ? () => unawaited(connection.cancelConnecting())
            : null,
        fixBusy: fixBusy,
        activeTemplate: activeTemplate,
        pauseMessage: pauseSpec?.message,
        pauseRoute: pauseSpec?.routeSummary,
        pausePrimaryLabel: pauseSpec?.primaryLabel,
        pausePrimaryIcon: pauseSpec?.primaryIcon,
        onPausePrimary: onPausePrimary,
        pauseSecondaryLabel: pauseSpec?.secondaryLabel,
        pauseSecondaryIcon: pauseSpec?.secondaryIcon,
        onPauseSecondary: onPauseSecondary,
        onSelectTemplate: templateCtrl == null
            ? null
            : (template) {
                unawaited(() async {
                  final result = await templateCtrl.select(template);
                  if (context.mounted &&
                      (result.changed ||
                          result.partial ||
                          result.selectiveEmpty)) {
                    showProtectionTemplateNotice(context, result);
                  }
                }());
              },
      ),
    );
  }
}

/// Компактная полоса при прокрутке: по центру одна тонкая капсула
/// «значок · статус · время» в стиле бейджа развёрнутого дашборда.
class CompactStatusBar extends StatelessWidget {
  /// Создаёт компактную полосу.
  const CompactStatusBar({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final view = ConnectionStatusView.watch(context);
    final tone = view.tone;
    // Активная сессия: та же карточка, что и в развёрнутом виде, но свёрнутая.
    if (view.active) return CollapsingStatusCard(view: view, t: 1);
    final failed = tone == StatusTone.error;
    final isWarning = view.isWarning;
    final warning = AppColors.warningFor(theme.brightness);
    final color = isWarning ? warning : tone.color(theme);
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);

    final icon = isWarning
        ? Icons.warning_amber_rounded
        : switch (tone) {
            StatusTone.on => Icons.verified_user_rounded,
            StatusTone.progress => Icons.sync_rounded,
            StatusTone.error => Icons.gpp_maybe_rounded,
            StatusTone.off => Icons.shield_outlined,
          };
    final fill = isWarning
        ? warning.withValues(alpha: isDark ? 0.12 : 0.08)
        : switch (tone) {
            StatusTone.on => brand.withValues(alpha: isDark ? 0.14 : 0.10),
            StatusTone.progress => brand.withValues(alpha: 0.08),
            StatusTone.error => scheme.error.withValues(alpha: 0.08),
            StatusTone.off => scheme.onSurface.withValues(alpha: 0.04),
          };
    final border = isWarning
        ? warning.withValues(alpha: 0.5)
        : switch (tone) {
            StatusTone.on => brand.withValues(alpha: isDark ? 0.65 : 0.72),
            StatusTone.progress => brand.withValues(alpha: 0.45),
            StatusTone.error => scheme.error.withValues(alpha: 0.5),
            StatusTone.off => scheme.outlineVariant.withValues(alpha: 0.45),
          };

    final title = AppAnimatedText(
      view.title(l10n),
      maxLines: 1,
      style: AppTypography.labelMedium.copyWith(
        fontWeight: FontWeight.w700,
        color: isWarning
            ? warning
            : failed
                ? scheme.error
                : scheme.onSurface,
      ),
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.medium),
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border, width: view.active ? 1.2 : 1.0),
          ),
          child: Semantics(
            liveRegion: true,
            container: true,
            child: failed
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 15, color: color),
                          const SizedBox(width: 7),
                          Flexible(child: title),
                        ],
                      ),
                      AppAnimatedText(
                        view.subtitle(l10n, withSpeed: false) ?? '',
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 15, color: color),
                      const SizedBox(width: 7),
                      Flexible(child: title),
                      if (view.active) ...[
                        const SizedBox(width: 10),
                        Container(
                          width: 1,
                          height: 12,
                          color: scheme.onSurface.withValues(alpha: 0.18),
                        ),
                        const SizedBox(width: 10),
                        AppAnimatedText(
                          ConnectionMetrics.formatDurationCompact(
                            view.duration,
                          ),
                          style: AppTypography.tabularNums.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
