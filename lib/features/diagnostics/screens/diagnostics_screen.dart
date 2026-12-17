import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/layout/adaptive_body.dart';
import '../../../design_system/theme/app_palette.dart';
import '../../../design_system/typography/app_typography.dart';
import '../controllers/diagnostics_controller.dart';
import '../widgets/diagnostics_body.dart';

/// Экран диагностики: проверка соединения, состояние туннеля и отчёт.
///
/// Телеметрия показывает человекочитаемые метрики и технические детали
/// рядом (протокол — понятным именем и точным названием).
class DiagnosticsScreen extends StatefulWidget {
  /// Создаёт экран диагностики.
  const DiagnosticsScreen({super.key});

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DiagnosticsController>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textPrimary = context.palette.textPrimary;

    return SensitiveContent(
      child: Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          backgroundColor: context.palette.background,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            l10n.diagnosticsTitle,
            style: AppTypography.h3.copyWith(color: textPrimary),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: l10n.reportRefresh,
              onPressed: context.read<DiagnosticsController>().refresh,
            ),
          ],
        ),
        body: const SafeArea(
          child: AdaptiveBody(child: DiagnosticsBody()),
        ),
      ),
    );
  }
}
