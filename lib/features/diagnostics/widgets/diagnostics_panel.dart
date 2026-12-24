import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/diagnostics_controller.dart';
import 'diagnostics_connection_check.dart';
import 'diagnostics_core_log_section.dart';
import 'diagnostics_report_section.dart';
import 'diagnostics_telemetry_section.dart';

/// Содержимое раскрытой группы «Помощь и диагностика».
///
/// Порядок повторяет путь пользователя при проблеме: проверить соединение →
/// увидеть состояние → отправить отчёт → при необходимости открыть журнал.
/// При каждом раскрытии обновляет снимок и подтягивает свежие логи ядра.
class DiagnosticsPanel extends StatefulWidget {
  /// Создаёт панель диагностики.
  const DiagnosticsPanel({super.key});

  @override
  State<DiagnosticsPanel> createState() => _DiagnosticsPanelState();
}

class _DiagnosticsPanelState extends State<DiagnosticsPanel> {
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
    // Пока диагностика раскрыта, Android прячет её содержимое от скриншотов
    // и превью в списке недавних — так же, как прежние шторка и экран.
    return const FetuSensitiveContent(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DiagnosticsConnectionCheck(),
          DiagnosticsTelemetrySection(),
          DiagnosticsReportSection(),
          DiagnosticsCoreLogSection(),
          SizedBox(height: 10),
        ],
      ),
    );
  }
}
