import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ввод PIN цифровой клавиатурой: точки вместо цифр и экранный блок 0–9.
///
/// Работает с сенсорного экрана, пульта ТВ и клавиатуры; цель каждой кнопки —
/// не меньше 48×48 dp. Слева внизу можно показать кнопку отпечатка.
class PinPad extends StatelessWidget {
  /// Создаёт клавиатуру.
  const PinPad({
    super.key,
    required this.length,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
    this.biometricTooltip,
    this.enabled = true,
  });

  /// Сколько цифр уже введено.
  final int length;

  /// Нажатие цифры.
  final ValueChanged<String> onDigit;

  /// Стереть последнюю цифру.
  final VoidCallback onBackspace;

  /// Вызов отпечатка в левом нижнем углу (`null` — слот пуст).
  final VoidCallback? onBiometric;

  /// Подсказка доступности для кнопки отпечатка.
  final String? biometricTooltip;

  /// Доступна ли клавиатура.
  final bool enabled;

  static const double _keyHeight = 58;
  static const double _keyGap = 10;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final brand = AppColors.brandFor(brightness);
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
                    curve: AppMotion.standardCurve,
                    width: i < filled ? 13 : 11,
                    height: i < filled ? 13 : 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < filled ? brand : AppColors.transparent,
                      border: Border.all(
                        color: i < filled
                            ? brand
                            : palette.textSecondary.withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _row(context, const ['1', '2', '3']),
              const SizedBox(height: _keyGap),
              _row(context, const ['4', '5', '6']),
              const SizedBox(height: _keyGap),
              _row(context, const ['7', '8', '9']),
              const SizedBox(height: _keyGap),
              Row(
                children: [
                  Expanded(
                    child: onBiometric != null
                        ? _biometricButton(context, l10n)
                        : const SizedBox(height: _keyHeight),
                  ),
                  const SizedBox(width: _keyGap),
                  Expanded(child: _digitButton(context, '0')),
                  const SizedBox(width: _keyGap),
                  Expanded(child: _backspaceButton(context, l10n)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, List<String> digits) => Row(
        children: [
          for (var i = 0; i < digits.length; i++) ...[
            if (i > 0) const SizedBox(width: _keyGap),
            Expanded(child: _digitButton(context, digits[i])),
          ],
        ],
      );

  Widget _digitButton(BuildContext context, String digit) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = context.palette;
    final radius = BorderRadius.circular(16);
    return FocusHighlightBox(
      borderRadius: radius,
      child: TextButton(
        onPressed: enabled
            ? () {
                HapticFeedback.selectionClick();
                onDigit(digit);
              }
            : null,
        style: TextButton.styleFrom(
          minimumSize: const Size(48, _keyHeight),
          padding: EdgeInsets.zero,
          backgroundColor:
              palette.surfaceVariant.withValues(alpha: isDark ? 0.58 : 0.72),
          foregroundColor: palette.textPrimary,
          shape: RoundedRectangleBorder(borderRadius: radius),
        ).copyWith(
          side: WidgetStatePropertyAll(
            BorderSide(color: palette.border.withValues(alpha: 0.7)),
          ),
        ),
        child: Text(
          digit,
          style: AppTypography.h3.copyWith(
            color: enabled ? palette.textPrimary : palette.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _biometricButton(BuildContext context, AppLocalizations l10n) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final brand = AppColors.brandFor(brightness);
    final radius = BorderRadius.circular(16);
    final bg =
        isDark ? AppColors.brandContainerDark : AppColors.brandContainerLight;
    return FocusHighlightBox(
      borderRadius: radius,
      child: IconButton(
        onPressed: enabled
            ? () {
                HapticFeedback.lightImpact();
                onBiometric?.call();
              }
            : null,
        tooltip: biometricTooltip ?? l10n.appLockBiometricButton,
        icon: Icon(Icons.fingerprint_rounded, size: 28, color: brand),
        style: IconButton.styleFrom(
          minimumSize: const Size(48, _keyHeight),
          backgroundColor: bg,
          shape: RoundedRectangleBorder(borderRadius: radius),
          side: BorderSide(color: brand.withValues(alpha: 0.25)),
        ),
      ),
    );
  }

  Widget _backspaceButton(BuildContext context, AppLocalizations l10n) {
    final palette = context.palette;
    final radius = BorderRadius.circular(16);
    return FocusHighlightBox(
      borderRadius: radius,
      child: IconButton(
        onPressed: enabled
            ? () {
                HapticFeedback.selectionClick();
                onBackspace();
              }
            : null,
        tooltip: l10n.appLockBackspace,
        icon: Icon(
          Icons.backspace_outlined,
          color: enabled ? palette.textPrimary : palette.textSecondary,
        ),
        style: IconButton.styleFrom(
          minimumSize: const Size(48, _keyHeight),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
    );
  }
}
