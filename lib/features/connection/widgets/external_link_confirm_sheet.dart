import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Открывает аккуратную нижнюю шторку подтверждения внешней ссылки.
///
/// Заменяет стандартный `AlertDialog` на оформление в стиле Fetu, сохраняя
/// обязательную проверку домена и предупреждение о необычных символах (IDN).
Future<bool> showExternalLinkConfirmSheet(
  BuildContext context, {
  required String displayHost,
  required bool isInternational,
}) async {
  final confirmed = await showAppSheet<bool>(
    context,
    useSafeArea: true,
    builder: (sheetContext) => _ExternalLinkConfirmSheet(
      displayHost: displayHost,
      isInternational: isInternational,
    ),
  );
  return confirmed == true;
}

class _ExternalLinkConfirmSheet extends StatelessWidget {
  const _ExternalLinkConfirmSheet({
    required this.displayHost,
    required this.isInternational,
  });

  final String displayHost;
  final bool isInternational;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final accent = isInternational
        ? AppColors.warningFor(brightness)
        : scheme.onSurfaceVariant;
    final brand = AppColors.brandFor(brightness);
    final onBrand = AppColors.onBrandFor(brightness);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isInternational
                        ? accent.withValues(alpha: 0.14)
                        : scheme.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isInternational
                        ? Icons.warning_amber_rounded
                        : Icons.open_in_new_rounded,
                    size: 20,
                    color: isInternational ? accent : scheme.onSurface,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.cabinetLinkConfirmTitle,
                    style: AppTypography.h3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.language_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      displayHost,
                      style: AppTypography.labelMedium.copyWith(
                        color: context.palette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.cabinetLinkConfirmBody(displayHost),
              style: AppTypography.bodySmall.copyWith(
                color: context.palette.textSecondary,
                height: 1.4,
              ),
            ),
            if (isInternational) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.30)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.cabinetLinkConfirmIdn,
                        style: AppTypography.bodySmall.copyWith(
                          color: context.palette.textPrimary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: FocusHighlightBox(
                    borderRadius: BorderRadius.circular(24),
                    child: Material(
                      color: scheme.onSurface.withValues(alpha: 0.06),
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: scheme.onSurface.withValues(alpha: 0.08),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        autofocus: true,
                        onTap: () => Navigator.of(context).pop(false),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Center(
                            child: Text(
                              l10n.actionCancel,
                              style: AppTypography.labelMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FocusHighlightBox(
                    borderRadius: BorderRadius.circular(24),
                    child: Material(
                      color: isInternational ? accent : brand,
                      shape: const StadiumBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.of(context).pop(true),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Center(
                            child: Text(
                              l10n.cabinetLinkOpen,
                              style: AppTypography.labelMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isInternational
                                    ? AppColors.onBrandFor(Brightness.light)
                                    : onBrand,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
