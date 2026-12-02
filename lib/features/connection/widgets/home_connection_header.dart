import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Размеры сворачиваемой шапки главного экрана с учётом масштаба текста.
class HomeHeaderGeometry {
  HomeHeaderGeometry._({required this.expanded, required this.compact});

  /// Подбирает развёрнутую и компактную высоты для текущего состояния.
  factory HomeHeaderGeometry.of(
    BuildContext context, {
    required bool showsMetrics,
    required bool showsError,
    required bool hasServerSummary,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final compactButtonHeight = math.max(48.0, 26.0 + 22.0 * scale);
    final compactMetaHeight = showsError
        ? (6.0 + 56.0 * scale)
        : (showsMetrics ? (4.0 + 22.0 * scale) : 0.0);
    final compact = 16.0 + compactButtonHeight + compactMetaHeight + 2.0;

    final dashboardHeight = 28.0 + 62.0 * scale;
    final middleSlot = hasServerSummary
        ? 38.0 + math.max(0.0, scale - 1) * 16.0
        : (64.0 + 48.0 * scale);
    final buttonDiameter = 172.0 + (scale - 1).clamp(0.0, 2.0) * 28.0;
    final errorHeight = showsError ? (12.0 + 60.0 * scale) : 0.0;
    final expanded = math.max(
      compact + 1.0,
      20.0 +
          math.max(0.0, scale - 1) * 64.0 +
          dashboardHeight +
          12.0 +
          middleSlot +
          14.0 +
          buttonDiameter +
          errorHeight,
    );
    return HomeHeaderGeometry._(expanded: expanded, compact: compact);
  }

  /// Высота развёрнутой панели (дашборд + выбранный узел + круглая кнопка).
  final double expanded;

  /// Высота закреплённой компактной кнопки при прокрутке.
  final double compact;

  /// Расстояние прокрутки до полного сворачивания шапки.
  double get collapseExtent => expanded - compact;
}

/// Сворачиваемая шапка: при скролле переводит большую панель в компактную кнопку.
class HomeConnectionHeader extends StatelessWidget {
  /// Создаёт шапку; оба варианта действия вызывают одну команду подключения.
  const HomeConnectionHeader({
    super.key,
    required this.geometry,
    required this.expanded,
    required this.compact,
  });

  /// Геометрия состояний шапки.
  final HomeHeaderGeometry geometry;

  /// Полная панель с дашбордом и круглой кнопкой.
  final Widget expanded;

  /// Компактная кнопка с таймером, трафиком и ошибкой.
  final Widget compact;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
        pinned: true,
        delegate: _HeaderDelegate(
          geometry: geometry,
          expanded: expanded,
          compact: compact,
        ),
      );
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate({
    required this.geometry,
    required this.expanded,
    required this.compact,
  });

  final HomeHeaderGeometry geometry;
  final Widget expanded;
  final Widget compact;

  @override
  double get minExtent => geometry.compact;

  @override
  double get maxExtent => geometry.expanded;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final extent = geometry.collapseExtent;
    final t = extent <= 0 ? 1.0 : (shrinkOffset / extent).clamp(0.0, 1.0);
    final expandedOpacity =
        1.0 - const Interval(0.15, 0.52, curve: Curves.easeOut).transform(t);
    final compactOpacity =
        const Interval(0.50, 0.85, curve: Curves.easeInOut).transform(t);
    final showCompact = t >= 0.50;
    final theme = Theme.of(context);

    return Material(
      color: theme.scaffoldBackgroundColor,
      clipBehavior: Clip.hardEdge,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          if (expandedOpacity > 0)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: maxExtent,
              child: _layer(
                opacity: expandedOpacity,
                interactive: !showCompact,
                child: Transform.translate(
                  offset: Offset(0, -18 * t),
                  child: Transform.scale(
                    scale: lerpDouble(1, 0.88, t)!,
                    alignment: Alignment.topCenter,
                    child: expanded,
                  ),
                ),
              ),
            ),
          if (compactOpacity > 0)
            Positioned(
              left: 0,
              right: 0,
              top: lerpDouble(12, 0, compactOpacity),
              child: _layer(
                opacity: compactOpacity,
                interactive: showCompact,
                child: compact,
              ),
            ),
          if (overlapsContent || t == 1)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Divider(height: 1),
            ),
        ],
      ),
    );
  }

  Widget _layer({
    required double opacity,
    required bool interactive,
    required Widget child,
  }) =>
      ExcludeFocus(
        excluding: !interactive,
        child: ExcludeSemantics(
          excluding: !interactive,
          child: IgnorePointer(
            ignoring: !interactive,
            child: Opacity(opacity: opacity, child: child),
          ),
        ),
      );

  @override
  bool shouldRebuild(covariant _HeaderDelegate oldDelegate) =>
      maxExtent != oldDelegate.maxExtent ||
      minExtent != oldDelegate.minExtent ||
      expanded != oldDelegate.expanded ||
      compact != oldDelegate.compact;
}
