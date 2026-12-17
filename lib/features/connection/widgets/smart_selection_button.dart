import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/components/app_press_scale.dart';
import '../../../design_system/components/focus_highlight_box.dart';
import '../../../design_system/theme/app_colors.dart';
import '../../../design_system/typography/app_typography.dart';

/// Карточка «Умный выбор сервера»: аккуратная нативная плашка автовыбора.
class SmartSelectionButton extends StatelessWidget {
  /// Создаёт карточку; [onTap] null блокирует нажатие.
  const SmartSelectionButton({
    super.key,
    required this.onTap,
    this.isSelected = false,
    this.isConnecting = false,
    this.isLoading = false,
    this.statusText,
    this.activeServerName,
  });

  /// Запускает подбор сервера.
  final VoidCallback? onTap;

  /// Подключение выбрано и активно в умном режиме.
  final bool isSelected;

  /// Умное подключение сейчас устанавливается.
  final bool isConnecting;

  /// Идёт замер серверов.
  final bool isLoading;

  /// Причина последнего выбора от провайдера («Свободнее на 40%»);
  /// null — стандартная подпись кнопки.
  final String? statusText;

  /// Имя активного выбранного узла («Франция»); null, если узел не выбран.
  final String? activeServerName;

  static const _radius = 16.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final connecting = isConnecting && !isSelected;
    final busy = isLoading || connecting;
    final accent = brand;
    final shape = BorderRadius.circular(_radius);

    final String subtitle;
    if (isLoading) {
      subtitle = l10n.smartSelectionFinding;
    } else if (connecting) {
      subtitle = l10n.statusConnecting;
    } else if (isSelected) {
      subtitle = statusText ??
          (activeServerName != null
              ? '${l10n.homeServerActiveNoPing}: $activeServerName'
              : l10n.homeServerActiveNoPing);
    } else {
      subtitle = l10n.smartSelectionSubtitle;
    }

    final handleTap = busy || onTap == null
        ? null
        : () {
            HapticFeedback.lightImpact();
            onTap!();
          };
    final disconnecting = isSelected && !busy;
    final semanticsLabel = disconnecting
        ? '${l10n.smartSelectionTitle}. $subtitle. ${l10n.homeDisconnect}'
        : '${l10n.smartSelectionTitle}. $subtitle';
    return Semantics(
      button: true,
      enabled: !busy && onTap != null,
      selected: isSelected,
      // Статус, причина выбора от провайдера и действие «Отключить» — для screen reader.
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: handleTap,
      child: AppPressScale(
        enabled: !busy && onTap != null,
        scale: 0.985,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isSelected
                ? brand.withOpacity(isDark ? 0.14 : 0.10)
                : connecting
                    ? brand.withOpacity(0.07)
                    : scheme.onSurface.withOpacity(0.03),
            borderRadius: shape,
            border: Border.all(
              color: isSelected
                  ? brand.withOpacity(isDark ? 0.55 : 0.60)
                  : connecting
                      ? brand.withOpacity(0.45)
                      : scheme.onSurface.withOpacity(0.12),
              width: (isSelected || connecting) ? 1.2 : 1.0,
            ),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              navigationMode: NavigationMode.directional,
            ),
            child: FocusHighlightBox(
              borderRadius: shape,
              child: Material(
                color: AppColors.transparent,
                borderRadius: shape,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  focusColor: AppColors.transparent,
                  onTap: handleTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 54),
                    child: Padding(
                      padding:
                          const EdgeInsetsDirectional.fromSTEB(12, 8, 14, 8),
                      child: Row(
                        children: [
                          _SparkBadge(
                            loading: busy,
                            selected: isSelected,
                            brand: accent,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.smartSelectionTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelMedium.copyWith(
                                    fontSize: 15,
                                    color: (isSelected || connecting)
                                        ? accent
                                        : scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: (isSelected || connecting)
                                        ? accent.withOpacity(0.85)
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (disconnecting) ...[
                            const SizedBox(width: 8),
                            ExcludeSemantics(
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.onSurface.withOpacity(0.06),
                                ),
                                child: Icon(
                                  Icons.power_settings_new_rounded,
                                  size: 17,
                                  color: scheme.onSurfaceVariant,
                                ),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final solid = selected && !loading;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: solid
            ? brand
            : selected
                ? brand.withOpacity(0.18)
                : scheme.onSurface.withOpacity(0.06),
      ),
      child: loading
          ? Padding(
              padding: const EdgeInsets.all(8),
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: brand,
              ),
            )
          : Icon(
              Icons.auto_awesome_rounded,
              color: solid
                  ? AppColors.onBrandFor(theme.brightness)
                  : scheme.onSurfaceVariant,
              size: 17,
            ),
    );
  }
}
