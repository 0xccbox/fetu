import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/diagnostics_controller.dart';
import '../services/diagnostic_report_formatter.dart';
import 'diagnostics_section.dart';

/// Отчёт для поддержки: кнопки действий всегда сверху, а длинный текст
/// открывается по желанию и прокручивается внутри ограниченной области.
class DiagnosticsReportSection extends StatelessWidget {
  /// Создаёт секцию отчёта.
  const DiagnosticsReportSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final controller = context.watch<DiagnosticsController>();
    final report = controller.report;

    final reportText = report == null
        ? ''
        : DiagnosticReportFormatter.format(
            l10n,
            report,
            coreLogLines: controller.formattedLogLines,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DiagnosticsSectionHeader(l10n.reportSection),
        DiagnosticsWell(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.reportNote,
                style: AppTypography.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              DiagnosticsActionBar(
                first: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: report == null
                      ? null
                      : () => _copyReport(context, l10n, reportText),
                  child: DiagnosticsButtonLabel(
                    icon: Icons.copy_rounded,
                    label: l10n.reportCopy,
                  ),
                ),
                second: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: report == null
                      ? null
                      : () => _shareReport(context, l10n, reportText),
                  child: DiagnosticsButtonLabel(
                    icon: Icons.share_rounded,
                    label: l10n.reportShare,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              DiagnosticsDisclosure(
                label: l10n.diagnosticsReportShow,
                expandedLabel: l10n.diagnosticsReportHide,
                horizontalPadding: 0,
                child: Container(
                  margin: const EdgeInsets.only(top: 2, bottom: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.055),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.08),
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: DiagnosticsConstants.reportPreviewMaxHeight,
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: SelectableText(
                        reportText,
                        style: AppTypography.monoSmall.copyWith(
                          color: palette.textPrimary,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _shareReport(
    BuildContext context,
    AppLocalizations l10n,
    String text,
  ) async {
    try {
      await Share.share(text);
    } on Object {
      if (!context.mounted) return;
      // На Android TV/десктопе без почтового клиента системный share может
      // бросить исключение: не теряем отчёт, а копируем его в буфер.
      try {
        await _copyReport(context, l10n, text);
      } on Object {
        // Буфер тоже недоступен — молча не роняем экран диагностики.
      }
    }
  }

  Future<void> _copyReport(
    BuildContext context,
    AppLocalizations l10n,
    String text,
  ) async {
    await copySensitiveText(text);
    if (!context.mounted) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.reportCopied,
        icon: Icons.copy_rounded,
      ),
    );
  }
}
