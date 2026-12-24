import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';

/// Мягкое «прожатие» при нажатии, как у кнопок и строк в iOS.
///
/// Слушает только сырые события указателя и не участвует в арене жестов,
/// поэтому не мешает [InkWell], прокрутке и фокусу. При движении пальца
/// больше [cancelDistance] масштаб возвращается — список можно спокойно
/// тянуть, строка не «залипает» уменьшенной.
class AppPressScale extends StatefulWidget {
  /// Создаёт обёртку с откликом на нажатие.
  const AppPressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 0.97,
    this.duration = AppMotion.fast,
    this.cancelDistance = 10,
  });

  /// Содержимое, которое слегка уменьшается при нажатии.
  final Widget child;

  /// Включён ли отклик (например, для неактивных строк — false).
  final bool enabled;

  /// Масштаб в нажатом состоянии.
  final double scale;

  /// Длительность сжатия и возврата.
  final Duration duration;

  /// Расстояние в логических пикселях, после которого нажатие отменяется.
  final double cancelDistance;

  @override
  State<AppPressScale> createState() => _AppPressScaleState();
}

class _AppPressScaleState extends State<AppPressScale> {
  bool _pressed = false;
  Offset? _downPosition;

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleDown(PointerDownEvent event) {
    if (!widget.enabled) return;
    _downPosition = event.position;
    _setPressed(true);
  }

  void _handleMove(PointerMoveEvent event) {
    final down = _downPosition;
    if (!_pressed || down == null) return;
    if ((event.position - down).distance > widget.cancelDistance) {
      _release();
    }
  }

  void _release() {
    _downPosition = null;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: widget.enabled ? _handleDown : null,
      onPointerMove: widget.enabled ? _handleMove : null,
      onPointerUp: widget.enabled ? (_) => _release() : null,
      onPointerCancel: widget.enabled ? (_) => _release() : null,
      child: AnimatedScale(
        scale: widget.enabled && _pressed && !reduceMotion ? widget.scale : 1.0,
        duration: AppMotion.resolve(context, widget.duration),
        curve: AppMotion.standardCurve,
        child: widget.child,
      ),
    );
  }
}
