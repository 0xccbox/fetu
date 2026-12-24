import 'package:material_ui/material_ui.dart';

import '../layout/app_breakpoints.dart';
import '../motion/app_motion.dart';

/// Открывает нижнюю шторку с единой мягкой анимацией в стиле iOS:
/// чуть более плавный подъём и быстрое, но не резкое закрытие.
///
/// Все шторки приложения используют этот помощник, чтобы движение было
/// одинаковым на Android, Windows и ТВ и уважало системную настройку
/// «убрать анимации».
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool showDragHandle = true,
  Color? backgroundColor,
  ShapeBorder? shape,
}) {
  final theme = Theme.of(context);
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
  final animationStyle = reduceMotion
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: AppMotion.sheet,
          reverseDuration: AppMotion.fast,
        );
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    showDragHandle: showDragHandle,
    // На TV/широком экране шторка не растягивается на всю ширину: поле ввода
    // и строки остаются читаемыми, а сама шторка центрируется.
    constraints: const BoxConstraints(maxWidth: AppBreakpoints.formMaxWidth),
    backgroundColor: backgroundColor ?? theme.colorScheme.surface,
    shape: shape ??
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
    sheetAnimationStyle: animationStyle,
    builder: builder,
  );
}
