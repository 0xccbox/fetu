import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';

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
  ///
  /// Material `RefreshIndicator` набирает полный цвет, когда его
  /// `_positionController` проходит `Interval(0, 1 / 1.5)`:
  /// `0.25 / 1.5` от высоты вьюпорта — момент, когда обновление уже
  /// гарантированно сработает при отпускании.
  static const _armThresholdFraction = 0.25 / 1.5;

  /// Вибрация уже была в этом жесте (не повторяем при колебаниях у порога).
  bool _hapticFired = false;

  /// Жест начался у верхней границы — только такой может взвести обновление.
  bool _dragStartedAtTop = false;

  /// Обновление уже выполняется: индикатор Material повторный жест не примет.
  bool _refreshing = false;

  /// Короткая пауза после отпускания/завершения: Material ещё доигрывает
  /// snap/done и новый жест не принимает — вибрация здесь была бы ложной.
  bool _coolingDown = false;
  Timer? _cooldownTimer;

  void _startCooldown(Duration duration) {
    _cooldownTimer?.cancel();
    _coolingDown = true;
    _cooldownTimer = Timer(duration, () {
      _coolingDown = false;
      _cooldownTimer = null;
    });
  }

  Future<void> _handleRefresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await widget.onRefresh();
    } finally {
      _refreshing = false;
      // Удалённый во время обновления виджет не должен оставлять таймер.
      if (mounted) {
        // Даём индикатору доиграть исчезновение, прежде чем снова вибрировать.
        _startCooldown(AppMotion.slow);
      }
    }
  }

  void _trackOverscroll(ScrollMetrics metrics) {
    if (_hapticFired ||
        _refreshing ||
        _coolingDown ||
        metrics.axis != Axis.vertical) {
      return;
    }
    final threshold = metrics.viewportDimension * _armThresholdFraction;
    if (threshold <= 0) return;
    final overscroll = metrics.minScrollExtent - metrics.pixels;
    if (overscroll < threshold) return;
    _hapticFired = true;
    HapticFeedback.lightImpact();
  }

  bool _handleNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      _hapticFired = false;
      // То же условие, что у RefreshIndicator (onEdge): обычный жест из
      // середины списка, даже доведённый до верха, обновление не запускает.
      _dragStartedAtTop = notification.dragDetails != null &&
          notification.metrics.extentBefore == 0.0;
    } else if (notification is ScrollUpdateNotification ||
        notification is OverscrollNotification) {
      final dragDetails = notification is ScrollUpdateNotification
          ? notification.dragDetails
          : (notification as OverscrollNotification).dragDetails;
      if (!_dragStartedAtTop || dragDetails == null) return false;
      _trackOverscroll(notification.metrics);
    } else if (notification is ScrollEndNotification) {
      final wasArmed = _hapticFired;
      _hapticFired = false;
      _dragStartedAtTop = false;
      // Если порог был достигнут, индикатор сейчас в snap или canceled:
      // его анимация ещё не даёт начать новое обновление.
      if (wasArmed) _startCooldown(AppMotion.standard);
    }
    return false;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleNotification,
      child: RefreshIndicator(
        onRefresh: _handleRefresh,
        displacement: widget.displacement,
        edgeOffset: widget.edgeOffset,
        child: widget.child,
      ),
    );
  }
}
