/// Декоративные «призрачные» строки-заглушки под карточкой пустого состояния.
library;

import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Параметры одной декоративной строки-заглушки сервера.
class ServersEmptyGhostRowSpec {
  /// Создаёт параметры декоративной строки.
  const ServersEmptyGhostRowSpec({
    required this.opacity,
    required this.nameWidth,
    required this.subWidth,
    required this.trailingWidth,
    this.highlighted = false,
    this.hasDivider = true,
  });

  /// Прозрачность строки-заглушки.
  final double opacity;

  /// Ширина полосы-имени.
  final double nameWidth;

  /// Ширина подписи под именем.
  final double subWidth;

  /// Ширина правой пилюли-заглушки.
  final double trailingWidth;

  /// Подсвечивать ли строку как активную.
  final bool highlighted;

  /// Рисовать ли разделитель снизу.
  final bool hasDivider;
}

/// Декоративная строка-заглушка в форме строки сервера.
class ServersEmptyGhostRow extends StatelessWidget {
  /// Создаёт строку по заданным параметрам [spec].
  const ServersEmptyGhostRow({super.key, required this.spec});

  /// Параметры отображения строки-заглушки.
  final ServersEmptyGhostRowSpec spec;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final brand = AppColors.brandFor(theme.brightness);
    final highlighted = spec.highlighted;

    Widget bar(double width, double height, Color color) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        );

    final rowFill = highlighted
        ? brand.withValues(alpha: isDark ? 0.14 : 0.10)
        : AppColors.transparent;
    final rowBorder = highlighted
        ? Border.all(color: brand.withValues(alpha: isDark ? 0.34 : 0.28))
        : null;
    final badgeFill = highlighted
        ? brand.withValues(alpha: isDark ? 0.22 : 0.16)
        : onSurface.withValues(alpha: isDark ? 0.12 : 0.08);
    final badgeBorder = highlighted
        ? brand.withValues(alpha: isDark ? 0.42 : 0.32)
        : onSurface.withValues(alpha: isDark ? 0.18 : 0.14);
    final iconColor =
        highlighted ? brand : onSurface.withValues(alpha: isDark ? 0.56 : 0.46);
    final nameColor = onSurface.withValues(
      alpha: highlighted ? (isDark ? 0.32 : 0.24) : (isDark ? 0.26 : 0.20),
    );
    final subColor = highlighted
        ? brand.withValues(alpha: isDark ? 0.65 : 0.55)
        : onSurface.withValues(alpha: isDark ? 0.16 : 0.13);
    final pillFill = highlighted
        ? brand.withValues(alpha: isDark ? 0.20 : 0.14)
        : onSurface.withValues(alpha: isDark ? 0.11 : 0.08);
    final signalColor =
        highlighted ? brand : brand.withValues(alpha: isDark ? 0.62 : 0.52);

    return Opacity(
      opacity: spec.opacity,
      child: Column(
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            decoration: BoxDecoration(
              color: rowFill,
              borderRadius: BorderRadius.circular(14),
              border: rowBorder,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: badgeFill,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: badgeBorder),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.public_rounded,
                      size: 19,
                      color: iconColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      bar(spec.nameWidth, 11, nameColor),
                      const SizedBox(height: 6),
                      bar(spec.subWidth, 7.5, subColor),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: spec.trailingWidth,
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: pillFill,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.signal_cellular_alt_rounded,
                        size: 13,
                        color: signalColor,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: bar(
                          16,
                          6,
                          highlighted
                              ? brand.withValues(alpha: isDark ? 0.55 : 0.45)
                              : onSurface.withValues(
                                  alpha: isDark ? 0.18 : 0.14,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (spec.hasDivider)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 58, end: 10),
              child: Divider(
                height: 1,
                thickness: 1,
                color: onSurface.withValues(alpha: isDark ? 0.14 : 0.11),
              ),
            )
          else if (highlighted)
            const SizedBox(height: 4),
        ],
      ),
    );
  }
}
