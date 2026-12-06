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
    final brand = AppColors.brandFor(theme.brightness);
    final scheme = theme.colorScheme;
    final primaryName = DnsL10n.activeShortLabel(l10n, resolved);
    final sourceLabel = switch (resolved.source) {
      DnsEffectiveSource.subscription => l10n.dnsSourceSubscription,
      DnsEffectiveSource.userCustom ||
      DnsEffectiveSource.userNextDns =>
        l10n.dnsSourceCustom,
      DnsEffectiveSource.userPreset => l10n.dnsSourceUser,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: brand.withOpacity(
          theme.brightness == Brightness.dark ? 0.12 : 0.08,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: brand.withOpacity(0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 18, color: brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${l10n.dnsActiveCardLabel}: $primaryName',
                  style: AppTypography.labelMedium.copyWith(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            resolved.fallback != null
                ? '$sourceLabel · ${l10n.dnsFallbackSummary(resolved.fallback!.displayHost)}'
                : sourceLabel,
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
          if (resolved.subscriptionHasDns) ...[
            const SizedBox(height: 6),
            Text(
              resolved.isOverridingSubscription
                  ? l10n.dnsSubscriptionPresentOverridden(
                      resolved.subscriptionDnsLabel ?? '',
                    )
                  : l10n.dnsSubscriptionPresentActive(
                      resolved.subscriptionDnsLabel ?? '',
                    ),
              style: AppTypography.caption.copyWith(
                color: resolved.isOverridingSubscription
                    ? AppColors.statusWarning
                    : brand,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            l10n.dnsConflictTitle,
            style: AppTypography.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _PriorityOptionPill(
                  label: l10n.dnsConflictAlwaysUser,
                  hint: l10n.dnsConflictAlwaysUserHint,
                  selected: settings.preferenceMode ==
                      DnsPreferenceMode.alwaysSelected,
                  onTap: () => onModeChanged(DnsPreferenceMode.alwaysSelected),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PriorityOptionPill(
                  label: l10n.dnsConflictSubscriptionFirst,
                  hint: l10n.dnsConflictSubscriptionFirstHint,
                  selected: settings.preferenceMode ==
                      DnsPreferenceMode.subscriptionFirst,
                  onTap: () =>
                      onModeChanged(DnsPreferenceMode.subscriptionFirst),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            settings.preferenceMode == DnsPreferenceMode.alwaysSelected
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

class _PriorityOptionPill extends StatelessWidget {
  const _PriorityOptionPill({
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return Semantics(
      button: true,
      selected: selected,
      hint: hint,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color:
                selected ? brand : theme.colorScheme.surface.withOpacity(0.65),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? brand
                  : theme.colorScheme.outlineVariant.withOpacity(0.4),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              color: selected
                  ? AppColors.onBrandFor(theme.brightness)
                  : context.palette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
