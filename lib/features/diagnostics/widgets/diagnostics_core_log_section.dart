import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/diagnostics_controller.dart';
import 'core_log_labels.dart';
import 'core_log_row.dart';
import 'diagnostics_section.dart';

/// Журнал обезличенных событий запуска, туннеля и ядра.
///
/// Кнопки «Обновить» и «Копировать» стоят над списком и видны сразу.
/// Сначала показываются последние записи, остальные — по кнопке, без стены
/// моноширинного текста.
class DiagnosticsCoreLogSection extends StatelessWidget {
  /// Создаёт секцию журнала.
  const DiagnosticsCoreLogSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = context.watch<DiagnosticsController>();
    final warnings = controller.startupWarnings;
    final nativeLogs = controller.nativeCoreLogs;
    final eventEntries = controller.eventEntries;

    // Основная лента — события с временем; строки ядра без отметки времени
    // идут следом. Так поток сырых строк ядра не вытесняет из превью события
    // туннеля, failover и запуска.
    final rows = <Widget>[
      for (final entry in eventEntries.reversed) _eventRow(l10n, entry),
      for (final code in nativeLogs.reversed) _nativeRow(l10n, code),
    ];
    final total = rows.length;
    const limit = DiagnosticsConstants.logPreviewCount;
    final preview = total > limit ? rows.sublist(0, limit) : rows;
    final rest = total > limit ? rows.sublist(limit) : const <Widget>[];
    final divider = Divider(
      height: 1,
      indent: 12,
      endIndent: 12,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DiagnosticsSectionHeader(
          l10n.diagnosticsCoreLogSection,
          subtitle: l10n.diagnosticsCoreLogSubtitle,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DiagnosticsActionBar(
                first: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: controller.isLoadingLogs
                      ? null
                      : controller.refreshCoreLogs,
                  child: DiagnosticsButtonLabel(
                    icon: Icons.refresh_rounded,
                    label: l10n.diagnosticsCoreLogRefresh,
                    busy: controller.isLoadingLogs,
                  ),
                ),
                second: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: rows.isEmpty
                      ? null
                      : () => _copyLogs(
                            context,
                            l10n,
                            controller.formattedLogLines.join('\n'),
                          ),
                  child: DiagnosticsButtonLabel(
                    icon: Icons.copy_rounded,
                    label: l10n.diagnosticsCoreLogCopy,
                  ),
                ),
              ),
              if (warnings.isNotEmpty) ...[
                const SizedBox(height: 12),
                _StartupWarningsBanner(warnings: warnings),
              ],
              const SizedBox(height: 12),
              DiagnosticsWell(
                padding: EdgeInsets.zero,
                child: rows.isEmpty
                    ? _EmptyLog(l10n: l10n)
                    : Column(
                        children: [
                          for (var i = 0; i < preview.length; i++) ...[
                            if (i > 0) divider,
                            preview[i],
                          ],
                          if (rest.isNotEmpty) ...[
                            divider,
                            DiagnosticsDisclosure(
                              label: l10n.diagnosticsLogShowAll(total),
                              expandedLabel: l10n.diagnosticsLogCollapse,
                              child: Column(
                                children: [
                                  for (final row in rest) ...[
                                    divider,
                                    row,
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _nativeRow(AppLocalizations l10n, String code) {
    final level = CoreEventLog.coreLineLevel(code);
    return CoreLogRow(
      level: level,
      title: CoreLogLabels.message(l10n, code),
      meta: '${CoreLogLabels.level(l10n, level)} · '
          '${l10n.diagnosticsSourceCore}',
    );
  }

  static Widget _eventRow(AppLocalizations l10n, CoreLogEntry entry) {
    return CoreLogRow(
      level: entry.level,
      title: CoreLogLabels.message(l10n, entry.message),
      meta: '${CoreLogLabels.level(l10n, entry.level)} · '
          '${CoreLogLabels.source(l10n, entry.source)} · '
          '${CoreLogLabels.clock(entry.timestamp)}',
    );
  }

  Future<void> _copyLogs(
    BuildContext context,
    AppLocalizations l10n,
    String text,
  ) async {
    await copySensitiveText(text);
    if (!context.mounted) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.diagnosticsCoreLogCopied,
        icon: Icons.copy_rounded,
      ),
    );
  }
}

class _EmptyLog extends StatelessWidget {
  const _EmptyLog({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: Row(
        children: [
          Icon(
            Icons.history_toggle_off_rounded,
            size: 20,
            color: context.palette.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.diagnosticsCoreLogEmpty,
              style: AppTypography.bodySmall.copyWith(
                color: context.palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartupWarningsBanner extends StatelessWidget {
  const _StartupWarningsBanner({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final warnColor = AppColors.warningFor(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warnColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: warnColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: warnColor),
          const SizedBox(width: 8),
          Expanded(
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
                  warnings.join(', '),
                  style: AppTypography.caption.copyWith(color: warnColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
