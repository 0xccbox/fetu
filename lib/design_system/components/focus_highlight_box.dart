import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// Отрисовывает заметную рамку фокуса поверх дочернего элемента для Android TV
/// (D-pad) и клавиатурной навигации, не сдвигая размеры вёрстки.
///
/// При обычном сенсорном управлении (`FocusHighlightMode.touch`) рамка скрыта,
/// если не задан [alwaysShowWhenFocused].
class FocusHighlightBox extends StatefulWidget {
  /// Создаёт обёртку подсветки фокуса вокруг [child].
  const FocusHighlightBox({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.borderWidth = 2.0,
    this.alwaysShowWhenFocused = false,
  });

  /// Дочерний интерактивный виджет.
  final Widget child;

  /// Скругление рамки фокуса.
  final BorderRadius borderRadius;

  /// Толщина рамки фокуса.
  final double borderWidth;

  /// Показывать ли рамку при любом фокусе, даже в touch-режиме.
  final bool alwaysShowWhenFocused;

  @override
  State<FocusHighlightBox> createState() => _FocusHighlightBoxState();
}

class _FocusHighlightBoxState extends State<FocusHighlightBox> {
  final FocusNode _focusObserverNode = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
    debugLabel: 'FocusHighlightBoxObserver',
  );
  bool _hasFocus = false;
  late FocusHighlightMode _mode;

  @override
  void initState() {
    super.initState();
    _mode = FocusManager.instance.highlightMode;
    FocusManager.instance.addHighlightModeListener(_onHighlightModeChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = _focusObserverNode.hasFocus;
      if (_hasFocus != current) {
        setState(() {
          _hasFocus = current;
          if (_hasFocus) {
            _mode = FocusManager.instance.highlightMode;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightModeChanged);
    _focusObserverNode.dispose();
    super.dispose();
  }

  void _onHighlightModeChanged(FocusHighlightMode mode) {
    if (!mounted || !_hasFocus || _mode == mode) return;
    setState(() => _mode = mode);
  }

  @override
  Widget build(BuildContext context) {
    final show = _hasFocus &&
        (widget.alwaysShowWhenFocused ||
            _mode == FocusHighlightMode.traditional);
    final Decoration decoration;
    if (show) {
      final brand = AppColors.brandFor(Theme.of(context).brightness);
      decoration = BoxDecoration(
        borderRadius: widget.borderRadius,
        border: Border.all(
          color: brand,
          width: widget.borderWidth,
        ),
        color: brand.withOpacity(0.08),
      );
    } else {
      decoration = const BoxDecoration();
    }

    return Focus.withExternalFocusNode(
      focusNode: _focusObserverNode,
      onFocusChange: (focused) {
        final mode = FocusManager.instance.highlightMode;
        if (_hasFocus != focused || (focused && _mode != mode)) {
          setState(() {
            _hasFocus = focused;
            if (focused) _mode = mode;
          });
        }
      },
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: decoration,
        child: widget.child,
      ),
    );
  }
}

/// Закрывает текущий экран по нажатию `Escape` или кнопки `Back` пульта TV.
///
/// Оборачивает экраны со [Scaffold], так как встроенный `_DismissDrawerAction`
/// у `Scaffold` перехватывает `DismissIntent` и блокирует стандартное закрытие.
/// На корневом экране (`canPop == false`) не перехватывает Back.
class RouteEscapeScope extends StatelessWidget {
  /// Создаёт обработчик клавиш `Escape` и `Back` вокруг [child].
  const RouteEscapeScope({super.key, required this.child});

  /// Корневой виджет экрана (обычно [Scaffold]).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key != LogicalKeyboardKey.escape &&
            key != LogicalKeyboardKey.goBack) {
          return KeyEventResult.ignored;
        }
        final ctx = node.context ?? context;
        final nav = Navigator.maybeOf(ctx);
        if ((ModalRoute.of(ctx)?.isCurrent ?? true) &&
            (nav?.canPop() ?? false)) {
          nav!.maybePop();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}

/// Не даёт однострочному [TextField] запирать навигацию стрелками D-pad.
///
/// `ArrowUp` и `ArrowDown` всегда выводят фокус к соседним элементам;
/// `ArrowRight` при курсоре в конце текста переводит фокус на соседнюю кнопку.
class DpadSingleLineFieldScope extends StatelessWidget {
  /// Создаёт обёртку выхода из текстового поля по стрелкам.
  const DpadSingleLineFieldScope({
    super.key,
    required this.controller,
    required this.child,
  });

  /// Контроллер редактируемого поля для проверки позиции курсора.
  final TextEditingController controller;

  /// Однострочное поле [TextField].
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        final focus = FocusManager.instance.primaryFocus;
        if (focus == null) return KeyEventResult.ignored;

        if (key == LogicalKeyboardKey.arrowUp) {
          focus.focusInDirection(TraversalDirection.up);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowDown) {
          focus.focusInDirection(TraversalDirection.down);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowRight) {
          final sel = controller.selection;
          final atEnd =
              sel.isCollapsed && sel.baseOffset >= controller.text.length;
          if (atEnd || controller.text.isEmpty) {
            focus.focusInDirection(TraversalDirection.right);
            return KeyEventResult.handled;
          }
        }
        if (key == LogicalKeyboardKey.arrowLeft) {
          final sel = controller.selection;
          final atStart = sel.isCollapsed && sel.baseOffset <= 0;
          if (atStart || controller.text.isEmpty) {
            focus.focusInDirection(TraversalDirection.left);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}
