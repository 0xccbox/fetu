import 'package:fetu/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../models/cabinet_dashboard.dart';
import '../../models/cabinet_metric.dart';
import '../../models/cabinet_shortcut.dart';
import '../../services/cabinet_dashboard_tidy.dart';
import 'cabinet_ui_support.dart';
import 'dashboard_metric_row.dart';
import 'dashboard_shortcuts_row.dart';
import 'dashboard_stats_row.dart';
import 'dashboard_status_badge.dart';

/// Главная плашка профиля: статус, показатели и кнопки кабинета, поддержки и устройств.
///
/// Оформлена как плашка статуса на главном экране — одна рамка с мягкой
/// заливкой по тону аккаунта и ярлычком статуса на верхней грани. Внутри нет
/// вложенных карточек: показатели лежат в одну строку и разделены тонкими
/// линиями.
class DashboardSummaryCard extends StatelessWidget {
  /// Создаёт плашку.
  const DashboardSummaryCard({
    super.key,
    required this.dashboard,
    required this.fallbackTitle,
    required this.onCopy,
    this.shortcuts = const <CabinetShortcut>[],
    this.onShortcut,
  });

  /// Данные дашборда.
  final CabinetDashboard dashboard;

  /// Заголовок, если у провайдера нет ни названия, ни статуса.
  final String fallbackTitle;

  /// Кнопки внутри плашки (веб-кабинет, поддержка, устройства).
  final List<CabinetShortcut> shortcuts;

  /// Нажатие на кнопку плашки.
  final ValueChanged<CabinetShortcut>? onShortcut;

  /// Копирование значения плитки.
  final ValueChanged<String> onCopy;

  /// Подпись статуса: известный код переводится, остальное — как прислал провайдер.
  static String _statusLabel(
    BuildContext context,
    AppLocalizations l10n,
    CabinetStatus status,
  ) {
    final custom = context.cabinetText(status.label).trim();
    // Подпись, повторяющая машинный код («active»), заменяется переводом.
    final raw = custom.isEmpty || custom.toLowerCase() == status.code;
    if (!raw) return custom;
    return switch (status.code) {
      'active' || 'ok' || 'paid' => l10n.cabinetStatusActive,
      'expired' => l10n.cabinetStatusExpired,
      'trial' => l10n.cabinetStatusTrial,
      'limited' => l10n.cabinetStatusLimited,
      'disabled' ||
      'blocked' ||
      'suspended' ||
      'banned' =>
        l10n.cabinetStatusDisabled,
      _ => custom.isNotEmpty ? custom : status.code,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final locale = Localizations.localeOf(context).toLanguageTag();

    final expiredByDate = dashboard.expireAt != null &&
        !dashboard.expireAt!.isAfter(DateTime.now());
    final rawStatus = dashboard.status;
    final status = expiredByDate &&
            rawStatus != null &&
            !const {'expired', 'disabled', 'blocked', 'suspended', 'banned'}
                .contains(rawStatus.code)
        ? const CabinetStatus(code: 'expired', tone: CabinetTone.danger)
        : rawStatus;
    final statusText =
        status == null ? '' : _statusLabel(context, l10n, status);
    final tone = status?.tone ?? CabinetTone.neutral;
    final accent = cabinetToneColor(context, tone);
    final isDark = theme.brightness == Brightness.dark;

    final border = tone == CabinetTone.neutral
        ? scheme.outlineVariant.withValues(alpha: 0.5)
        : accent.withValues(alpha: isDark ? 0.65 : 0.72);
    final fill = tone == CabinetTone.neutral
        ? scheme.onSurface.withValues(alpha: 0.03)
        : accent.withValues(alpha: isDark ? 0.10 : 0.07);

    // Дата окончания показывается, только если провайдер не дал свою плитку.
    final metrics = [
      ...dashboard.metrics,
      if (dashboard.expireAt != null &&
          !dashboard.metrics.any((m) => m.type == CabinetMetricType.date))
        CabinetMetric(
          id: 'expire',
          type: CabinetMetricType.date,
          date: dashboard.expireAt,
        ),
    ];
    final layout = CabinetDashboardTidy.layoutMetrics(metrics);

    var title = context.cabinetText(dashboard.title).trim();
    if (title.isEmpty && statusText.isEmpty) title = fallbackTitle;

    final captions = <String>[
      if (layout.traffic?.resetAt != null)
        l10n.subTrafficResetAt(
          DateFormat.yMd(locale).format(layout.traffic!.resetAt!.toLocal()),
        ),
      for (final m in [layout.traffic, layout.devices, layout.date])
        if (m?.hint != null) context.cabinetText(m!.hint),
    ];

    final sections = <Widget>[
      if (title.isNotEmpty)
        Text(
          title,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySmall.copyWith(color: palette.textSecondary),
        ),
      if (layout.hasStats) DashboardStatsRow(layout: layout),
      if (captions.isNotEmpty)
        Text(
          captions.join(' · '),
          textAlign: TextAlign.center,
          style: AppTypography.caption.copyWith(color: palette.textSecondary),
        ),
      if (layout.extras.isNotEmpty)
        Column(
          children: [
            for (var i = 0; i < layout.extras.length; i++) ...[
              if (i > 0) _hairline(scheme),
              DashboardMetricRow(
                metric: layout.extras[i],
                onCopy: layout.extras[i].copyValue == null ? null : onCopy,
              ),
            ],
          ],
        ),
      if (shortcuts.isNotEmpty)
        DashboardShortcutsRow(
          shortcuts: shortcuts,
          onTap: (s) => onShortcut?.call(s),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                12,
                statusText.isEmpty ? 14 : 24,
                12,
                14,
              ),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < sections.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    sections[i],
                  ],
                ],
              ),
            ),
          ),
          if (statusText.isNotEmpty)
            Positioned(
              top: 0,
              left: 16,
              right: 16,
              child: Center(
                child: DashboardStatusBadge(label: statusText, tone: tone),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _hairline(ColorScheme scheme) => Divider(
        height: 1,
        thickness: 1,
        color: scheme.onSurface.withValues(alpha: 0.08),
      );
}
