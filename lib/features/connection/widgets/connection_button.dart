import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/connection_controller.dart';
import '../models/connection_metrics.dart';

/// Круглая кнопка подключения V4: один круг без ореола.
///
/// Внутри только иконка действия. Когда туннель поднят, вместо иконки
/// показывается таймер сессии. Название действия доступно через [Semantics].
class ConnectionButton extends StatelessWidget {
  /// Создаёт основную кнопку с действием текущего экрана.
  const ConnectionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  /// Доступное название действия; видимым становится только для «добавить».
  final String label;

  /// Иконка действия; состояние подключения уточняется по контроллеру.
  final IconData icon;

  /// Действие по нажатию; null, если выполняется операция.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final (state, seconds) = context.select(
      (ConnectionController c) => (c.state, c.metrics.connectionDuration),
    );
    final theme = Theme.of(context);
    final isAdd = icon == Icons.add_link_rounded;
    final isRefresh = icon == Icons.refresh_rounded;
    final isSelect = icon == Icons.dns_outlined;
    final active = state.isActive;
    final busy = state.isTransitioning;
    // Подпись видна в покое: по иконке одной не понятно, что это «Старт».
    final showLabel = !active && !busy;
    final ready = !active && !busy && !isAdd && !isRefresh && !isSelect;

    final borderColor = active
        ? AppColors.statusConnected
        : busy
            ? AppColors.statusConnecting
            : (ready || isAdd)
                ? AppColors.accentCool
                : AppColors.statusDisconnected;
    final foreground = active
        ? AppColors.onConnectGradient
        : (ready || isAdd)
            ? AppColors.accentCool
            : theme.colorScheme.onSurfaceVariant;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final diameter = 168.0 + (scale - 1) * 32;
    final timerStyle = AppTypography.monoLarge.copyWith(
      color: foreground,
      fontWeight: FontWeight.w700,
    );

    return Semantics(
      button: true,
      enabled: onPressed != null && !busy,
      label: label,
      excludeSemantics: true,
      onTap: onPressed == null || busy ? null : onPressed,
      child: SizedBox.square(
        dimension: diameter,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ready || isAdd
                ? AppColors.accentCool.withOpacity(0.12)
                : theme.colorScheme.surface,
            gradient: active ? AppColors.connectedGradient : null,
            border: Border.all(
              color: borderColor.withOpacity(active ? 0.9 : 0.7),
              width: ready || isAdd ? 2 : 1.5,
            ),
          ),
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              backgroundColor: AppColors.transparent,
              disabledBackgroundColor: AppColors.transparent,
              foregroundColor: foreground,
              disabledForegroundColor: foreground,
              padding: const EdgeInsets.all(12),
            ),
            onPressed: busy ? null : onPressed,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  SizedBox.square(
                    dimension: 36,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: foreground,
                    ),
                  )
                else if (active)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      ConnectionMetrics.formatDuration(
                        seconds,
                        alwaysShowHours: true,
                      ),
                      style: timerStyle,
                    ),
                  )
                else
                  Icon(icon, size: 52),
                if (showLabel) ...[
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMedium
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
