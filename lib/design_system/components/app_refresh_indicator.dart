import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Обновление жестом «потянуть вниз» с короткой вибрацией на пороге.
///
/// Вибрация срабатывает один раз за жест, когда список уже вытянут
/// достаточно для запуска обновления: это даёт ощутимый «стоп» и помогает
/// отпустить палец осознанно, а не случайно.
class AppRefreshIndicator extends StatefulWidget {
  /// Создаёт индикатор обновления вокруг прокручиваемого содержимого.
  const AppRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.displacement = 40,
    this.edgeOffset = 0,
  });

  /// Действие обновления; индикатор виден, пока его Future не завершится.
  final RefreshCallback onRefresh;

  /// Прокручиваемое содержимое (список, `CustomScrollView`).
  final Widget child;

  /// Отступ индикатора от верхнего края.
  final double displacement;

  /// Смещение зоны жеста (например, под закреплённой шапкой).
  final double edgeOffset;

  @override
  State<AppRefreshIndicator> createState() => _AppRefreshIndicatorState();
}

class _AppRefreshIndicatorState extends State<AppRefreshIndicator> {
  /// Доля высоты вьюпорта, при которой жест считается «взведённым».
  /// Совпадает с порогом Material `RefreshIndicator`.
  static const _armThresholdFraction = 0.25;

  bool _armed = false;

  void _trackOverscroll(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    final threshold = metrics.viewportDimension * _armThresholdFraction;
    if (threshold <= 0) return;
    final overscroll = metrics.minScrollExtent - metrics.pixels;
    final armed = overscroll >= threshold;
    if (armed == _armed) return;
    _armed = armed;
    if (armed) HapticFeedback.lightImpact();
  }

  bool _handleNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      _armed = false;
    } else if (notification is ScrollUpdateNotification ||
        notification is OverscrollNotification) {
      _trackOverscroll(notification.metrics);
    } else if (notification is ScrollEndNotification) {
      _armed = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleNotification,
      child: RefreshIndicator(
        onRefresh: widget.onRefresh,
        displacement: widget.displacement,
        edgeOffset: widget.edgeOffset,
        child: widget.child,
      ),
    );
  }
}
