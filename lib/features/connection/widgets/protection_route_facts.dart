import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Два информационных блока «что видит провайдер» и «что видят сайты».
class ProtectionRouteFacts extends StatelessWidget {
  /// Создаёт блок фактов.
  const ProtectionRouteFacts({
    super.key,
    this.hasDirectTraffic = false,
  });

  /// Часть трафика может идти напрямую: тексты уточняют границы защиты.
  final bool hasDirectTraffic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            l10n.routePrivacyTitle,
            style: AppTypography.overline.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        _FactCard(
          icon: Icons.vpn_key_outlined,
          title: l10n.routePrivacyProviderTitle,
          body: l10n.routePrivacyProviderBody,
        ),
        const SizedBox(height: 10),
        _FactCard(
          icon: Icons.language_rounded,
          title: l10n.routePrivacySitesTitle,
          body: hasDirectTraffic
              ? l10n.routePrivacySitesBodySplit
              : l10n.routePrivacySitesBody,
        ),
      ],
    );
  }
}

class _FactCard extends StatelessWidget {
  const _FactCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final brand = AppColors.brandFor(theme.brightness);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: brand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.labelLarge.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: AppTypography.bodySmall.copyWith(
                    color: palette.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
