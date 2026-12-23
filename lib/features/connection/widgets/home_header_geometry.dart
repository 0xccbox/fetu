import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'connection_error_actions.dart';
import 'connection_error_body.dart';

/// Размеры закреплённой шапки главного экрана с учётом масштаба текста.
class HomeHeaderGeometry {
  HomeHeaderGeometry._({
    required this.expanded,
    required this.compact,
    required this.textScale,
    required this.cardHeight,
    required this.miniCardHeight,
  });

  /// Подбирает высоты развёрнутой и компактной шапки.
  factory HomeHeaderGeometry.of(
    BuildContext context, {
    required bool showsError,
    bool showsFix = false,
    ConnectionErrorOffer? errorOffer,
    String? errorMessage,
    double? width,
  }) {
    final scale = (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
      1.0,
      2.2,
    );
    // Свёрнутая карточка: время под бейджем; полоса ошибки выше (текст ошибки).
    final miniCard = 20.0 + 20.0 * scale;
    final compactActive = miniCardTop + miniCard + miniCardBottom;
    final compact = math.max(
      compactActive,
      showsError ? 20.0 + 48.0 * scale : 0.0,
    );
    // Обычные состояния — фиксированная высота, чтобы список не прыгал.
    // Ошибка измеряется по фактическому тексту и кнопкам: они переносятся на
    // следующую строку, а не обрезаются.
    final double budget;
    if (showsError && errorOffer != null && errorMessage != null) {
      final screenWidth = width ?? MediaQuery.sizeOf(context).width;
      final cardWidth = math.max(0.0, screenWidth - 32);
      final bodyHeight = ConnectionErrorBody.estimateHeight(
        context,
        message: errorMessage,
        offer: errorOffer,
        cardWidth: cardWidth,
      );
      budget = 34.0 + math.max(72.0, bodyHeight) + 2.0;
    } else {
      final fixRow = showsError && showsFix ? 52.0 * scale : 0.0;
      budget = 10.0 + (82.0 + 26.0 * scale) + 6.0 + fixRow;
    }
    final expanded = math.max(compact + 1.0, budget);
    return HomeHeaderGeometry._(
      expanded: expanded,
      compact: compact,
      textScale: scale,
      cardHeight: math.max(72.0, 31.0 + 40.0 * scale),
      miniCardHeight: miniCard,
    );
  }

  /// Отступ верхней грани карточки в развёрнутом виде (под бейджем).
  static const double expandedCardTop = 18;

  /// Отступ верхней грани карточки в свёрнутом виде.
  static const double miniCardTop = 13;

  /// Отступ нижней грани карточки от низа полосы в свёрнутом виде.
  static const double miniCardBottom = 5;

  /// Высота развёрнутой шапки (единый дашборд).
  final double expanded;

  /// Высота закреплённой компактной полосы.
  final double compact;

  /// Масштаб текста, ограниченный [1; 2.2].
  final double textScale;

  /// Высота карточки дашборда в развёрнутом виде.
  final double cardHeight;

  /// Высота карточки дашборда в свёрнутом виде.
  final double miniCardHeight;

  /// Расстояние прокрутки до полного сворачивания.
  double get collapseExtent => expanded - compact;
}
