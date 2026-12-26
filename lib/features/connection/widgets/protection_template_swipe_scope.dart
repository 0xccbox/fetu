part of 'dashboard_template_bar.dart';

/// Обрабатывает горизонтальный свайп по телу дашборда для переключения шаблона.
///
/// Не мешает вертикальной прокрутке и pull-to-refresh: арена жестов Flutter
/// разделяет горизонтальную и вертикальную оси автоматически.
class ProtectionTemplateSwipeScope extends StatefulWidget {
  /// Создаёт обёртку для [child]; при [onSelect] == null жест отключён.
  const ProtectionTemplateSwipeScope({
    super.key,
    required this.activeTemplate,
    required this.onSelect,
    required this.child,
    this.distanceThreshold = 24,
    this.velocityThreshold = 120,
  });

  /// Текущий шаблон.
  final ProtectionTemplate? activeTemplate;

  /// Колбэк выбора нового шаблона.
  final ValueChanged<ProtectionTemplate>? onSelect;

  /// Минимальная дистанция свайпа в dp.
  final double distanceThreshold;

  /// Минимальная скорость взмаха в px/s.
  final double velocityThreshold;

  /// Дочерний виджет.
  final Widget child;

  @override
  State<ProtectionTemplateSwipeScope> createState() =>
      _ProtectionTemplateSwipeScopeState();
}

class _ProtectionTemplateSwipeScopeState
    extends State<ProtectionTemplateSwipeScope> {
  double? _startX;
  double _dragDx = 0;

  void _handleDragStart(DragStartDetails details) {
    _startX = details.localPosition.dx;
    _dragDx = 0;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final startX = _startX;
    _dragDx = startX == null
        ? _dragDx + details.delta.dx
        : details.localPosition.dx - startX;
  }

  void _handleDragEnd(DragEndDetails details) {
    final dx = _dragDx;
    _startX = null;
    _dragDx = 0;
    final callback = widget.onSelect;
    if (callback == null) return;
    final velocity = details.primaryVelocity ?? 0;
    final double signal;
    if (velocity.abs() >= widget.velocityThreshold) {
      signal = velocity;
    } else if (dx.abs() >= widget.distanceThreshold) {
      signal = dx;
    } else {
      return;
    }
    final next = DashboardTemplateBar.nextForHorizontalDelta(
      context,
      current: widget.activeTemplate,
      delta: signal,
    );
    if (next == null) return;
    HapticFeedback.selectionClick();
    callback(next);
  }

  void _handleDragCancel() {
    _startX = null;
    _dragDx = 0;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onSelect != null;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: enabled ? _handleDragStart : null,
      onHorizontalDragUpdate: enabled ? _handleDragUpdate : null,
      onHorizontalDragEnd: enabled ? _handleDragEnd : null,
      onHorizontalDragCancel: enabled ? _handleDragCancel : null,
      child: widget.child,
    );
  }
}
