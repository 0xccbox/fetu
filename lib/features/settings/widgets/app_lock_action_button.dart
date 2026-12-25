import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Основная кнопка экрана блокировки и шторки настройки защиты.
///
/// В отличие от `PrimaryButton`, не показывает иконку питания VPN рядом с
/// действиями «Открыть», «Далее» или «Сохранить».
class AppLockActionButton extends StatelessWidget {
  /// Создаёт кнопку.
  const AppLockActionButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
  });

  /// Подпись кнопки.
  final String label;

  /// Обработчик нажатия (`null` — кнопка недоступна).
  final VoidCallback? onPressed;

  /// Показывать ли индикатор выполнения вместо подписи.
  final bool loading;

  /// Необязательная иконка слева от подписи.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = context.palette;
    final brand = AppColors.brandFor(brightness);
    final onBrand = AppColors.onBrandFor(brightness);
    final radius = BorderRadius.circular(14);

    final Widget child;
    if (loading) {
      child = Semantics(
        label: label,
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(onBrand),
          ),
        ),
      );
    } else if (icon != null) {
      child = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    } else {
      child = Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      );
    }

    return FocusHighlightBox(
      borderRadius: radius,
      borderColor: palette.textPrimary,
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: loading ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: brand,
            foregroundColor: onBrand,
            disabledBackgroundColor:
                palette.surfaceVariant.withValues(alpha: 0.7),
            disabledForegroundColor: palette.textSecondary,
            elevation: 0,
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: radius),
            textStyle: AppTypography.labelLarge.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ).copyWith(
            side: const WidgetStatePropertyAll(BorderSide.none),
          ),
          child: child,
        ),
      ),
    );
  }
}
