import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Отслеживает, была ли последняя навигация выполнена с клавиатуры/пульта.
///
/// На desktop (Windows/macOS/Linux) `FocusManager.highlightMode` остаётся
/// `traditional` даже при движении мыши. Чтобы рамка фокуса вела себя как
/// `:focus-visible` (появлялась при Tab/стрелках/D-pad и скрывалась при клике
/// мышью), учитываем реальные навигационные клавиши и указатель.
abstract final class _FocusVisibleCoordinator {
  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);
  static int _refs = 0;

  static bool _isAlwaysNavigationKey(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.tab ||
      key == LogicalKeyboardKey.select ||
      key == LogicalKeyboardKey.gameButtonA;

  static bool _isDirectionalNavigationKey(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.arrowUp ||
      key == LogicalKeyboardKey.arrowDown ||
      key == LogicalKeyboardKey.arrowLeft ||
      key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.home ||
      key == LogicalKeyboardKey.end ||
      key == LogicalKeyboardKey.pageUp ||
      key == LogicalKeyboardKey.pageDown;

  static void attach() {
    if (_refs == 0) {
      HardwareKeyboard.instance.addHandler(_onKeyEvent);
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointerEvent);
    }
    _refs++;
  }

  static void detach() {
    if (_refs <= 0) return;
    _refs--;
    if (_refs == 0) {
      HardwareKeyboard.instance.removeHandler(_onKeyEvent);
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointerEvent);
      active.value = false;
    }
  }

  static bool _isEditableFocus(FocusNode? node) {
    final ctx = node?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  static void _onPointerEvent(PointerEvent event) {
    if (event is PointerDownEvent && active.value) {
      active.value = false;
    }
  }

  static bool _onKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final key = event.logicalKey;
    if (_isAlwaysNavigationKey(key)) {
      active.value = true;
      return false;
    }
    if (_isDirectionalNavigationKey(key)) {
      final previous = FocusManager.instance.primaryFocus;
      if (!_isEditableFocus(previous)) {
        active.value = true;
      } else {
        // Если DpadSingleLineFieldScope вывел фокус из поля ввода наружу.
        scheduleMicrotask(() {
          if (_refs == 0) return;
          final current = FocusManager.instance.primaryFocus;
          if (current != null &&
              current != previous &&
              !_isEditableFocus(current)) {
            active.value = true;
          }
        });
      }
    }
    return false;
  }
}

/// Отрисовывает заметную рамку фокуса поверх дочернего элемента для Android TV
/// (D-pad) и клавиатурной навигации, не сдвигая размеры вёрстки.
///
/// При обычном сенсорном управлении (`FocusHighlightMode.touch`) или работе
/// мышью на desktop рамка скрыта, если не задан [alwaysShowWhenFocused] или
/// глобальная стратегия `FocusHighlightStrategy.alwaysTraditional` (Android TV).
class FocusHighlightBox extends StatefulWidget {
  /// Создаёт обёртку подсветки фокуса вокруг [child].
  const FocusHighlightBox({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.borderWidth = 2.0,
    this.borderColor,
    this.alwaysShowWhenFocused = false,
    this.observedFocusNode,
  });

  /// Дочерний интерактивный виджет.
  final Widget child;

  /// Скругление рамки фокуса.
  final BorderRadius borderRadius;

  /// Толщина рамки фокуса.
  final double borderWidth;

  /// Цвет рамки фокуса (по умолчанию — бренд-акцент темы).
  final Color? borderColor;

  /// Показывать ли рамку при любом фокусе, даже в touch/mouse-режиме.
  final bool alwaysShowWhenFocused;

  /// Опциональный узел фокуса для составных строк: если задан, рамка
  /// реагирует только на `hasPrimaryFocus` этого узла, а не вложенных кнопок.
  final FocusNode? observedFocusNode;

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
  late bool _keyboardNavActive;

  bool _readCurrentFocus() =>
      widget.observedFocusNode?.hasPrimaryFocus ?? _focusObserverNode.hasFocus;

  @override
  void initState() {
    super.initState();
    _FocusVisibleCoordinator.attach();
    _mode = FocusManager.instance.highlightMode;
    _keyboardNavActive = _FocusVisibleCoordinator.active.value;
    _hasFocus = widget.observedFocusNode?.hasPrimaryFocus ?? false;
    FocusManager.instance.addHighlightModeListener(_onHighlightModeChanged);
    _FocusVisibleCoordinator.active.addListener(_onKeyboardNavChanged);
    widget.observedFocusNode?.addListener(_onObservedFocusChanged);
    if (widget.observedFocusNode == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = _readCurrentFocus();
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
  }

  @override
  void didUpdateWidget(covariant FocusHighlightBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.observedFocusNode != widget.observedFocusNode) {
      oldWidget.observedFocusNode?.removeListener(_onObservedFocusChanged);
      widget.observedFocusNode?.addListener(_onObservedFocusChanged);
      _hasFocus = _readCurrentFocus();
    }
  }

  @override
  void dispose() {
    widget.observedFocusNode?.removeListener(_onObservedFocusChanged);
    _FocusVisibleCoordinator.active.removeListener(_onKeyboardNavChanged);
    _FocusVisibleCoordinator.detach();
    FocusManager.instance.removeHighlightModeListener(_onHighlightModeChanged);
    _focusObserverNode.dispose();
    super.dispose();
  }

  void _onHighlightModeChanged(FocusHighlightMode mode) {
    if (!mounted || !_hasFocus || _mode == mode) return;
    setState(() => _mode = mode);
  }

  void _onKeyboardNavChanged() {
    final next = _FocusVisibleCoordinator.active.value;
    if (!mounted || _keyboardNavActive == next) return;
    setState(() => _keyboardNavActive = next);
  }

  void _onObservedFocusChanged() {
    final next = widget.observedFocusNode?.hasPrimaryFocus ?? false;
    if (!mounted || _hasFocus == next) return;
    setState(() => _hasFocus = next);
  }

  @override
  Widget build(BuildContext context) {
    final isAlwaysTraditional = FocusManager.instance.highlightStrategy ==
        FocusHighlightStrategy.alwaysTraditional;
    final visibleByInput = widget.alwaysShowWhenFocused ||
        isAlwaysTraditional ||
        (_mode == FocusHighlightMode.traditional && _keyboardNavActive);
    final show = _hasFocus && visibleByInput;
    final Decoration decoration;
    if (show) {
      final color = widget.borderColor ??
          AppColors.brandFor(Theme.of(context).brightness);
      decoration = BoxDecoration(
        borderRadius: widget.borderRadius,
        border: Border.all(
          color: color,
          width: widget.borderWidth,
        ),
        boxShadow: isAlwaysTraditional
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.32),
                  blurRadius: 10,
                  blurStyle: BlurStyle.outer,
                ),
              ]
            : null,
      );
    } else {
      decoration = const BoxDecoration();
    }

    final painted = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: decoration,
      child: widget.child,
    );

    if (widget.observedFocusNode != null) {
      return painted;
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
      child: painted,
    );
  }
}

/// Рисует рамку фокуса вокруг элемента, чей [FocusNode] находится выше
/// по дереву (например, `InkWell` внутри `PopupMenuItem`).
///
/// `FocusHighlightBox` оборачивает собственный наблюдающий узел вокруг
/// ребёнка и не видит фокус родителя, а здесь фокус читается через
/// [Focus.of], поэтому рамка появляется именно у стандартных пунктов меню
/// без замены их на кастомные виджеты.
class AncestorFocusHighlightBox extends StatelessWidget {
  /// Создаёт обёртку рамки вокруг [child] по фокусу ближайшего предка.
  const AncestorFocusHighlightBox({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.borderWidth = 2.0,
  });

  /// Дочерний виджет пункта меню.
  final Widget child;

  /// Скругление рамки фокуса.
  final BorderRadius borderRadius;

  /// Толщина рамки фокуса.
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final focused = Focus.of(context).hasFocus;
    final decoration = focused
        ? BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(
              color: AppColors.brandFor(Theme.of(context).brightness),
              width: borderWidth,
            ),
          )
        : const BoxDecoration();
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: decoration,
      child: child,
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
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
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
        final text = controller.text;
        final sel = controller.selection;
        final hasSelection = sel.isCollapsed && sel.baseOffset >= 0;
        final atStart = text.isEmpty || (hasSelection && sel.baseOffset == 0);
        final atEnd =
            text.isEmpty || (hasSelection && sel.baseOffset >= text.length);
        if (key == LogicalKeyboardKey.arrowRight) {
          // В RTL начало строки справа: вправо выходим с начала, а не с конца.
          final leaving = rtl ? atStart : atEnd;
          if (leaving) {
            focus.focusInDirection(TraversalDirection.right);
            return KeyEventResult.handled;
          }
        }
        if (key == LogicalKeyboardKey.arrowLeft) {
          // В RTL конец строки слева: влево выходим с конца.
          final leaving = rtl ? atEnd : atStart;
          if (leaving) {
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
