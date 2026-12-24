import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../../servers/models/server_health.dart';
import 'server_health_dot.dart';
import 'server_location.dart' show CountryFlag;

/// Плитка с флагом страны и точкой доступности сервера в углу.
///
/// При подключении/переключении показывает компактный спиннер поверх флага,
/// чтобы правая часть строки не прыгала.
class ServerFlagTile extends StatelessWidget {
  /// Создаёт плитку флага.
  const ServerFlagTile({
    super.key,
    required this.country,
    this.loading = false,
    this.loadingColor,
    this.health,
  });

  /// Код страны или название для локального флага.
  final String? country;

  /// Показывать ли спиннер подключения поверх флага.
  final bool loading;

  /// Цвет спиннера подключения.
  final Color? loadingColor;

  /// Результат проверки доступности; null — точку не показывать.
  final ServerHealthResult? health;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flag = CountryFlag(country: country, size: 19);
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.medium),
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(11),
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
                        dimension: 16,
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
              end: -2,
              bottom: -2,
              child: ServerHealthDot(result: health),
            ),
        ],
      ),
    );
  }
}
