import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../controllers/diagnostics_controller.dart';
import '../services/diagnostic_report_formatter.dart';
import 'diagnostics_card.dart';

/// Секция текстового диагностического отчёта с кнопками копирования и шаринга.
class DiagnosticsReportSection extends StatelessWidget {
  /// Создаёт секцию отчёта.
  const DiagnosticsReportSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<DiagnosticsController>();
    final report = controller.report;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = context.palette.textSecondary;

    final reportText = report == null
        ? ''
        : DiagnosticReportFormatter.format(
            l10n,
            report,
            coreLogLines: controller.formattedLogLines,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiagnosticsSectionHeader(l10n.reportSection),
        DiagnosticsCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceVariant.withOpacity(0.3)
                        : AppColors.lightSurfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.palette.border),
                  ),
                  child: SelectableText(
                    reportText,
                    style: AppTypography.monoSmall.copyWith(
                      color: context.palette.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.reportNote,
                  style: AppTypography.caption.copyWith(color: textSecondary),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: report == null
                              ? null
                              : () => _copyReport(context, l10n, reportText),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: Text(l10n.reportCopy),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: report == null
                              ? null
                              : () => Share.share(reportText),
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: Text(l10n.reportShare),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyReport(
    BuildContext context,
    AppLocalizations l10n,
    String text,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.reportCopied)));
  }
}
