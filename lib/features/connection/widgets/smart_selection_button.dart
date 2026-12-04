import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../design_system/theme/app_colors.dart';
import '../../../design_system/typography/app_typography.dart';

/// Карточка «Умный выбор сервера»: аккуратная нативная плашка автовыбора.
class SmartSelectionButton extends StatelessWidget {
  /// Создаёт карточку; [onTap] null блокирует нажатие.
  const SmartSelectionButton({
    super.key,
    required this.onTap,
    this.isSelected = false,
    this.isLoading = false,
    this.statusText,
    this.activeServerName,
  });

  /// Запускает подбор сервера.
  final VoidCallback? onTap;

  /// Подключение выбрано умным выбором.
  final bool isSelected;

  /// Идёт замер серверов.
  final bool isLoading;

  /// Причина последнего выбора от провайдера («Свободнее на 40%»);
  /// null — стандартная подпись кнопки.
  final String? statusText;

  /// Имя активного выбранного узла («Франция»); null, если узел не выбран.
  final String? activeServerName;

  static const _radius = 18.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final shape = BorderRadius.circular(_radius);

    final String subtitle;
    if (isLoading) {
      subtitle = l10n.homeLoadingSubscription;
    } else if (statusText != null) {
      subtitle = statusText!;
    } else if (isSelected) {
      subtitle = activeServerName != null
          ? '${l10n.homeServerActiveNoPing}: $activeServerName'
          : l10n.homeServerActiveNoPing;
    } else {
      subtitle = l10n.smartSelectionSubtitle;
    }

    return Semantics(
      button: true,
      enabled: !isLoading && onTap != null,
      selected: isSelected,
      // Причина выбора от провайдера должна быть слышна screen reader'у.
      label: statusText == null
          ? l10n.smartSelectionTitle
          : '${l10n.smartSelectionTitle}. $statusText',
      excludeSemantics: true,
      onTap: isLoading ? null : onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSelected
              ? brand.withOpacity(0.09)
              : scheme.onSurface.withOpacity(0.03),
          borderRadius: shape,
          border: Border.all(
            color: isSelected
                ? brand.withOpacity(0.55)
                : scheme.outlineVariant.withOpacity(0.4),
            width: isSelected ? 1.2 : 1.0,
          ),
        ),
        child: Material(
          color: AppColors.transparent,
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isLoading ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 16, 12),
                child: Row(
                  children: [
                    _SparkBadge(
                      loading: isLoading,
                      selected: isSelected,
                      brand: brand,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.smartSelectionTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLarge.copyWith(
                              color: isSelected ? brand : scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: isSelected
                                  ? brand.withOpacity(0.85)
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.check_circle_rounded,
                        color: brand,
                        size: 22,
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

/// Круглая иконка-«искра» автоподбора.
class _SparkBadge extends StatelessWidget {
  const _SparkBadge({
    required this.loading,
    required this.selected,
    required this.brand,
  });

  final bool loading;
  final bool selected;
  final Color brand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? brand.withOpacity(0.18)
            : scheme.onSurface.withOpacity(0.06),
      ),
      child: loading
          ? Padding(
              padding: const EdgeInsets.all(10),
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: brand,
              ),
            )
          : Icon(
              Icons.auto_awesome_rounded,
              color: selected ? brand : scheme.onSurfaceVariant,
              size: 20,
            ),
    );
  }
}
