/// Карточка провайдера с галочкой выбора и живым статусом доставки.
library;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';
import 'share_device_icon.dart';

/// Компактная строка выбора провайдера для отправки, раздачи или экспорта.
class ShareProviderTile extends StatelessWidget {
  /// Создаёт строку выбора провайдера.
  const ShareProviderTile({
    super.key,
    required this.provider,
    required this.selected,
    required this.enabled,
    required this.onChanged,
    this.willUpdate = false,
    this.status,
    this.errorCode,
  });

  /// Данные провайдера.
  final ShareableProvider provider;

  /// Выбран ли провайдер галочкой.
  final bool selected;

  /// Доступен ли переключатель.
  final bool enabled;

  /// Вызывается при изменении галочки.
  final ValueChanged<bool> onChanged;

  /// Уже есть ли этот URL на принимающем устройстве («Обновится»).
  final bool willUpdate;

  /// Живой статус после отправки (если уже отправляли в этой сессии).
  final ShareItemStatus? status;

  /// Код ошибки элемента для нейтрального отображения отмены.
  final String? errorCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final warning = AppColors.warningFor(theme.brightness);
    final title = provider.name.trim().isEmpty
        ? l10n.subDefaultTitle
        : provider.name.trim();
    final meta = <String>[
      if (provider.serverCount > 0)
        l10n.subCabinetNodesCount(provider.serverCount),
      if (provider.domain.isNotEmpty && provider.domain != title)
        provider.domain,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: selected
              ? brand.withValues(alpha: 0.08)
              : theme.colorScheme.onSurface.withValues(alpha: 0.03),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected
                  ? brand.withValues(alpha: 0.5)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: CheckboxListTile(
            value: selected,
            enabled: enabled,
            activeColor: brand,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: enabled ? (v) => onChanged(v ?? false) : null,
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelMedium,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (meta.isNotEmpty)
                  Text(
                    meta.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption
                        .copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (status != null)
                      ShareStatusChip(status: status!, errorCode: errorCode)
                    else ...[
                      if (provider.isExpired)
                        _BadgePill(
                          label: l10n.subShareExpiredBadge,
                          color: warning,
                        ),
                      if (willUpdate)
                        _BadgePill(
                          label: l10n.subShareWillUpdateBadge,
                          color: brand,
                        ),
                      _BadgePill(
                        label: provider.supportsDeviceKey
                            ? l10n.subShareNewKeyBadge
                            : l10n.subShareSharedLinkBadge,
                        color: provider.supportsDeviceKey
                            ? brand
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
