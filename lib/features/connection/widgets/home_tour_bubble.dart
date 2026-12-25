import 'dart:async';
import 'dart:math' as math;

import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Мягкая пульсирующая рамка вокруг подсвеченного элемента (без затемнения экрана).
///
/// Выполняет конечное число мягких «вдохов», затем остаётся спокойным свечением —
/// не сажает батарею и не мешает анимационным тестам.
class HomeTourHighlightRing extends StatefulWidget {
  /// Создаёт рамку вокруг [rect] в координатах оверлея.
  const HomeTourHighlightRing({
    super.key,
    required this.rect,
    this.borderRadius = 14,
  });

  /// Прямоугольник подсвечиваемого элемента.
  final Rect rect;

  /// Скругление рамки.
  final double borderRadius;

  @override
  State<HomeTourHighlightRing> createState() => _HomeTourHighlightRingState();
}

class _HomeTourHighlightRingState extends State<HomeTourHighlightRing>
    with SingleTickerProviderStateMixin {
  static const _cycles = 3;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  );
  bool _started = false;
  bool _stopped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate && !_started) {
      _started = true;
      unawaited(_runPulse());
    } else if (!animate && _pulse.isAnimating) {
      _stopped = true;
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  Future<void> _runPulse() async {
    for (var i = 0; i < _cycles; i++) {
      if (!mounted || _stopped) return;
      await _pulse.forward();
      if (!mounted || _stopped) return;
      await _pulse.reverse();
    }
  }

  @override
  void dispose() {
    _stopped = true;
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    final padded = widget.rect.inflate(4);
    return Positioned(
      left: padded.left,
      top: padded.top,
      width: padded.width,
      height: padded.height,
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              final t = _pulse.value;
              return DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.borderRadius + 4),
                  border: Border.all(
                    color: brand.withValues(alpha: 0.55 + 0.35 * t),
                    width: 2 + 0.8 * t,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: brand.withValues(alpha: 0.14 + 0.18 * t),
                      blurRadius: 10 + 10 * t,
                      spreadRadius: 1 + 2 * t,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Направление хвостика облачка подсказки.
enum TourArrowDirection {
  /// Хвостик сверху (облачко расположено под целью).
  up,

  /// Хвостик снизу (облачко расположено над целью).
  down,

  /// Без хвостика (цель сейчас вне видимой области).
  none,
}

/// Облачко всплывающей подсказки с указателем на нужный элемент экрана.
class HomeTourBubble extends StatelessWidget {
  /// Создаёт карточку-облачко с текстом, шагом и кнопкой перехода дальше.
  const HomeTourBubble({
    super.key,
    required this.stepLabel,
    required this.text,
    required this.actionLabel,
    required this.arrowDirection,
    required this.arrowOffsetX,
    required this.onAdvance,
    this.showPullCue = false,
  });

  /// Подпись прогресса (например, «1 из 3»).
  final String stepLabel;

  /// Короткое понятное пояснение шага.
  final String text;

  /// Текст кнопки («Далее» / «Понятно»).
  final String actionLabel;

  /// Куда смотрит хвостик облачка.
  final TourArrowDirection arrowDirection;

  /// Горизонтальное смещение хвостика от левого края облачка.
  final double arrowOffsetX;

  /// Переход к следующему шагу или закрытие подсказок.
  final VoidCallback onAdvance;

  /// Показывать ли рядом лёгкую стрелку «потянуть вниз» (шаг 3 на сенсорных экранах).
  final bool showPullCue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final borderColor = brand.withValues(alpha: 0.42);
    final fillColor = theme.brightness == Brightness.dark
        ? context.palette.surfaceVariant
        : scheme.surface;

    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.45 : 0.16,
            ),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: AppColors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAdvance,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showPullCue)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 10),
                        child: _PullDownCue(color: brand),
                      ),
                    Expanded(
                      child: Text(
                        text,
                        style: AppTypography.bodySmall.copyWith(
                          color: scheme.onSurface,
                          height: 1.38,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: brand.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        stepLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onAdvance,
                      style: TextButton.styleFrom(
                        foregroundColor: brand,
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text(actionLabel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final arrow = arrowDirection == TourArrowDirection.none
        ? null
        : SizedBox(
            height: 10,
            width: double.infinity,
            child: CustomPaint(
              painter: _TourArrowPainter(
                direction: arrowDirection,
                offsetX: arrowOffsetX,
                fill: fillColor,
                border: borderColor,
              ),
            ),
          );

    return Semantics(
      container: true,
      liveRegion: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(
              top: arrowDirection == TourArrowDirection.up ? 9 : 0,
              bottom: arrowDirection == TourArrowDirection.down ? 9 : 0,
            ),
            child: card,
          ),
          if (arrow != null && arrowDirection == TourArrowDirection.up)
            Positioned(left: 0, right: 0, top: 0, child: arrow),
          if (arrow != null && arrowDirection == TourArrowDirection.down)
            Positioned(left: 0, right: 0, bottom: 0, child: arrow),
        ],
      ),
    );
  }
}

class _TourArrowPainter extends CustomPainter {
  const _TourArrowPainter({
    required this.direction,
    required this.offsetX,
    required this.fill,
    required this.border,
  });

  final TourArrowDirection direction;
  final double offsetX;
  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    const halfBase = 9.0;
    final clampedX =
        offsetX.clamp(22.0, math.max(22.0, size.width - 22.0)).toDouble();
    final path = Path();
    if (direction == TourArrowDirection.up) {
      path
        ..moveTo(clampedX - halfBase, size.height + 2)
        ..lineTo(clampedX, 0)
        ..lineTo(clampedX + halfBase, size.height + 2)
        ..close();
    } else {
      path
        ..moveTo(clampedX - halfBase, -2)
        ..lineTo(clampedX, size.height)
        ..lineTo(clampedX + halfBase, -2)
        ..close();
    }
    final strokePath = Path();
    if (direction == TourArrowDirection.up) {
      strokePath
        ..moveTo(clampedX - halfBase, size.height)
        ..lineTo(clampedX, 0)
        ..lineTo(clampedX + halfBase, size.height);
    } else {
      strokePath
        ..moveTo(clampedX - halfBase, 0)
        ..lineTo(clampedX, size.height)
        ..lineTo(clampedX + halfBase, 0);
    }
    canvas
      ..drawPath(path, Paint()..color = fill)
      ..drawPath(
        strokePath,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
  }

  @override
  bool shouldRepaint(covariant _TourArrowPainter oldDelegate) =>
      oldDelegate.direction != direction ||
      oldDelegate.offsetX != offsetX ||
      oldDelegate.fill != fill ||
      oldDelegate.border != border;
}

class _PullDownCue extends StatefulWidget {
  const _PullDownCue({required this.color});

  final Color color;

  @override
  State<_PullDownCue> createState() => _PullDownCueState();
}

class _PullDownCueState extends State<_PullDownCue>
    with SingleTickerProviderStateMixin {
  static const _cycles = 3;

  late final AnimationController _shift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  bool _started = false;
  bool _stopped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate && !_started) {
      _started = true;
      unawaited(_run());
    } else if (!animate && _shift.isAnimating) {
      _stopped = true;
      _shift
        ..stop()
        ..value = 0;
    }
  }

  Future<void> _run() async {
    for (var i = 0; i < _cycles; i++) {
      if (!mounted || _stopped) return;
      await _shift.forward();
      if (!mounted || _stopped) return;
      await _shift.reverse();
    }
  }

  @override
  void dispose() {
    _stopped = true;
    _shift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _shift,
        builder: (context, _) => Transform.translate(
          offset: Offset(0, 4 * _shift.value),
          child: Icon(
            Icons.arrow_downward_rounded,
            size: 22,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}
