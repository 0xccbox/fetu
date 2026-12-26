import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../servers/models/server_health.dart';
import 'server_health_dot.dart';
import 'server_location.dart' show CountryFlag;

/// Мягкая скруглённая капсула с флагом страны и тихой точкой доступности.
///
/// Форма (`borderRadius: 12`) повторяет капсулу протокола справа («Авто ▾»).
/// Когда строка сервера уже подсвечена (подключён или подключается), внутренняя
/// подложка под флагом убирается, чтобы не было двойного выделения.
class ServerFlagTile extends StatelessWidget {
  /// Создаёт плитку флага.
  const ServerFlagTile({
    super.key,
    required this.country,
    this.loading = false,
    this.loadingColor,
    this.health,
    this.highlighted = false,
    this.dotRingColor,
  });

  /// Код страны или название для локального флага.
  final String? country;

  /// Показывать ли спиннер подключения поверх флага.
  final bool loading;

  /// Цвет спиннера подключения.
  final Color? loadingColor;

  /// Результат проверки доступности; null — точку не показывать.
  final ServerHealthResult? health;

  /// Подсвечена ли сама строка сервера (убирает вложенную подложку флага).
  final bool highlighted;

  /// Цвет выреза вокруг точки доступности (фон строки).
  final Color? dotRingColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flag = CountryFlag(country: country, size: 19);
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.medium),
      width: 40,
      height: 30,
      decoration: BoxDecoration(
        color: highlighted
            ? AppColors.transparent
            : scheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: loading
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(opacity: 0.22, child: flag),
                      SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: loadingColor ?? scheme.primary,
                        ),
                      ),
                    ],
                  )
                : flag,
          ),
          if (!loading && health != null)
            PositionedDirectional(
              start: -2.5,
              top: -2.5,
              child: ServerHealthDot(
                result: health,
                ringColor: dotRingColor,
              ),
            ),
        ],
      ),
    );
  }
}
