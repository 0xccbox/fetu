part of 'status_dashboard_card.dart';

/// Активный дашборд сессии, плавно «сжимающийся» при прокрутке.
///
/// [t] = 0 — развёрнутая карточка (отдача · время · загрузка + трафик),
/// [t] = 1 — аккуратная мини-карточка: бейдж «Защищено» и время.
/// Между ними карточка сужается и становится ниже, боковые показатели и
/// строка трафика растворяются, время остаётся на месте.
class CollapsingStatusCard extends StatelessWidget {
  /// Создаёт карточку в положении сворачивания [t] (0..1).
  const CollapsingStatusCard({
    super.key,
    required this.view,
    required this.t,
    this.showsTemplates = false,
    this.activeTemplate,
  });

  /// Снимок состояния туннеля (ожидается активный).
  final ConnectionStatusView view;

  /// Прогресс сворачивания от 0 (развёрнуто) до 1 (свёрнуто).
  final double t;

  /// Плавно скрывать нижнюю полосу шаблонов при сворачивании.
  final bool showsTemplates;

  /// Активный шаблон защиты для визуальной непрерывности при прокрутке.
  final ProtectionTemplate? activeTemplate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);
    final geo = HomeHeaderGeometry.of(
      context,
      showsError: false,
      showsTemplates: showsTemplates,
    );

    final e = Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));
    // Боковые показатели и трафик гаснут в первой половине движения.
    final fade = (1 - e * 2.4).clamp(0.0, 1.0);

    final cardTop = lerpDouble(
      HomeHeaderGeometry.expandedCardTop,
      HomeHeaderGeometry.miniCardTop,
      e,
    )!;
    final cardHeight = lerpDouble(geo.cardHeight, geo.miniCardHeight, e)!;

    final timeValue = ConnectionMetrics.formatDurationCompact(view.duration);
    final trafficText = ConnectionMetrics.formatTrafficMbGb(view.totalTraffic);
    final statusText = view.title(l10n);

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$statusText. '
          '${l10n.telemetryUpload}: ${ConnectionMetrics.formatSpeed(view.upload)}, '
          '${l10n.metricTime}: $timeValue, '
          '${l10n.telemetryDownload}: ${ConnectionMetrics.formatSpeed(view.download)}, '
          '$trafficText',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final miniWidth = math.min(width - 32, 120.0 * geo.textScale);
          final hPad = lerpDouble(16, (width - miniWidth) / 2, e)!;
          final innerWidth = math.max(0.0, width - 2 * hPad - 2.6);
          final sideWidth = math.max(0.0, (innerWidth - 2) / 3 * (1 - e));
          final dividerColor = scheme.onSurface.withValues(alpha: 0.10 * fade);

          return SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: cardTop,
                  left: hPad,
                  right: hPad,
                  height: cardHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: brand.withValues(alpha: isDark ? 0.12 : 0.08),
                      borderRadius: BorderRadius.circular(
                        lerpDouble(20, 16, e)!,
                      ),
                      border: Border.all(
                        color: brand.withValues(alpha: isDark ? 0.55 : 0.60),
                        width: lerpDouble(1.2, 1.1, e)!,
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        lerpDouble(8, 0, e)!,
                        lerpDouble(12, 9, e)!,
                        lerpDouble(8, 0, e)!,
                        lerpDouble(8, 1, e)!,
                      ),
                      child: Row(
                        children: [
                          _sideColumn(
                            sideWidth,
                            fade,
                            Icons.north_rounded,
                            l10n.telemetryUpload,
                            ConnectionMetrics.formatSpeed(view.upload),
                          ),
                          _divider(dividerColor, fade),
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _StableNumberText(
                                    timeValue,
                                    style: AppTypography.tabularNums.copyWith(
                                      fontSize: lerpDouble(26, 18, e),
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  if (fade > 0) ...[
                                    const SizedBox(height: 1),
                                    Opacity(
                                      opacity: fade,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.swap_vert_rounded,
                                              size: 12,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 3),
                                            _StableNumberText(
                                              trafficText,
                                              style: AppTypography.caption
                                                  .copyWith(
                                                color: scheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          _divider(dividerColor, fade),
                          _sideColumn(
                            sideWidth,
                            fade,
                            Icons.south_rounded,
                            l10n.telemetryDownload,
                            ConnectionMetrics.formatSpeed(view.download),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Бейдж статуса держится на верхней грани и чуть уменьшается.
                Positioned(
                  top: cardTop - 12,
                  left: 8,
                  right: 8,
                  child: Center(
                    child: Transform.scale(
                      scale: lerpDouble(1, 0.94, e)!,
                      child: _NotchBadge(
                        tone: view.tone,
                        label: statusText,
                      ),
                    ),
                  ),
                ),
                if (showsTemplates && fade > 0)
                  Positioned(
                    top: cardTop +
                        cardHeight -
                        DashboardTemplateBar.touchHeight / 2,
                    left: 26,
                    right: 26,
                    child: ExcludeFocus(
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: fade,
                            child: DashboardTemplateBar(
                              activeTemplate: activeTemplate,
                              tunnelActive: true,
                              onSelect: _noopTemplate,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _divider(Color color, double fade) => fade <= 0
      ? const SizedBox.shrink()
      : Container(width: 1, height: 30 * fade, color: color);

  Widget _sideColumn(
    double width,
    double fade,
    IconData icon,
    String label,
    String value,
  ) =>
      SizedBox(
        width: width,
        child: fade <= 0
            ? null
            : ClipRect(
                child: Opacity(
                  opacity: fade,
                  child: _StatColumn(icon: icon, label: label, value: value),
                ),
              ),
      );

  static void _noopTemplate(ProtectionTemplate _) {}
}
