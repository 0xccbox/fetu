import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';

/// Плавное раскрытие/сворачивание блока в стиле системных анимаций Apple:
/// высота меняется мягко, содержимое одновременно проявляется и чуть
/// поднимается. Свёрнутый ребёнок не остаётся в дереве (после анимации),
/// поэтому невидимые строки не находятся тестами и не читаются скринридером.
class AppCollapse extends StatelessWidget {
  /// Создаёт плавно раскрывающийся блок.
  const AppCollapse({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = AppMotion.medium,
    this.curve = AppMotion.emphasizedCurve,
    this.slideOffset = const Offset(0, -0.035),
  });

  /// Раскрыт ли блок.
  final bool expanded;

  /// Содержимое раскрытого блока.
  final Widget child;

  /// Длительность раскрытия и сворачивания.
  final Duration duration;

  /// Кривая движения.
  final Curve curve;

  /// Начальный сдвиг содержимого (доля высоты блока).
  final Offset slideOffset;

  @override
  Widget build(BuildContext context) {
    final resolved = AppMotion.resolve(context, duration);
    if (resolved == Duration.zero) {
      return expanded ? child : const SizedBox.shrink();
    }
    return ClipRect(
      child: AnimatedSize(
        duration: resolved,
        curve: curve,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: resolved,
          reverseDuration: resolved,
          switchInCurve: curve,
          switchOutCurve: AppMotion.exitCurve,
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: Alignment.topCenter,
            children: <Widget>[
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          ),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: slideOffset, end: Offset.zero)
                  .animate(animation),
              child: child,
            ),
          ),
          child: expanded
              ? KeyedSubtree(
                  key: const ValueKey<bool>(true),
                  child: child,
                )
              : const SizedBox.shrink(key: ValueKey<bool>(false)),
        ),
      ),
    );
  }
}

/// Мягкое каскадное появление элемента списка: лёгкий подъём и проявление.
///
/// Проигрывается один раз при монтировании (первое открытие списка, новая
/// строка), поэтому не мешает прокрутке и не перезапускается на каждом
/// обновлении состояния. Индекс задаёт небольшую задержку — строки появляются
/// одна за другой, как в нативных списках iOS. Уважает системную настройку
/// «убрать анимации».
class AppStaggeredReveal extends StatefulWidget {
  /// Создаёт обёртку для элемента списка с порядковым номером [index].
  const AppStaggeredReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = AppMotion.standard,
    this.offset = const Offset(0, 0.10),
    this.enabled = true,
  });

  /// Содержимое элемента.
  final Widget child;

  /// Порядковый номер для каскадной задержки.
  final int index;

  /// Длительность собственного движения элемента (без задержки).
  final Duration duration;

  /// Начальный сдвиг (в долях высоты элемента).
  final Offset offset;

  /// Включена ли анимация (false — элемент показан сразу).
  final bool enabled;

  /// Максимальный индекс, который ещё получает каскадную задержку
  /// (дальние строки появляются сразу — длинный список не «сыпется»).
  static const int maxStaggeredIndex = 8;

  @override
  State<AppStaggeredReveal> createState() => _AppStaggeredRevealState();
}

class _AppStaggeredRevealState extends State<AppStaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  bool get _shouldAnimate =>
      widget.enabled && widget.index < AppStaggeredReveal.maxStaggeredIndex;

  @override
  void initState() {
    super.initState();
    final delay =
        _shouldAnimate ? AppMotion.staggerDelay(widget.index) : Duration.zero;
    final total = widget.duration + delay;
    _controller = AnimationController(vsync: this, duration: total);
    final begin = total.inMicroseconds == 0
        ? 0.0
        : (delay.inMicroseconds / total.inMicroseconds).clamp(0.0, 0.9);
    final curved = _controller.drive(
      CurveTween(
        curve: Interval(begin, 1.0, curve: AppMotion.standardCurve),
      ),
    );
    _opacity = curved;
    _slide = curved.drive(
      Tween<Offset>(begin: widget.offset, end: Offset.zero),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!_shouldAnimate ||
        MediaQuery.maybeDisableAnimationsOf(context) == true) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shouldAnimate) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
