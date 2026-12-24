import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_palette.dart';

/// Фирменный геометрический знак Fetu: монограмма «F + сквозной маршрут».
///
/// Единая векторная геометрия повторяет иконку приложения, шторку и сплеш-экран.
/// С [showTile] рисуется в фирменной тёмной капсуле-плитке, без него — как
/// чистый знак поверх любого фона.
class FetuLogo extends StatelessWidget {
  /// Создаёт логотип заданного размера [size].
  const FetuLogo({
    super.key,
    this.size = 48,
    this.showTile = true,
    this.monochrome = false,
    this.primaryColor,
    this.accentColor,
  });

  /// Размер квадратной области логотипа.
  final double size;

  /// Рисовать ли тёмную скруглённую плитку позади знака.
  final bool showTile;

  /// Одноцветный режим (без мятного градиента).
  final bool monochrome;

  /// Переопределение цвета основы буквы F.
  final Color? primaryColor;

  /// Переопределение цвета сквозного маршрута.
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final resolvedPrimary = primaryColor ??
        (showTile ? AppColors.darkTextPrimary : context.palette.textPrimary);
    final resolvedAccent = accentColor ??
        (monochrome
            ? resolvedPrimary
            : (showTile ? AppColors.brand : AppColors.brandFor(brightness)));
    final resolvedAccentAlt =
        monochrome || !showTile ? resolvedAccent : AppColors.accentCoolAlt;

    return Semantics(
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _FetuLogoPainter(
            showTile: showTile,
            primary: resolvedPrimary,
            accent: resolvedAccent,
            accentAlt: resolvedAccentAlt,
          ),
        ),
      ),
    );
  }
}

class _FetuLogoPainter extends CustomPainter {
  const _FetuLogoPainter({
    required this.showTile,
    required this.primary,
    required this.accent,
    required this.accentAlt,
  });

  final bool showTile;
  final Color primary;
  final Color accent;
  final Color accentAlt;

  static const double _grid = 108;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    if (showTile) {
      final rrect = RRect.fromRectAndRadius(
        Offset.zero & Size(s, s),
        Radius.circular(s * 0.24),
      );
      final bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(s, s),
          const [Color(0xFF121926), AppColors.darkBackground],
        );
      canvas.drawRRect(rrect, bgPaint);

      final glowPaint = Paint()
        ..shader = ui.Gradient.radial(
          Offset(s * 0.56, s * 0.56),
          s * 0.58,
          [
            AppColors.brand.withValues(alpha: 0.18),
            AppColors.brand.withValues(alpha: 0.0),
          ],
        );
      canvas.drawRRect(rrect, glowPaint);

      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s / 64).clamp(1.0, 2.0)
        ..color = AppColors.darkBorder.withValues(alpha: 0.7);
      canvas.drawRRect(rrect, borderPaint);
    }

    final glyphScale = showTile ? 0.94 : 1.18;
    canvas.save();
    canvas.translate(s / 2, s / 2);
    canvas.scale((s / _grid) * glyphScale);
    canvas.translate(-_grid / 2, -_grid / 2);

    final primaryPaint = Paint()..color = primary;
    canvas.drawPath(_buildTopShell(), primaryPaint);
    canvas.drawPath(_buildBottomStem(), primaryPaint);

    final routePaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(25.3, 48.8),
        const Offset(72.0, 66.1),
        [accentAlt, accent],
      );
    canvas.drawPath(_buildThroughRoute(), routePaint);
    canvas.restore();
  }

  static Path _buildTopShell() => Path()
    ..moveTo(34.5, 34)
    ..cubicTo(34.5, 29.0, 38.5, 25, 43.5, 25)
    ..lineTo(80.5, 25)
    ..lineTo(71.0, 36.5)
    ..lineTo(46.0, 36.5)
    ..lineTo(46.0, 44.5)
    ..lineTo(34.5, 49.5)
    ..close();

  static Path _buildBottomStem() => Path()
    ..moveTo(34.5, 68.4)
    ..lineTo(46.0, 63.4)
    ..lineTo(46.0, 78.5)
    ..cubicTo(46.0, 81.0, 44.0, 83, 41.5, 83)
    ..lineTo(39.0, 83)
    ..cubicTo(36.5, 83, 34.5, 81.0, 34.5, 78.5)
    ..close();

  static Path _buildThroughRoute() => Path()
    ..moveTo(27.0, 57.1)
    ..lineTo(44.7, 49.4)
    ..cubicTo(45.6, 49.0, 46.5, 48.8, 47.5, 48.8)
    ..lineTo(72.0, 48.8)
    ..lineTo(64.0, 58.8)
    ..lineTo(46.7, 58.8)
    ..lineTo(29.9, 66.1)
    ..cubicTo(27.7, 67.0, 25.3, 65.5, 25.3, 63.1)
    ..lineTo(25.3, 60.0)
    ..cubicTo(25.3, 58.7, 26.0, 57.6, 27.0, 57.1)
    ..close();

  @override
  bool shouldRepaint(_FetuLogoPainter oldDelegate) =>
      showTile != oldDelegate.showTile ||
      primary != oldDelegate.primary ||
      accent != oldDelegate.accent ||
      accentAlt != oldDelegate.accentAlt;
}
