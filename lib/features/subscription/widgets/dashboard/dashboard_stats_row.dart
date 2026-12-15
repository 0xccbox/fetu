import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../models/cabinet_metric.dart';
import '../../services/cabinet_dashboard_tidy.dart';
import 'cabinet_ui_support.dart';

/// Строка главных показателей: трафик, устройства, срок действия.
///
/// Три колонки без вложенных рамок, как на главном экране: подпись с иконкой,
/// крупное значение и мелкая пометка. Между колонками — тонкие разделители.
class DashboardStatsRow extends StatelessWidget {
  /// Создаёт строку по раскладке плиток.
  const DashboardStatsRow({super.key, required this.layout});

  /// Раскладка плиток.
  final CabinetMetricLayout layout;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dividerColor =
        Theme.of(context).colorScheme.onSurface.withOpacity(0.08);

    final columns = <Widget>[
      if (layout.traffic != null)
        _trafficColumn(context, l10n, layout.traffic!),
      if (layout.devices != null)
        _devicesColumn(context, l10n, layout.devices!),
      if (layout.date != null) _dateColumn(context, l10n, locale, layout.date!),
    ];

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < columns.length; i++) ...[
            if (i > 0)
              VerticalDivider(
                width: 1,
                thickness: 1,
                indent: 2,
                endIndent: 2,
                color: dividerColor,
              ),
            Expanded(child: columns[i]),
          ],
        ],
      ),
    );
  }

  Widget _trafficColumn(
    BuildContext context,
    AppLocalizations l10n,
    CabinetMetric metric,
  ) {
    final custom = context.cabinetText(metric.label);
    final unlimited = metric.limit <= 0;
    return _StatColumn(
      icon: cabinetIcon(metric.icon, fallback: Icons.swap_vert_rounded),
      label: custom.isEmpty ? l10n.cabinetMetricTraffic : custom,
      value: formatCabinetBytes(l10n, metric.used),
      note: unlimited
          ? l10n.trafficUnlimited
          : '${l10n.trafficOutOf} ${formatCabinetBytes(l10n, metric.limit)}',
      progress: unlimited ? null : metric.usedFraction,
      danger: metric.isExhausted || metric.usedFraction >= 0.9,
      tone: metric.tone,
    );
  }

  Widget _devicesColumn(
    BuildContext context,
    AppLocalizations l10n,
    CabinetMetric metric,
  ) {
    final custom = context.cabinetText(metric.label);
    return _StatColumn(
      icon: cabinetIcon(metric.icon, fallback: Icons.devices_outlined),
      label: custom.isEmpty ? l10n.cabinetMetricDevices : custom,
      value: metric.limit > 0
          ? '${metric.used} / ${metric.limit}'
          : '${metric.used}',
      tone: metric.tone,
    );
  }

  Widget _dateColumn(
    BuildContext context,
    AppLocalizations l10n,
    String locale,
    CabinetMetric metric,
  ) {
    final custom = context.cabinetText(metric.label);
    final localExpire = metric.date!.toLocal();
    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    final expireDayUtc = DateTime.utc(
      localExpire.year,
      localExpire.month,
      localExpire.day,
    );
    final daysLeft = expireDayUtc.difference(todayUtc).inDays;
    final expired = !localExpire.isAfter(now);
    final note = expired
        ? l10n.cabinetExpiredNote
        : daysLeft <= 0
            ? l10n.cabinetExpiresToday
            : l10n.cabinetDaysLeft(daysLeft);
    return _StatColumn(
      icon: cabinetIcon(metric.icon, fallback: Icons.event_outlined),
      label: custom.isEmpty ? l10n.cabinetMetricExpires : custom,
      value: DateFormat.yMd(locale).format(localExpire),
      note: note,
      tone: expired && metric.tone == CabinetTone.neutral
          ? CabinetTone.danger
          : metric.tone,
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.icon,
    required this.label,
    required this.value,
    required this.tone,
    this.note,
    this.progress,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? note;
  final double? progress;
  final bool danger;
  final CabinetTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final valueColor = tone == CabinetTone.neutral
        ? palette.textPrimary
        : cabinetToneColor(context, tone);
    final barColor = cabinetToneColor(
      context,
      danger ? CabinetTone.danger : CabinetTone.success,
    );

    return Semantics(
      label: [label, value, if (note != null) note].join(': '),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 12, color: palette.textSecondary),
                  const SizedBox(width: 3),
                  Text(
                    label,
                    maxLines: 1,
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: AppTypography.tabularNums.copyWith(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  note!,
                  maxLines: 1,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
            if (progress != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: palette.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
