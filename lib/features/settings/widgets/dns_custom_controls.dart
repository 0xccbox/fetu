import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';

/// Поле ввода для NextDNS Profile ID или собственного URL резолвера.
class DnsCustomInputBox extends StatelessWidget {
  /// Создаёт поле ввода DNS с кнопкой применения.
  const DnsCustomInputBox({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.onApply,
    this.errorText,
  });

  /// Контроллер редактируемого поля.
  final TextEditingController controller;

  /// Подпись поля.
  final String label;

  /// Пример значения внутри поля.
  final String hint;

  /// Текст ошибки валидации (если формат неверен).
  final String? errorText;

  /// Коллбэк применения введённого значения.
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = AppBreakpoints.isCompact(screenWidth) || textScale >= 1.4;
    final field = DpadSingleLineFieldScope(
      controller: controller,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => onApply(),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: errorText,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
    final applyButton = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: FilledButton(
        onPressed: onApply,
        child: Text(l10n.dnsCustomApply),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                field,
                const SizedBox(height: 8),
                applyButton,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: field),
                const SizedBox(width: 8),
                applyButton,
              ],
            ),
    );
  }
}
