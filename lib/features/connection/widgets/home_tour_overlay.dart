import 'dart:math' as math;

import 'package:fetu/core/platform/desktop_shell_channel.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../settings/controllers/settings_controller.dart';
import 'home_tour_bubble.dart';

enum _HomeTourStepKind { server, protocol, refresh }

/// Живой тур из 3 всплывающих облачков поверх главного экрана без затемнения.
///
/// Шаг 2 (выбор протокола) автоматически пропускается, если ни у одного сервера
/// нет 2 и более протоколов либо его строка сейчас вне экрана. Завершённый тап
/// в любом месте переводит дальше (скролл и протяжка вниз не закрывают тур).
/// Дерево [child] всегда остаётся на одной глубине, чтобы состояние и фокус
/// главного экрана не сбрасывались при появлении и закрытии подсказок.
class HomeTourOverlay extends StatefulWidget {
  /// Создаёт интерактивный оверлей подсказок.
  const HomeTourOverlay({
    super.key,
    required this.child,
    required this.hasServers,
    required this.hasMultiProtocol,
    required this.serverAnchorKey,
    required this.protocolAnchorKey,
    required this.listTopAnchorKey,
    this.scrollControllers = const <ScrollController>[],
    this.isDesktopOverride,
  });

  /// Основное содержимое главного экрана (остаётся полностью живым).
  final Widget child;

  /// В списке есть серверы, на которые можно нажать.
  final bool hasServers;

  /// Есть ли хотя бы один сервер с выбором из 2+ протоколов.
  final bool hasMultiProtocol;

  /// Якорь первой строки сервера.
  final GlobalKey serverAnchorKey;

  /// Якорь первой капсулы выбора протокола (`Auto ⌄`).
  final GlobalKey protocolAnchorKey;

  /// Якорь верха списка серверов (для шага обновления).
  final GlobalKey listTopAnchorKey;

  /// Скролл-контроллеры списка, чтобы облачко двигалось вместе с прокруткой.
  final List<ScrollController> scrollControllers;

  /// Переопределение признака настольной ОС (для виджет-тестов).
  final bool? isDesktopOverride;

  @override
  State<HomeTourOverlay> createState() => _HomeTourOverlayState();
}

class _HomeTourOverlayState extends State<HomeTourOverlay> {
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _bubbleKey = GlobalKey();
  int _stepIndex = 0;
  Rect? _targetRect;
  Size _overlaySize = Size.zero;
  bool _measureScheduled = false;
  int? _downPointer;
  Offset? _downPosition;
  bool _downOnBubble = false;

  List<_HomeTourStepKind> get _steps => [
        _HomeTourStepKind.server,
        if (widget.hasMultiProtocol) _HomeTourStepKind.protocol,
        _HomeTourStepKind.refresh,
      ];

  @override
  void initState() {
    super.initState();
    for (final controller in widget.scrollControllers) {
      controller.addListener(_scheduleMeasure);
    }
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant HomeTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameControllers(
      oldWidget.scrollControllers,
      widget.scrollControllers,
    )) {
      for (final c in oldWidget.scrollControllers) {
        c.removeListener(_scheduleMeasure);
      }
      for (final c in widget.scrollControllers) {
        c.addListener(_scheduleMeasure);
      }
    }
    if (oldWidget.hasServers != widget.hasServers ||
        oldWidget.hasMultiProtocol != widget.hasMultiProtocol) {
      if (_stepIndex >= _steps.length) {
        _stepIndex = math.max(0, _steps.length - 1);
      }
      _scheduleMeasure();
    }
  }

  @override
  void dispose() {
    for (final controller in widget.scrollControllers) {
      controller.removeListener(_scheduleMeasure);
    }
    super.dispose();
  }

  bool _isVisible(BuildContext context) {
    if (!widget.hasServers) return false;
    return !context.select((SettingsController s) => s.connectHintSeen);
  }

  GlobalKey _anchorFor(_HomeTourStepKind kind) => switch (kind) {
        _HomeTourStepKind.server => widget.serverAnchorKey,
        _HomeTourStepKind.protocol => widget.protocolAnchorKey,
        _HomeTourStepKind.refresh => widget.listTopAnchorKey,
      };

  void _scheduleMeasure() {
    if (_measureScheduled || !mounted) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      final stackBox =
          _stackKey.currentContext?.findRenderObject() as RenderBox?;
      if (stackBox == null || !stackBox.hasSize) return;
      final steps = _steps;
      if (steps.isEmpty) return;
      final kind = steps[_stepIndex.clamp(0, steps.length - 1)];
      final targetBox =
          _anchorFor(kind).currentContext?.findRenderObject() as RenderBox?;
      Rect? rect;
      if (targetBox != null && targetBox.hasSize && targetBox.attached) {
        final topLeft =
            targetBox.localToGlobal(Offset.zero, ancestor: stackBox);
        final candidate = topLeft & targetBox.size;
        final bounds = Offset.zero & stackBox.size;
        if (candidate.overlaps(bounds) &&
            candidate.width > 0 &&
            candidate.height > 0) {
          rect = candidate;
        }
      }
      final size = stackBox.size;
      // Если цель шага «протокол» вне экрана — пропускаем шаг, чтобы облачко
      // не висело над чужим блоком интерфейса.
      if (kind == _HomeTourStepKind.protocol &&
          rect == null &&
          widget.hasServers &&
          !context.read<SettingsController>().connectHintSeen) {
        setState(() {
          _stepIndex = math.min(_stepIndex + 1, steps.length - 1);
          _targetRect = null;
          _overlaySize = size;
        });
        _scheduleMeasure();
        return;
      }
      if (rect != _targetRect || size != _overlaySize) {
        setState(() {
          _targetRect = rect;
          _overlaySize = size;
        });
      }
    });
  }

  void _advance() {
    if (!mounted || !widget.hasServers) return;
    final settings = context.read<SettingsController>();
    if (settings.connectHintSeen) return;
    final steps = _steps;
    if (_stepIndex + 1 < steps.length) {
      setState(() {
        _stepIndex++;
        _targetRect = null;
      });
      _scheduleMeasure();
    } else {
      setState(() {
        _stepIndex = 0;
        _targetRect = null;
      });
      settings.markConnectHintSeen();
    }
  }

  void _dismissAll() {
    if (!mounted) return;
    setState(() {
      _stepIndex = 0;
      _targetRect = null;
    });
    context.read<SettingsController>().markConnectHintSeen();
  }

  void _onPointerDown(PointerDownEvent event, {required bool active}) {
    if (!active) return;
    _downPointer = event.pointer;
    _downPosition = event.position;
    final bubbleBox =
        _bubbleKey.currentContext?.findRenderObject() as RenderBox?;
    if (bubbleBox != null && bubbleBox.hasSize && bubbleBox.attached) {
      final local = bubbleBox.globalToLocal(event.position);
      _downOnBubble = (Offset.zero & bubbleBox.size).contains(local);
    } else {
      _downOnBubble = false;
    }
  }

  void _onPointerUp(PointerUpEvent event, {required bool active}) {
    if (!active || event.pointer != _downPointer) return;
    final start = _downPosition;
    final onBubble = _downOnBubble;
    _downPointer = null;
    _downPosition = null;
    _downOnBubble = false;
    if (onBubble || start == null) return;
    // Прокрутка списка и протяжка вниз на шаге 3 не должны закрывать подсказку.
    if ((event.position - start).distance > kTouchSlop) return;
    _advance();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _downPointer) return;
    _downPointer = null;
    _downPosition = null;
    _downOnBubble = false;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _isVisible(context);
    if (visible) _scheduleMeasure();
    final l10n = AppLocalizations.of(context)!;
    final steps = _steps;
    final safeIndex = _stepIndex.clamp(0, steps.length - 1);
    final kind = steps[safeIndex];
    final isLast = safeIndex == steps.length - 1;
    final isDesktop =
        widget.isDesktopOverride ?? DesktopShellChannel.isDesktopPlatform;
    final text = switch (kind) {
      _HomeTourStepKind.server => l10n.homeTourStepServer,
      _HomeTourStepKind.protocol => l10n.homeTourStepProtocol,
      _HomeTourStepKind.refresh => isDesktop
          ? l10n.homeTourStepRefreshDesktop
          : l10n.homeTourStepRefreshTouch,
    };

    const margin = 16.0;
    const minBubbleHeightReserve = 175.0;
    final size =
        _overlaySize == Size.zero ? MediaQuery.sizeOf(context) : _overlaySize;
    final maxBubbleWidth = math.min(340.0, math.max(220.0, size.width - 32));
    final rect = _targetRect;
    final topSafe = MediaQuery.paddingOf(context).top + margin;
    double left = (size.width - maxBubbleWidth) / 2;
    double? top;
    double? bottom;
    var direction = TourArrowDirection.none;
    var arrowOffsetX = maxBubbleWidth / 2;

    if (rect != null) {
      final targetCenterX = rect.center.dx;
      left = (targetCenterX - maxBubbleWidth / 2).clamp(
        margin,
        math.max(margin, size.width - maxBubbleWidth - margin),
      );
      arrowOffsetX = targetCenterX - left;
      final spaceBelow = size.height - rect.bottom;
      final spaceAbove = rect.top - topSafe;
      final maxTop = math.max(topSafe, size.height - minBubbleHeightReserve);
      if (kind == _HomeTourStepKind.refresh) {
        // На сенсорном экране просим потянуть список вниз: облачко ставим НАД
        // списком со стрелкой вниз, иначе оно закрывает верх списка и мешает жесту.
        // Компактная шапка даёт ~146 dp над заголовком списка, этого хватает для облачка.
        const minRefreshAboveReserve = 140.0;
        if (!isDesktop && spaceAbove >= minRefreshAboveReserve) {
          bottom = math.max(margin, size.height - rect.top + 8).toDouble();
          direction = TourArrowDirection.down;
        } else {
          top = (rect.bottom + 8).clamp(topSafe, maxTop).toDouble();
          direction = TourArrowDirection.none;
        }
      } else if (spaceBelow >= minBubbleHeightReserve ||
          spaceBelow >= spaceAbove) {
        top = (rect.bottom + 8).clamp(topSafe, maxTop).toDouble();
        direction = TourArrowDirection.up;
      } else {
        bottom = math.max(margin, size.height - rect.top + 8).toDouble();
        direction = TourArrowDirection.down;
      }
    } else {
      top = topSafe + kToolbarHeight;
    }

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              if (visible) _dismissAll();
              return null;
            },
          ),
        },
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) => _onPointerDown(e, active: visible),
          onPointerUp: (e) => _onPointerUp(e, active: visible),
          onPointerCancel: _onPointerCancel,
          child: Stack(
            key: _stackKey,
            children: [
              widget.child,
              if (visible && rect != null && kind != _HomeTourStepKind.refresh)
                HomeTourHighlightRing(
                  key: ValueKey('tour-ring-${kind.name}'),
                  rect: rect,
                  borderRadius: kind == _HomeTourStepKind.protocol ? 12 : 14,
                ),
              if (visible)
                Positioned(
                  left: left,
                  top: top,
                  bottom: bottom,
                  width: maxBubbleWidth,
                  child: KeyedSubtree(
                    key: _bubbleKey,
                    child: AnimatedSwitcher(
                      duration: AppMotion.resolve(context, AppMotion.fast),
                      child: KeyedSubtree(
                        key: ValueKey('tour-bubble-${kind.name}'),
                        child: HomeTourBubble(
                          stepLabel: l10n.homeTourStepCounter(
                            safeIndex + 1,
                            steps.length,
                          ),
                          text: text,
                          actionLabel:
                              isLast ? l10n.homeTourDone : l10n.homeTourNext,
                          arrowDirection: direction,
                          arrowOffsetX: arrowOffsetX,
                          showPullCue:
                              kind == _HomeTourStepKind.refresh && !isDesktop,
                          onAdvance: _advance,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _sameControllers(List<ScrollController> a, List<ScrollController> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!identical(a[i], b[i])) return false;
  }
  return true;
}
