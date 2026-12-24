import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ввод PIN цифровой клавиатурой: точки вместо цифр и экранный блок 0–9.
///
/// Работает с сенсорного экрана, пульта ТВ и клавиатуры; цель каждой кнопки —
/// не меньше 48×48 dp.
class PinPad extends StatelessWidget {
  /// Создаёт клавиатуру.
  const PinPad({
    super.key,
    required this.length,
    required this.onDigit,
    required this.onBackspace,
    this.enabled = true,
  });

  /// Сколько цифр уже введено.
  final int length;

  /// Нажатие цифры.
  final ValueChanged<String> onDigit;

  /// Стереть последнюю цифру.
  final VoidCallback onBackspace;

  /// Доступна ли клавиатура.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final filled = length.clamp(0, AppLockConstants.maxPinLength);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          label: l10n.appLockPinDigits(
            filled,
            AppLockConstants.maxPinLength,
          ),
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < AppLockConstants.maxPinLength; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: AnimatedContainer(
                    duration: AppMotion.resolve(context, AppMotion.fast),
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < filled
                          ? scheme.primary
                          : palette.textSecondary.withValues(alpha: 0.25),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _row(context, const ['1', '2', '3']),
        _row(context, const ['4', '5', '6']),
        _row(context, const ['7', '8', '9']),
        Row(
          children: [
            const Expanded(child: SizedBox(height: 56)),
            Expanded(child: _digitButton(context, '0')),
            Expanded(child: _backspaceButton(context, l10n)),
          ],
        ),
      ],
    );
  }

  Widget _row(BuildContext context, List<String> digits) => Row(
        children: [
          for (final digit in digits)
            Expanded(child: _digitButton(context, digit)),
        ],
      );

  Widget _digitButton(BuildContext context, String digit) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    return TextButton(
      onPressed: enabled
          ? () {
              HapticFeedback.selectionClick();
              onDigit(digit);
            }
          : null,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 56),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Text(
        digit,
        style: AppTypography.h4.copyWith(color: textColor),
      ),
    );
  }

  Widget _backspaceButton(BuildContext context, AppLocalizations l10n) {
    return IconButton(
      onPressed: enabled
          ? () {
              HapticFeedback.selectionClick();
              onBackspace();
            }
          : null,
      tooltip: l10n.appLockBackspace,
      icon: const Icon(Icons.backspace_outlined),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 56),
      padding: EdgeInsets.zero,
    );
  }
}
