import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/motion/app_motion.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../controllers/diagnostics_controller.dart';
import 'diagnostics_card.dart';
import 'diagnostics_core_log_section.dart';
import 'diagnostics_report_section.dart';
import 'diagnostics_telemetry_section.dart';

/// Единое содержимое диагностики: проверка соединения, состояние туннеля и отчёт.
///
/// Используется как внутри нижней шторки [DiagnosticsSheet], так и на отдельном
/// экране [DiagnosticsScreen] (правило 33, без дублирования UI).
class DiagnosticsBody extends StatelessWidget {
  /// Создаёт прокручиваемое тело диагностики.
  const DiagnosticsBody({
    super.key,
    this.scrollController,
    this.padding = const EdgeInsets.only(top: 12, bottom: 32),
  });

  /// Опциональный контроллер прокрутки (для [DraggableScrollableSheet]).
  final ScrollController? scrollController;

  /// Внешние отступы списка.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: scrollController,
      padding: padding,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ConnectionCheckCard(),
          DiagnosticsTelemetrySection(),
          DiagnosticsReportSection(),
          DiagnosticsCoreLogSection(),
        ],
      ),
    );
  }
}

class _ConnectionCheckCard extends StatelessWidget {
  const _ConnectionCheckCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = context.watch<DiagnosticsController>();

    final active = controller.isTunnelActive;
    final probing = controller.isProbing;
    final delay = controller.realDelayMs;
    final failed = controller.lastProbeFailed;

    final brand = AppColors.brandFor(theme.brightness);
    final errorColor = theme.brightness == Brightness.dark
        ? AppColors.statusError
        : AppColors.lightErrorText;
    final scheme = theme.colorScheme;

    final (badgeBg, iconColor, statusText, statusColor) = switch ((
      active,
      probing,
      delay != null,
      failed,
    )) {
      (_, true, _, _) => (
          scheme.onSurface.withOpacity(0.06),
          brand,
          l10n.realDelayProbing,
          context.palette.textSecondary,
        ),
      (true, false, true, _) => (
          brand.withOpacity(0.14),
          brand,
          l10n.realDelayTitle,
          context.palette.textSecondary,
        ),
      (true, false, false, true) => (
          errorColor.withOpacity(0.12),
          errorColor,
          l10n.realDelayFailed,
          errorColor,
        ),
      (true, false, false, false) => (
          scheme.onSurface.withOpacity(0.06),
          scheme.onSurfaceVariant,
          l10n.realDelayReady,
          context.palette.textSecondary,
        ),
      (false, false, _, _) => (
          scheme.onSurface.withOpacity(0.06),
          scheme.onSurfaceVariant,
          l10n.realDelayNoTunnel,
          context.palette.textSecondary,
        ),
    };

    return DiagnosticsCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.standard),
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: probing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          failed
                              ? Icons.warning_amber_rounded
                              : Icons.speed_rounded,
                          color: iconColor,
                          size: 20,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.realDelaySectionTitle,
                        style: AppTypography.labelLarge.copyWith(
                          color: context.palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusText,
                        style: AppTypography.caption.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (delay != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: brand.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      l10n.realDelayValue(delay),
                      style: AppTypography.caption.copyWith(
                        color: brand,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                navigationMode: NavigationMode.directional,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.tonalIcon(
                  onPressed:
                      (active && !probing) ? controller.measureRealDelay : null,
                  icon: Icon(
                    delay != null
                        ? Icons.refresh_rounded
                        : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                  label: Text(
                    delay != null
                        ? l10n.realDelayRecheck
                        : l10n.realDelayMeasure,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
