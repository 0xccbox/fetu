import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import '../services/dns_l10n.dart';

/// Красивая плашка одного DNS-провайдера в каталоге настроек.
class DnsProviderCard extends StatelessWidget {
  /// Создаёт плашку DNS-пресета.
  const DnsProviderCard({
    super.key,
    required this.preset,
    required this.selected,
    required this.isAdvancedMode,
    required this.onTap,
    this.customEndpointOverride,
  });

  /// Данные пресета.
  final DnsPreset preset;

  /// Выбран ли этот пресет.
  final bool selected;

  /// Показывать ли технические детали (DoH URL и bootstrap IP).
  final bool isAdvancedMode;

  /// Пользовательский URL/IP для карточек Custom/NextDNS.
  final String? customEndpointOverride;

  /// Выбор плашки.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);
    final title = DnsL10n.presetFullTitle(l10n, preset);
    final description = DnsL10n.presetDescription(l10n, preset.id);
    final endpoint = customEndpointOverride ?? preset.primary.rawAddress;
    final techLine = preset.primary.bootstrapIp != null
        ? '$endpoint · ${preset.primary.bootstrapIp}'
        : endpoint;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: AppColors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              color: selected
                  ? brand.withOpacity(isDark ? 0.14 : 0.08)
                  : scheme.surfaceContainerHighest.withOpacity(
                      isDark ? 0.28 : 0.55,
                    ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? brand.withOpacity(0.85)
                    : scheme.outlineVariant.withOpacity(0.32),
                width: selected ? 1.5 : 1.0,
              ),
            ),
            child: InkWell(
              focusColor: AppColors.transparent,
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _CategoryIcon(
                          category: preset.category,
                          active: selected,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMedium.copyWith(
                              color: context.palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        if (isAdvancedMode) ...[
                          const SizedBox(width: 8),
                          _JurisdictionPill(code: preset.jurisdiction),
                        ],
                        const SizedBox(width: 8),
                        ExcludeSemantics(
                          child: Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 20,
                            color: selected
                                ? brand
                                : scheme.onSurfaceVariant.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: context.palette.textSecondary,
                        height: 1.3,
                      ),
                    ),
                    if (preset.badges.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final badge in preset.badges)
                            _BadgePill(
                              label: DnsL10n.badgeLabel(l10n, badge),
                              badge: badge,
                            ),
                        ],
                      ),
                    ],
                    if (isAdvancedMode) ...[
                      const SizedBox(height: 6),
                      Text(
                        techLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 10.5,
                          color: context.palette.textSecondary.withOpacity(0.8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryIcon extends StatelessWidget {
  const _CategoryIcon({required this.category, required this.active});

  final DnsCategory category;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final icon = switch (category) {
      DnsCategory.general => Icons.bolt_rounded,
      DnsCategory.adblock => Icons.block_rounded,
      DnsCategory.security => Icons.shield_outlined,
      DnsCategory.family => Icons.family_restroom_rounded,
      DnsCategory.regional => Icons.public_rounded,
      DnsCategory.custom => Icons.tune_rounded,
    };
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: active
            ? brand.withOpacity(0.18)
            : theme.colorScheme.onSurface.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 18,
        color: active ? brand : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _JurisdictionPill extends StatelessWidget {
  const _JurisdictionPill({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.onSurface.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        code,
        style: AppTypography.caption.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.badge});

  final String label;
  final DnsBadge badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    // Цветом выделяем только фильтры контента, остальное — спокойный серый,
    // чтобы карточки не рябили разноцветными пилюлями.
    final tint = switch (badge) {
      DnsBadge.adBlock || DnsBadge.security => brand,
      DnsBadge.familySafe => AppColors.warningFor(theme.brightness),
      DnsBadge.fast ||
      DnsBadge.dnssec ||
      DnsBadge.noLogs ||
      DnsBadge.censorFree =>
        theme.colorScheme.onSurfaceVariant,
    };
    final neutral = badge == DnsBadge.fast ||
        badge == DnsBadge.dnssec ||
        badge == DnsBadge.noLogs ||
        badge == DnsBadge.censorFree;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withOpacity(neutral ? 0.08 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: neutral ? theme.colorScheme.onSurfaceVariant : tint,
        ),
      ),
    );
  }
}
