import 'package:flutter/widgets.dart';

import 'app_breakpoints.dart';

/// Центрирует содержимое и ограничивает его ширину [maxWidth].
///
/// На телефоне ничего не меняет, в широком окне Windows не даёт форме
/// растягиваться на весь монитор. Высота не ограничивается.
class AdaptiveBody extends StatelessWidget {
  /// Создаёт ограничитель ширины для [child].
  const AdaptiveBody({
    super.key,
    required this.child,
    this.maxWidth = AppBreakpoints.formMaxWidth,
  });

  /// Содержимое экрана.
  final Widget child;

  /// Максимальная ширина содержимого.
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// Центрирует группу слайверов в `CustomScrollView` с лимитом ширины.
///
/// В отличие от [AdaptiveBody], шапка (`SliverAppBar`) остаётся на всю
/// ширину окна, а полоса прокрутки — у края окна.
class AdaptiveSliverBody extends StatelessWidget {
  /// Создаёт группу из [slivers] шириной не больше [maxWidth].
  const AdaptiveSliverBody({
    super.key,
    required this.slivers,
    this.maxWidth = AppBreakpoints.formMaxWidth,
  });

  /// Слайверы содержимого.
  final List<Widget> slivers;

  /// Максимальная ширина содержимого.
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, constraints) => SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: AppBreakpoints.gutterFor(
              constraints.crossAxisExtent,
              maxWidth,
            ),
          ),
          sliver: SliverMainAxisGroup(slivers: slivers),
        ),
      );
}
