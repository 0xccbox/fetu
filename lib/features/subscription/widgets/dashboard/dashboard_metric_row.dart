import 'package:fetu/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/focus_highlight_box.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../models/cabinet_metric.dart';
import 'cabinet_ui_support.dart';

/// Дополнительный показатель плашки профиля одной строкой: «подпись — значение».
///
/// Используется для лимитов по группам серверов («Волшебные серверы»),
/// рефкодов и прочих плиток провайдера, не попавших в главную строку.
/// Без собственной рамки: строки отделяются друг от друга разделителями.
class DashboardMetricRow extends StatelessWidget {
  /// Создаёт строку; [onCopy] вызывается по нажатию, если задан `copy_value`.
  const DashboardMetricRow({super.key, required this.metric, this.onCopy});

  /// Данные показателя.
  final CabinetMetric metric;

  /// Копирование значения (для плиток с `copy_value`).
  final ValueChanged<String>? onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final palette = context.palette;
    final custom = context.cabinetText(metric.label);

    final (String label, String value, IconData icon) = switch (metric.type) {
      CabinetMetricType.traffic => (
          custom.isEmpty ? l10n.cabinetMetricTraffic : custom,
          metric.limit <= 0
              ? '${formatCabinetBytes(l10n, metric.used)} · ${l10n.trafficUnlimited}'
              : '${formatCabinetBytes(l10n, metric.used)} ${l10n.trafficOutOf} '
                  '${formatCabinetBytes(l10n, metric.limit)}',
          cabinetIcon(metric.icon, fallback: Icons.swap_vert_rounded),
        ),
      CabinetMetricType.devices => (
          custom.isEmpty ? l10n.cabinetMetricDevices : custom,
          metric.limit > 0
              ? '${metric.used} / ${metric.limit}'
              : '${metric.used}',
          cabinetIcon(metric.icon, fallback: Icons.devices_outlined),
        ),
      CabinetMetricType.date => (
          custom.isEmpty ? l10n.cabinetMetricExpires : custom,
          DateFormat.yMd(locale).format(metric.date!.toLocal()),
          cabinetIcon(metric.icon, fallback: Icons.event_outlined),
        ),
      CabinetMetricType.text => (
          custom,
          context.cabinetText(metric.value),
          cabinetIcon(metric.icon, fallback: Icons.info_outline_rounded),
        ),
    };

    final valueColor = metric.tone == CabinetTone.neutral
        ? palette.textPrimary
        : cabinetToneColor(context, metric.tone);
    final copy = metric.copyValue;
    final canCopy = copy != null && onCopy != null;
    final hasQuota =
        metric.type == CabinetMetricType.traffic && metric.limit > 0;
    final caption = _caption(context, l10n, locale);

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: palette.textSecondary),
              const SizedBox(width: 8),
              if (label.isNotEmpty)
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall
                        .copyWith(color: palette.textSecondary),
                  ),
                ),
              Flexible(
                flex: 2,
                child: Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppTypography.labelMedium.copyWith(color: valueColor),
                ),
              ),
              if (canCopy) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: palette.textSecondary,
                ),
              ],
            ],
          ),
          if (hasQuota) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: metric.usedFraction,
                minHeight: 4,
                backgroundColor: palette.surfaceVariant,
                valueColor: AlwaysStoppedAnimation<Color>(
                  cabinetToneColor(
                    context,
                    metric.usedFraction >= 0.9
                        ? CabinetTone.danger
                        : CabinetTone.success,
                  ),
                ),
              ),
            ),
          ],
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption,
              style: AppTypography.caption.copyWith(
                color: metric.isExhausted
                    ? cabinetToneColor(context, CabinetTone.danger)
                    : palette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );

    final semantics = label.isEmpty ? value : '$label: $value';
    if (!canCopy) {
      return Semantics(label: semantics, excludeSemantics: true, child: row);
    }
    return Semantics(
      label: semantics,
      button: true,
      excludeSemantics: true,
      onTap: () => onCopy!(copy),
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          focusColor: AppColors.transparent,
          borderRadius: BorderRadius.circular(12),
          onTap: () => onCopy!(copy),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: row,
            ),
          ),
        ),
      ),
    );
  }

  /// Пояснение под строкой: остаток квоты, сброс, подсказка провайдера.
  String? _caption(
    BuildContext context,
    AppLocalizations l10n,
    String locale,
  ) {
    final parts = <String>[
      if (metric.type == CabinetMetricType.traffic && metric.limit > 0)
        metric.isExhausted
            ? l10n.cabinetQuotaExhausted
            : l10n.cabinetTrafficLeft(
                formatCabinetBytes(l10n, metric.remaining ?? 0),
              ),
      if (metric.type == CabinetMetricType.traffic && metric.resetAt != null)
        l10n.subTrafficResetAt(
          DateFormat.yMd(locale).format(metric.resetAt!.toLocal()),
        ),
      if (metric.hint != null) context.cabinetText(metric.hint),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}
