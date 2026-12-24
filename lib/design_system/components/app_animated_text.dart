import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';

/// Текст, который плавно меняется при смене значения (таймер, скорость,
/// подписи статуса): старое значение мягко растворяется, новое проявляется.
///
/// Только затухание без сдвига — строка не «дёргается» по вертикали.
/// Для чисел используйте шрифт с табличными цифрами — тогда ширина не прыгает.
class AppAnimatedText extends StatelessWidget {
  /// Создаёт плавно меняющийся текст.
  const AppAnimatedText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.textAlign,
    this.duration = AppMotion.fast,
  });

  /// Отображаемый текст.
  final String text;

  /// Стиль текста.
  final TextStyle style;

  /// Максимум строк.
  final int maxLines;

  /// Поведение при переполнении.
  final TextOverflow overflow;

  /// Выравнивание текста.
  final TextAlign? textAlign;

  /// Длительность смены значения.
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final resolved = AppMotion.resolve(context, duration);
    if (resolved == Duration.zero) {
      return Text(
        text,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
        style: style,
      );
    }
    return AnimatedSwitcher(
      duration: resolved,
      reverseDuration: resolved,
      switchInCurve: AppMotion.enterCurve,
      switchOutCurve: AppMotion.exitCurve,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.center,
        children: <Widget>[
          ...previousChildren,
          if (currentChild != null) currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child,
      ),
      child: Text(
        text,
        key: ValueKey<String>(text),
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
        style: style,
      ),
    );
  }
}
