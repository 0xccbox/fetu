import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/connection_controller.dart';
import '../models/connection_metrics.dart';

/// Круглая кнопка подключения с ореолом, градиентом и таймером сессии.
class ConnectionButton extends StatelessWidget {
  /// Создаёт основную кнопку с действием текущего экрана.
  const ConnectionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.nodeName,
  });

  /// Локализованное название действия.
  final String label;

  /// Иконка действия, если туннель не активен.
  final IconData icon;

  /// Действие по нажатию. Null блокирует кнопку на время операции.
  final VoidCallback? onPressed;

  /// Имя выбранного или активного узла для скринридера.
  final String? nodeName;

  @override
  Widget build(BuildContext context) {
    final (state, seconds) = context.select((ConnectionController c) {
      final state = c.state;
      return (state, state.isActive ? c.metrics.connectionDuration : null);
    });
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final active = state.isActive;
    final busy = state.isTransitioning;
    final isAdd = icon == Icons.add_link_rounded;
    final isSelect = icon == Icons.dns_outlined;
    final useSelectSurface = isSelect && !active && !busy;
    final accent = active ? AppColors.statusConnected : AppColors.accentCool;
    final gradient = busy
        ? null
        : active
            ? AppColors.connectedGradient
            : useSelectSurface
                ? (isDark
                    ? AppColors.selectButtonDarkGradient
                    : AppColors.selectButtonLightGradient)
                : AppColors.connectButtonGradient;
    final foreground = busy || useSelectSurface
        ? theme.colorScheme.onSurface
        : AppColors.onConnectGradient;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final diameter = 172.0 + (scale - 1).clamp(0.0, 2.0) * 28;
    final ringOpacity =
        busy ? 0.14 : (!useSelectSurface || active || isAdd ? 0.20 : 0.12);
    final timer = seconds == null
        ? null
        : ConnectionMetrics.formatDuration(seconds, alwaysShowHours: true);
    final action = busy ? null : onPressed;
    final name = nodeName;

    return Semantics(
      button: true,
      enabled: action != null,
      label: name == null ? label : '$label, $name',
      value: timer,
      excludeSemantics: true,
      onTap: action,
      child: SizedBox.square(
        dimension: diameter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withOpacity(ringOpacity * 0.45),
            border: Border.all(
              color: accent.withOpacity(ringOpacity),
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surface,
                gradient: gradient,
                border: Border.all(
                  color: accent.withOpacity(
                    busy ? 0.55 : (useSelectSurface ? 0.75 : 0.9),
                  ),
                  width: useSelectSurface ? 1.5 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withOpacity(
                      busy ? 0.14 : (useSelectSurface ? 0.18 : 0.34),
                    ),
                    blurRadius: 26,
                    spreadRadius: !useSelectSurface && !busy ? 2 : 0,
                  ),
                ],
              ),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  backgroundColor: AppColors.transparent,
                  disabledBackgroundColor: AppColors.transparent,
                  foregroundColor: foreground,
                  disabledForegroundColor: foreground,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                ),
                onPressed: action,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy)
                      SizedBox.square(
                        dimension: 32,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: foreground,
                        ),
                      )
                    else
                      Icon(
                        active ? Icons.power_settings_new : icon,
                        size: timer != null ? 30 : 38,
                      ),
                    if (timer != null) ...[
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          timer,
                          style: AppTypography.monoLarge.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: timer != null ? 2 : 8),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: timer != null ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: (timer != null
                              ? AppTypography.labelSmall
                              : AppTypography.labelMedium)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
