import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import '../services/dns_l10n.dart';

/// Верхняя карточка-сводка: какой DNS работает сейчас, откуда он взялся
/// и кто главнее при конфликте с DNS подписки.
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
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(brightness);
    final warningText = AppColors.warningFor(brightness);
    final primaryName = DnsL10n.activeShortLabel(l10n, resolved);
    final sourceBadge = switch (resolved.source) {
      DnsEffectiveSource.subscription => l10n.dnsSourceBadgeSubscription,
      DnsEffectiveSource.userPreset => l10n.dnsSourceUser,
      DnsEffectiveSource.userCustom ||
      DnsEffectiveSource.userNextDns =>
        l10n.dnsSourceCustom,
    };
    final fallback = resolved.fallback;
    final userSelected =
        settings.preferenceMode == DnsPreferenceMode.alwaysSelected;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: brand.withValues(
          alpha: brightness == Brightness.dark ? 0.10 : 0.055,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: brand.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  size: 19,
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
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      primaryName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _SourceBadge(label: sourceBadge),
            ],
          ),
          if (resolved.subscriptionHasDns) ...[
            const SizedBox(height: 8),
            Text(
              resolved.isOverridingSubscription
                  ? l10n.dnsSubscriptionPresentOverridden(
                      resolved.subscriptionDnsLabel ?? '',
                    )
                  : l10n.dnsSubscriptionPresentActive(
                      resolved.subscriptionDnsLabel ?? '',
                    ),
              style: AppTypography.caption.copyWith(
                fontSize: 11.5,
                color: resolved.isOverridingSubscription ? warningText : brand,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ],
          if (fallback != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.swap_horiz_rounded,
                  size: 14,
                  color: context.palette.textSecondary,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n.dnsFallbackSummary(
                      DnsL10n.endpointName(l10n, fallback),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      color: context.palette.textSecondary,
                    ),
                  ),
                ),
                Text(
                  l10n.dnsFallbackAutoTag,
                  style: AppTypography.caption.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: context.palette.textSecondary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Divider(
            height: 1,
            thickness: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.dnsConflictTitle,
                  style: AppTypography.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: scheme.surface.withValues(
                alpha: brightness == Brightness.dark ? 0.35 : 0.95,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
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
              fontSize: 11,
              color: scheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Плашка-источник активного DNS: «Ваш выбор» / «Из подписки» / «Ваш адрес».
class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final brand = AppColors.brandFor(brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color:
            brand.withValues(alpha: brightness == Brightness.dark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppTypography.caption.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: brand,
        ),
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
