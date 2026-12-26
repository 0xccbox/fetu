import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../models/protection_template.dart';
import 'connection_status_view.dart';
import 'home_header_geometry.dart';
import 'status_dashboard_card.dart' show CollapsingStatusCard;

/// Сворачиваемая шапка: при скролле переводит большую панель в компактную кнопку.
class HomeConnectionHeader extends StatelessWidget {
  /// Создаёт шапку; оба варианта показывают одно и то же состояние.
  const HomeConnectionHeader({
    super.key,
    required this.geometry,
    required this.expanded,
    required this.compact,
    this.showsTemplates = false,
    this.activeTemplate,
  });

  /// Геометрия состояний шапки.
  final HomeHeaderGeometry geometry;

  /// Полная панель статуса и дашборда сессии.
  final Widget expanded;

  /// Компактная полоса статуса и таймера.
  final Widget compact;

  /// Нужно ли плавно растворять нижнюю полосу шаблонов при прокрутке.
  final bool showsTemplates;

  /// Активный шаблон защиты.
  final ProtectionTemplate? activeTemplate;

  @override
  Widget build(BuildContext context) => SliverPersistentHeader(
        pinned: true,
        delegate: _HeaderDelegate(
          geometry: geometry,
          expanded: expanded,
          compact: compact,
          showsTemplates: showsTemplates,
          activeTemplate: activeTemplate,
        ),
      );
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate({
    required this.geometry,
    required this.expanded,
    required this.compact,
    required this.showsTemplates,
    required this.activeTemplate,
  });

  final HomeHeaderGeometry geometry;
  final Widget expanded;
  final Widget compact;
  final bool showsTemplates;
  final ProtectionTemplate? activeTemplate;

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
    return _HeaderBody(
      geometry: geometry,
      expanded: expanded,
      compact: compact,
      showsTemplates: showsTemplates,
      activeTemplate: activeTemplate,
      t: t,
      overlapsContent: overlapsContent,
    );
  }

  @override
  bool shouldRebuild(covariant _HeaderDelegate oldDelegate) =>
      maxExtent != oldDelegate.maxExtent ||
      minExtent != oldDelegate.minExtent ||
      expanded != oldDelegate.expanded ||
      compact != oldDelegate.compact ||
      showsTemplates != oldDelegate.showsTemplates ||
      activeTemplate != oldDelegate.activeTemplate;
}

/// Тело шапки: живая сессия плавно «сжимается», остальные состояния — кроссфейд.
class _HeaderBody extends StatelessWidget {
  const _HeaderBody({
    required this.geometry,
    required this.expanded,
    required this.compact,
    required this.showsTemplates,
    required this.activeTemplate,
    required this.t,
    required this.overlapsContent,
  });

  final HomeHeaderGeometry geometry;
  final Widget expanded;
  final Widget compact;
  final bool showsTemplates;
  final ProtectionTemplate? activeTemplate;
  final double t;
  final bool overlapsContent;

  // Короткая «мёртвая зона» в начале скролла: случайные микродвижения при
  // свайпе вправо-влево или тапе по серверу не трясут и не сжимают карточку.
  static const double _morphStartT = 0.08;

  @override
  Widget build(BuildContext context) {
    final view = ConnectionStatusView.watch(context);
    final theme = Theme.of(context);
    final effectiveT =
        ((t - _morphStartT) / (1.0 - _morphStartT)).clamp(0.0, 1.0);
    final easedT = Curves.easeInOutCubic.transform(effectiveT);
    // Для активной сессии между крайними точками карточка сжимается сама.
    final morph = view.active && effectiveT > 0 && t < 1;

    final expandedOpacity = 1.0 -
        const Interval(0.18, 0.58, curve: Curves.easeOut).transform(effectiveT);
    final compactOpacity = const Interval(0.48, 0.88, curve: Curves.easeInOut)
        .transform(effectiveT);
    final showCompact = effectiveT >= 0.50;

    return Material(
      color: theme.scaffoldBackgroundColor,
      clipBehavior: Clip.hardEdge,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          if (morph)
            Positioned.fill(
              child: CollapsingStatusCard(
                view: view,
                t: effectiveT,
                showsTemplates: showsTemplates,
                activeTemplate: activeTemplate,
              ),
            )
          else ...[
            if (expandedOpacity > 0)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: geometry.expanded,
                child: _layer(
                  opacity: expandedOpacity,
                  interactive: !showCompact,
                  child: Transform.translate(
                    offset: Offset(0, -12 * easedT),
                    child: Transform.scale(
                      scale: lerpDouble(1, 0.94, easedT)!,
                      alignment: Alignment.topCenter,
                      child: expanded,
                    ),
                  ),
                ),
              ),
            if (compactOpacity > 0)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.center,
                  child: Transform.translate(
                    offset: Offset(0, lerpDouble(12, 0, compactOpacity)!),
                    child: _layer(
                      opacity: compactOpacity,
                      interactive: showCompact,
                      child: compact,
                    ),
                  ),
                ),
              ),
          ],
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
}
