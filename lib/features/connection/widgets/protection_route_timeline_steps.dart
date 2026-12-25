part of 'protection_route_timeline.dart';

enum _RouteTone { neutral, active, warning }

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.icon,
    required this.tone,
    required this.title,
    required this.value,
    required this.caption,
    this.flagCountry,
    this.chips = const <_ChipData>[],
    this.details = const <_DetailData>[],
    this.footer,
    this.isLast = false,
  });

  final IconData icon;
  final _RouteTone tone;
  final String title;
  final String value;
  final String caption;
  final String? flagCountry;
  final List<_ChipData> chips;
  final List<_DetailData> details;
  final Widget? footer;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final brand = AppColors.brandFor(theme.brightness);
    final warning = AppColors.warningFor(theme.brightness);
    final accent = switch (tone) {
      _RouteTone.active => brand,
      _RouteTone.warning => warning,
      _RouteTone.neutral => palette.textSecondary,
    };
    final cardBorder = switch (tone) {
      _RouteTone.active => brand.withValues(alpha: 0.35),
      _RouteTone.warning => warning.withValues(alpha: 0.35),
      _RouteTone.neutral => palette.border,
    };
    final lineColor = tone == _RouteTone.active
        ? brand.withValues(alpha: 0.22)
        : palette.border;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 42,
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Icon(icon, size: 18, color: accent),
                ),
                if (!isLast)
                  Expanded(
                    child: Center(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: lineColor,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.labelSmall.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (flagCountry != null) ...[
                      Row(
                        children: [
                          CountryFlag(country: flagCountry, size: 17),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLarge.copyWith(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ] else ...[
                      Text(
                        value,
                        style: AppTypography.labelLarge.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      caption,
                      style: AppTypography.bodySmall.copyWith(
                        color: palette.textSecondary,
                        height: 1.3,
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final detail in details)
                        _DetailRow(
                          key: ValueKey<String>('detail-${detail.label}'),
                          data: detail,
                        ),
                    ],
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final chip in chips) _InfoChip(data: chip),
                        ],
                      ),
                    ],
                    if (footer != null) ...[
                      const SizedBox(height: 10),
                      footer!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExitFooter extends StatelessWidget {
  const _ExitFooter({
    required this.checking,
    required this.failed,
    required this.checkedAt,
    required this.onCheck,
  });

  final bool checking;
  final bool failed;
  final DateTime? checkedAt;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final checked = checkedAt;
    final verified = checked != null && !failed;
    final label = checking
        ? l10n.routeCheckingExit
        : verified
            ? l10n.routeExitRecheckAction
            : l10n.routeExitCheckAction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (verified && !checking) ...[
          Text(
            l10n.routeExitCheckedAt(
              DateFormat.Hm(
                Localizations.localeOf(context).toLanguageTag(),
              ).format(checked.toLocal()),
            ),
            style: AppTypography.caption.copyWith(
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: checking ? null : onCheck,
          icon: checking
              ? const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 16),
          label: Text(label),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.routeExitCheckHint,
          style: AppTypography.caption.copyWith(
            color: palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _RoutingNotice extends StatelessWidget {
  const _RoutingNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          size: 16,
          color: palette.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: AppTypography.caption.copyWith(
              color: palette.textSecondary,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChipData {
  const _ChipData({
    required this.icon,
    required this.label,
    required this.highlighted,
  });

  final IconData icon;
  final String label;
  final bool highlighted;
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.data});

  final _ChipData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final brand = AppColors.brandFor(theme.brightness);
    final color = data.highlighted ? brand : palette.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: data.highlighted
            ? brand.withValues(alpha: 0.10)
            : palette.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              data.highlighted ? brand.withValues(alpha: 0.25) : palette.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(data.icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            data.label,
            style: AppTypography.labelSmall.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _DetailData {
  const _DetailData({
    required this.label,
    required this.value,
    this.mono = false,
    this.warning = false,
  });

  final String label;
  final String value;
  final bool mono;
  final bool warning;
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({super.key, required this.data});

  final _DetailData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final error = AppColors.errorFor(theme.brightness);
    final valueStyle =
        (data.mono ? AppTypography.monoSmall : AppTypography.bodySmall)
            .copyWith(
      color: data.warning ? error : palette.textPrimary,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              data.label,
              style: AppTypography.bodySmall.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              data.value,
              textAlign: TextAlign.end,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );
  }
}
