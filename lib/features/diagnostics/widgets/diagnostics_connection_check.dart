import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/diagnostics_controller.dart';
import 'diagnostics_section.dart';

/// Проверка соединения через активный VPN (Real-Delay) — главное действие
/// диагностики. Всегда первая и самая заметная часть раскрытой группы.
class DiagnosticsConnectionCheck extends StatelessWidget {
  /// Создаёт блок проверки соединения.
  const DiagnosticsConnectionCheck({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final palette = context.palette;
    final controller = context.watch<DiagnosticsController>();

    final active = controller.isTunnelActive;
    final probing = controller.isProbing;
    final delay = controller.realDelayMs;
    final failed = controller.lastProbeFailed;
    final brand = AppColors.brandFor(theme.brightness);
    final errorColor = AppColors.errorFor(theme.brightness);
    final neutral = theme.colorScheme.onSurface.withValues(alpha: 0.07);
    final showResult = active && !probing && !failed && delay != null;
    final showFailure = active && !probing && failed;
    final showChip = active && !probing && delay != null;

    final (Color iconColor, String statusText, Color statusColor) = switch ((
      active,
      probing,
      showResult,
      failed,
    )) {
      (_, true, _, _) => (
          brand,
          l10n.realDelayProbing,
          palette.textSecondary,
        ),
      (true, false, true, _) => (
          brand,
          l10n.realDelaySuccess,
          palette.textSecondary,
        ),
      (true, false, false, true) => (
          errorColor,
          l10n.realDelayFailed,
          errorColor,
        ),
      (true, false, false, false) => (
          theme.colorScheme.onSurfaceVariant,
          l10n.realDelayReady,
          palette.textSecondary,
        ),
      (false, false, _, _) => (
          theme.colorScheme.onSurfaceVariant,
          l10n.realDelayNoTunnel,
          palette.textSecondary,
        ),
    };

    final badgeColor = showFailure
        ? errorColor.withValues(alpha: 0.12)
        : showResult
            ? brand.withValues(alpha: 0.14)
            : neutral;

    final leadingIcon = showFailure
        ? Icons.warning_amber_rounded
        : showResult
            ? Icons.check_circle_rounded
            : Icons.speed_rounded;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DiagnosticsWell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.standard),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: probing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(leadingIcon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.realDelaySectionTitle,
                        style: AppTypography.labelLarge.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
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
                if (showChip) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: brand.withValues(alpha: 0.14),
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
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: (active && !probing)
                        ? controller.measureRealDelay
                        : null,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Icon(
                          showChip
                              ? Icons.refresh_rounded
                              : Icons.play_arrow_rounded,
                          size: 18,
                        ),
                        Text(
                          showChip
                              ? l10n.realDelayRecheck
                              : l10n.realDelayMeasure,
                        ),
                      ],
                    ),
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
