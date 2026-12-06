import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../models/connection_metrics.dart';
import 'connection_status_view.dart';

/// Единый дашборд сессии: аккуратный верхний бейдж-статус и 3 показателя.
///
/// Обрамление карточки подсвечивается при активном VPN.
/// Сверху по центру верхней границы расположен компактный ярлычок статуса
/// («Защищено» / «Отключено»). Внутри — отдача слева, время по центру, загрузка справа.
class StatusDashboardCard extends StatelessWidget {
  /// Создаёт дашборд по снимку состояния.
  const StatusDashboardCard({
    super.key,
    required this.view,
    this.needsSubscription = false,
  });

  /// Снимок состояния туннеля.
  final ConnectionStatusView view;

  /// Нет ни одного сервера: вместо «нажмите на сервер» зовём добавить подписку.
  final bool needsSubscription;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tone = view.tone;
    final active = view.active;
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);

    final borderColor = switch (tone) {
      StatusTone.on => brand.withOpacity(isDark ? 0.70 : 0.78),
      StatusTone.progress => brand.withOpacity(0.50),
      StatusTone.error => scheme.error.withOpacity(0.55),
      StatusTone.off => scheme.outlineVariant.withOpacity(0.35),
    };

    final fillColor = switch (tone) {
      StatusTone.on => brand.withOpacity(isDark ? 0.12 : 0.08),
      StatusTone.progress => brand.withOpacity(0.06),
      StatusTone.error => scheme.error.withOpacity(0.06),
      StatusTone.off => scheme.onSurface.withOpacity(0.03),
    };

    final timeValue = active
        ? ConnectionMetrics.formatDurationCompact(view.duration)
        : '00:00';
    final trafficText = ConnectionMetrics.formatTrafficMbGb(view.totalTraffic);

    // Подсказка выключенного состояния; ошибка и переходы остаются как есть.
    final promptAdd = needsSubscription && tone == StatusTone.off;
    final hintText = promptAdd
        ? l10n.homeStatusEmptyHint
        : (view.subtitle(l10n) ?? l10n.homeStatusOffHint);

    final statusText = switch (tone) {
      StatusTone.on => l10n.homeStatusProtected,
      StatusTone.progress => l10n.statusConnecting,
      StatusTone.error => l10n.statusError,
      // Без серверов защищать нечего: нейтральный статус вместо тревожного.
      StatusTone.off => promptAdd ? l10n.homeStatusSetup : l10n.homeStatusOff,
    };

    return Semantics(
      container: true,
      label: active
          ? '$statusText. '
              '${l10n.telemetryUpload}: ${ConnectionMetrics.formatSpeed(view.upload)}, '
              '${l10n.metricTime}: $timeValue, '
              '${l10n.telemetryDownload}: ${ConnectionMetrics.formatSpeed(view.download)}, '
              '$trafficText'
          : '$statusText. $hintText',
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1.0,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 11, bottom: 11),
              child: AnimatedContainer(
                duration: AppMotion.medium,
                constraints: const BoxConstraints(minHeight: 72),
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: borderColor,
                    width: active ? 1.3 : 1.0,
                  ),
                ),
                child: active
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(8, 15, 8, 16),
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              // 1. Слева: Отдача
                              Expanded(
                                child: _StatColumn(
                                  icon: Icons.north_rounded,
                                  label: l10n.telemetryUpload,
                                  value: ConnectionMetrics.formatSpeed(
                                    view.upload,
                                  ),
                                ),
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 1,
                                indent: 4,
                                endIndent: 4,
                                color: scheme.onSurface.withOpacity(0.08),
                              ),
                              // 2. По центру: Время без лишней подписи
                              Expanded(
                                child: _TimerColumn(value: timeValue),
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 1,
                                indent: 4,
                                endIndent: 4,
                                color: scheme.onSurface.withOpacity(0.08),
                              ),
                              // 3. Справа: Загрузка
                              Expanded(
                                child: _StatColumn(
                                  icon: Icons.south_rounded,
                                  label: l10n.telemetryDownload,
                                  value: ConnectionMetrics.formatSpeed(
                                    view.download,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                tone == StatusTone.error
                                    ? Icons.error_outline_rounded
                                    : promptAdd
                                        ? Icons.add_link_rounded
                                        : Icons.touch_app_outlined,
                                size: 15,
                                color: tone == StatusTone.error
                                    ? scheme.error
                                    : scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  hintText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: tone == StatusTone.error
                                        ? scheme.error
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            // Маленький аккуратный бейдж статуса сверху по центру
            Positioned(
              top: 0,
              child: _NotchBadge(
                tone: tone,
                label: statusText,
              ),
            ),
            if (active)
              Positioned(
                bottom: 0,
                child: _TrafficPill(label: trafficText),
              ),
          ],
        ),
      ),
    );
  }
}

/// Матовая нижняя капсула трафика (Вариант 1: серая иконка, белый/тёмный текст).
class _TrafficPill extends StatelessWidget {
  const _TrafficPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    return _NotchPill(
      icon: Icons.swap_vert_rounded,
      label: label,
      fillColor:
          isDark ? AppColors.brandContainerDark : AppColors.brandContainerLight,
      borderColor: brand.withOpacity(isDark ? 0.65 : 0.72),
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
      bold: true,
      tabular: true,
    );
  }
}

/// Единый компактный ярлычок-капсула, врезанный в верхнюю или нижнюю грань карточки.
class _NotchPill extends StatelessWidget {
  const _NotchPill({
    required this.icon,
    required this.label,
    required this.fillColor,
    required this.borderColor,
    required this.iconColor,
    required this.textColor,
    required this.bold,
    this.tabular = false,
  });

  final IconData icon;
  final String label;
  final Color fillColor;
  final Color borderColor;
  final Color iconColor;
  final Color textColor;
  final bool bold;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 0.9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 11.5, color: iconColor),
              const SizedBox(width: 4.5),
              Text(
                label,
                style: (tabular
                        ? AppTypography.tabularNums
                        : AppTypography.caption)
                    .copyWith(
                  fontSize: 11,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  color: textColor,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Аккуратный маленький бейдж статуса («горка-ярлычок»), врезанный в верхнюю грань.
class _NotchBadge extends StatelessWidget {
  const _NotchBadge({
    required this.tone,
    required this.label,
  });

  final StatusTone tone;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = tone.color(theme);
    final active = tone == StatusTone.on;

    final icon = switch (tone) {
      StatusTone.on => Icons.verified_user_rounded,
      StatusTone.progress => Icons.sync_rounded,
      StatusTone.error => Icons.gpp_maybe_rounded,
      StatusTone.off => Icons.shield_outlined,
    };

    if (active) {
      final fg = AppColors.onBrandFor(theme.brightness);
      return _NotchPill(
        icon: icon,
        label: label,
        fillColor: color,
        borderColor: color,
        iconColor: fg,
        textColor: fg,
        bold: true,
      );
    }

    final bgColor = switch (tone) {
      StatusTone.on => color,
      StatusTone.progress => color.withOpacity(0.14),
      StatusTone.error => color.withOpacity(0.14),
      StatusTone.off => scheme.surfaceContainerHighest.withOpacity(0.9),
    };

    return _NotchPill(
      icon: icon,
      label: label,
      fillColor: bgColor,
      borderColor: scheme.outlineVariant.withOpacity(0.3),
      iconColor: color,
      textColor: color,
      bold: false,
    );
  }
}

class _TimerColumn extends StatelessWidget {
  const _TimerColumn({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: AppTypography.tabularNums.copyWith(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 11.5,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: AppTypography.tabularNums.copyWith(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
