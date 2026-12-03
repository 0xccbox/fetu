import 'package:flutter/material.dart';

/// Ряд широкого layout главного экрана (>=600dp): слева список серверов,
/// справа панель подключения, между ними тонкий разделитель.
class HomeWideRow extends StatelessWidget {
  /// Создаёт ряд широкого layout.
  const HomeWideRow({
    super.key,
    required this.left,
    required this.middle,
    required this.right,
    this.contentWidth = 1120,
    this.columnGap = 1.0,
  });

  /// Левая колонка (список серверов).
  final Widget left;

  /// Разделитель колонок.
  final Widget middle;

  /// Правая колонка (панель подключения).
  final Widget right;

  /// Максимальная ширина содержимого по центру экрана.
  final double contentWidth;

  /// Ширина разделителя между колонками.
  final double columnGap;

  @override
  Widget build(BuildContext context) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: contentWidth),
          child: Row(
            children: [
              Expanded(child: left),
              middle,
              Expanded(child: right),
            ],
          ),
        ),
      );
}
