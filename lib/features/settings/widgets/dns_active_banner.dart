import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import '../services/dns_l10n.dart';

/// Верхняя карточка-сводка текущего DNS и переключатель приоритета с подпиской.
class DnsActiveBanner extends StatelessWidget {
  /// Создаёт карточку активного DNS.
  const DnsActiveBanner({
    super.key,
    required this.resolved,
    required this.settings,
    required this.onModeChanged,
  });

  /// Эффективный DNS и источник после разрешения приоритета.
  final ResolvedDnsConfig resolved;

  /// Текущие сохранённые настройки DNS пользователя.
  final DnsSettings settings;

  /// Коллбэк переключения политики разрешения конфликтов с подпиской.
  final ValueChanged<DnsPreferenceMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final brand = AppColors.brandFor(brightness);
    final warningText = AppColors.warningFor(brightness);
    final scheme = theme.colorScheme;
    final primaryName = DnsL10n.activeShortLabel(l10n, resolved);
    final sourceLabel = switch (resolved.source) {
      DnsEffectiveSource.subscription => l10n.dnsSourceSubscription,
      DnsEffectiveSource.userCustom ||
      DnsEffectiveSource.userNextDns =>
        l10n.dnsSourceCustom,
      DnsEffectiveSource.userPreset => l10n.dnsSourceUser,
    };
    final fallback = resolved.fallback;
    final metaLine = fallback == null
        ? sourceLabel
        : '$sourceLabel · '
            '${l10n.dnsFallbackSummary(DnsL10n.endpointName(l10n, fallback))}';
    final userSelected =
        settings.preferenceMode == DnsPreferenceMode.alwaysSelected;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: brand.withOpacity(brightness == Brightness.dark ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: brand.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: brand.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: brand,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.dnsActiveCardLabel,
                      style: AppTypography.caption.copyWith(
                        fontSize: 11.5,
                        color: context.palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      primaryName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMedium.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            metaLine,
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
          if (resolved.subscriptionHasDns) ...[
            const SizedBox(height: 4),
            Text(
              resolved.isOverridingSubscription
                  ? l10n.dnsSubscriptionPresentOverridden(
                      resolved.subscriptionDnsLabel ?? '',
                    )
                  : l10n.dnsSubscriptionPresentActive(
                      resolved.subscriptionDnsLabel ?? '',
                    ),
              style: AppTypography.caption.copyWith(
                color: resolved.isOverridingSubscription ? warningText : brand,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            l10n.dnsConflictTitle,
            style: AppTypography.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: scheme.surface.withOpacity(
                brightness == Brightness.dark ? 0.35 : 0.92,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: scheme.outlineVariant.withOpacity(0.55),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _PrioritySegment(
                    label: l10n.dnsConflictAlwaysUser,
                    selected: userSelected,
                    onTap: () =>
                        onModeChanged(DnsPreferenceMode.alwaysSelected),
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: _PrioritySegment(
                    label: l10n.dnsConflictSubscriptionFirst,
                    selected: !userSelected,
                    onTap: () =>
                        onModeChanged(DnsPreferenceMode.subscriptionFirst),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            userSelected
                ? l10n.dnsConflictAlwaysUserHint
                : l10n.dnsConflictSubscriptionFirstHint,
            style: AppTypography.caption.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Половина переключателя приоритета DNS: выбранная половина — брендовая.
class _PrioritySegment extends StatelessWidget {
  const _PrioritySegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final radius = BorderRadius.circular(9);
    return Semantics(
      button: true,
      selected: selected,
      child: FocusHighlightBox(
        borderRadius: radius,
        child: Material(
          color: AppColors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.brandFor(brightness)
                  : AppColors.transparent,
              borderRadius: radius,
            ),
            child: InkWell(
              focusColor: AppColors.transparent,
              borderRadius: radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? AppColors.onBrandFor(brightness)
                            : context.palette.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
