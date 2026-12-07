import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../models/connection_metrics.dart';
import 'connection_status_view.dart';
import 'home_header_geometry.dart';

part 'collapsing_status_card.dart';
part 'status_dashboard_parts.dart';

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
      // Без серверов защищать нечего: пассивный статус без ложной кнопки.
      StatusTone.off =>
        promptAdd ? l10n.statusDisconnected : l10n.homeStatusOff,
    };

    return Semantics(
      container: true,
      excludeSemantics: true,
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
              padding: const EdgeInsets.only(top: 12, bottom: 12),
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
                                        ? Icons.dns_outlined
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
            // Маленький аккуратный бейдж статуса сверху по центру.
            Positioned(
              top: 0,
              left: 16,
              right: 16,
              child: Center(
                child: _NotchBadge(
                  tone: tone,
                  label: statusText,
                ),
              ),
            ),
            if (active)
              Positioned(
                bottom: 0,
                left: 16,
                right: 16,
                child: Center(
                  child: _TrafficPill(label: trafficText),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
