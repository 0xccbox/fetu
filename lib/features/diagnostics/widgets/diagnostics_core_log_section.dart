import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../controllers/diagnostics_controller.dart';
import 'diagnostics_card.dart';

/// Секция обезличенного журнала событий запуска и ошибок ядра `sing-box`.
class DiagnosticsCoreLogSection extends StatelessWidget {
  /// Создаёт секцию лога ядра.
  const DiagnosticsCoreLogSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<DiagnosticsController>();
    final warnings = controller.startupWarnings;
    final logLines = controller.formattedLogLines;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final warnColor = isDark ? AppColors.statusError : AppColors.lightErrorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DiagnosticsSectionHeader(l10n.diagnosticsCoreLogSection),
        DiagnosticsCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (warnings.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: warnColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.diagnosticsStartupWarningsTitle,
                          style: AppTypography.labelSmall.copyWith(
                            color: warnColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          warnings.join('\n'),
                          style: AppTypography.monoSmall.copyWith(
                            color: warnColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceVariant.withOpacity(0.3)
                        : AppColors.lightSurfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.palette.border),
                  ),
                  child: logLines.isEmpty
                      ? Text(
                          l10n.diagnosticsCoreLogEmpty,
                          style: AppTypography.caption.copyWith(
                            color: context.palette.textSecondary,
                          ),
                        )
                      : SingleChildScrollView(
                          child: SelectableText(
                            logLines.join('\n'),
                            style: AppTypography.monoSmall.copyWith(
                              color: context.palette.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.diagnosticsCoreLogSubtitle,
                  style: AppTypography.caption.copyWith(
                    color: context.palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: controller.isLoadingLogs
                              ? null
                              : controller.refreshCoreLogs,
                          icon: controller.isLoadingLogs
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(l10n.diagnosticsCoreLogRefresh),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: logLines.isEmpty
                              ? null
                              : () => _copyLogs(
                                    context,
                                    l10n,
                                    logLines.join('\n'),
                                  ),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: Text(l10n.diagnosticsCoreLogCopy),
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

  Future<void> _copyLogs(
    BuildContext context,
    AppLocalizations l10n,
    String text,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.diagnosticsCoreLogCopied)));
  }
}
