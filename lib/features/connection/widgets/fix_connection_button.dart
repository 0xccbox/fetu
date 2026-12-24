import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Кнопка «Починить»: запускает пошаговую попытку восстановить подключение.
///
/// Минимальная цель нажатия — 48×48 dp; во время починки показывает занятость
/// и не даёт запустить вторую починку поверх первой.
class FixConnectionButton extends StatelessWidget {
  /// Создаёт кнопку.
  const FixConnectionButton({
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  /// Запуск починки; `null` — кнопка недоступна.
  final VoidCallback? onPressed;

  /// Идёт ли починка прямо сейчас.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TextButton.icon(
      onPressed: busy ? null : onPressed,
      icon: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.build_outlined, size: 18),
      label: Text(l10n.homeFix),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    );
  }
}
