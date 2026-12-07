import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/layout/app_breakpoints.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Строка «Правила провайдера (N)» с кнопкой применения.
///
/// На узких экранах (<360dp) и крупном шрифте кнопка переносится вниз,
/// чтобы заголовок и описание не сжимались в ноль.
class ProviderRulesTile extends StatelessWidget {
  /// Создаёт строку.
  const ProviderRulesTile({
    super.key,
    required this.rulesCount,
    required this.onApply,
    this.hasLegacyGeoIpCountries = false,
  });

  /// Число применимых правил.
  final int rulesCount;

  /// Обработчик применения правил.
  final VoidCallback onApply;

  /// В наборе остались коды стран из прежнего формата GeoIP.
  final bool hasLegacyGeoIpCountries;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = AppBreakpoints.isCompact(screenWidth) || textScale >= 1.4;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.providerRulesTitle(rulesCount),
          style: AppTypography.labelMedium.copyWith(color: textPrimary),
        ),
        const SizedBox(height: 2),
        Text(
          hasLegacyGeoIpCountries
              ? l10n.ruleGeoipCountriesUnsupported
              : l10n.providerRulesSubtitle,
          style: AppTypography.caption.copyWith(color: textSecondary),
        ),
      ],
    );

    final actionButton = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: FilledButton.tonal(
        onPressed: onApply,
        child: Text(l10n.actionApply),
      ),
    );

    return Card(
      color: context.palette.surface,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.alt_route, color: brand),
                      const SizedBox(width: 12),
                      Expanded(child: info),
                    ],
                  ),
                  const SizedBox(height: 10),
                  actionButton,
                ],
              )
            : Row(
                children: [
                  Icon(Icons.alt_route, color: brand),
                  const SizedBox(width: 14),
                  Expanded(child: info),
                  const SizedBox(width: 12),
                  actionButton,
                ],
              ),
      ),
    );
  }
}
