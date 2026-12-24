import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import '../services/dns_l10n.dart';

/// Компактная строка DNS-провайдера внутри общего списка-карточки.
///
/// Показывает название, короткое описание, адрес резолвера, юрисдикцию
/// и смысловые метки (реклама, угрозы, логи), занимая минимум высоты.
class DnsProviderCard extends StatelessWidget {
  /// Создаёт строку DNS-пресета.
  const DnsProviderCard({
    super.key,
    required this.preset,
    required this.selected,
    required this.onTap,
    this.customEndpointOverride,
  });

  /// Данные пресета.
  final DnsPreset preset;

  /// Выбран ли этот пресет.
  final bool selected;

  /// Пользовательский URL/IP для карточек Custom/NextDNS.
  final String? customEndpointOverride;

  /// Выбор строки.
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
    final endpoint = customEndpointOverride == null
        ? preset.primary
        : DnsEndpoint(rawAddress: customEndpointOverride!);

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: AppColors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              color: selected
                  ? brand.withValues(alpha: isDark ? 0.12 : 0.06)
                  : AppColors.transparent,
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 10, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: _CategoryIcon(
                        category: preset.category,
                        active: selected,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMedium.copyWith(
                              color: context.palette.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 11.5,
                              color: context.palette.textSecondary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _AddressTag(endpoint: endpoint),
                              _JurisdictionTag(code: preset.jurisdiction),
                              for (final badge in preset.badges.take(3))
                                _BadgeTag(
                                  label: DnsL10n.badgeLabel(l10n, badge),
                                  badge: badge,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: ExcludeSemantics(
                        child: Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 19,
                          color: selected
                              ? brand
                              : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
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
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: active
            ? brand.withValues(alpha: 0.16)
            : theme.colorScheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(
        icon,
        size: 16,
        color: active ? brand : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Короткий адрес резолвера: хост · IP, без длинной схемы.
class _AddressTag extends StatelessWidget {
  const _AddressTag({required this.endpoint});

  final DnsEndpoint endpoint;

  String get _label {
    final host = endpoint.displayHost;
    final ip = endpoint.bootstrapIp;
    if (ip == null || ip == host) return host;
    return '$host · $ip';
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.monoSmall.copyWith(
        fontSize: 10,
        color: context.palette.textSecondary.withValues(alpha: 0.85),
      ),
    );
  }
}

class _JurisdictionTag extends StatelessWidget {
  const _JurisdictionTag({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        DnsL10n.jurisdictionLabel(l10n, code),
        style: AppTypography.caption.copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _BadgeTag extends StatelessWidget {
  const _BadgeTag({required this.label, required this.badge});

  final String label;
  final DnsBadge badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    // Цветом выделяем только фильтры контента, остальное — спокойный серый,
    // чтобы список не рябил разноцветными пилюлями.
    final neutral = badge == DnsBadge.fast ||
        badge == DnsBadge.dnssec ||
        badge == DnsBadge.noLogs ||
        badge == DnsBadge.censorFree;
    final tint = switch (badge) {
      DnsBadge.familySafe => AppColors.warningFor(brightness),
      DnsBadge.adBlock || DnsBadge.security => AppColors.brandFor(brightness),
      _ => theme.colorScheme.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: neutral ? 0.07 : 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption.copyWith(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: neutral ? theme.colorScheme.onSurfaceVariant : tint,
        ),
      ),
    );
  }
}
