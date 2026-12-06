import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/diagnostics_controller.dart';
import 'diagnostics_sheet.dart';

/// Открывает мини-окно диагностики рядом с [anchor].
///
/// Показывает последнюю задержку, позволяет измерить её на месте, а строка
/// «Подробный отчёт» открывает полную шторку с телеметрией.
Future<void> showDiagnosticsPopover(BuildContext anchor) async {
  anchor.read<DiagnosticsController>().refresh();
  final l10n = AppLocalizations.of(anchor)!;
  final openDetails = await showAnchoredPopover<bool>(
    anchor,
    title: l10n.diagnosticsTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(3),
    builder: (_) => const _DiagnosticsOptions(),
  );
  if (openDetails == true && anchor.mounted) {
    await showDiagnosticsSheet(anchor);
  }
}

/// Значение задержки, кнопка замера (со спиннером) и ссылка на полный отчёт.
class _DiagnosticsOptions extends StatelessWidget {
  const _DiagnosticsOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<DiagnosticsController>();
    final delay = controller.realDelayMs;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.info(
          icon: Icons.speed_rounded,
          title: l10n.realDelayTitle,
          value: delay == null
              ? l10n.telemetryNoValue
              : l10n.realDelayValue(delay),
          highlighted: delay != null,
          cascadeIndex: 0,
        ),
        PopoverTile.action(
          icon: Icons.refresh_rounded,
          title: l10n.realDelayMeasure,
          busy: controller.isProbing,
          cascadeIndex: 1,
          onTap: controller.isProbing ? null : controller.measureRealDelay,
        ),
        PopoverTile.action(
          icon: Icons.description_outlined,
          title: l10n.popoverMoreReport,
          cascadeIndex: 2,
          onTap: () => Navigator.pop<bool>(context, true),
        ),
      ],
    );
  }
}
