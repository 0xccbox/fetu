import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/components/focus_highlight_box.dart';
import '../../../design_system/theme/app_colors.dart';
import '../../../design_system/theme/app_palette.dart';
import '../../../design_system/typography/app_typography.dart';
import '../models/provider_cabinet.dart';

/// Действенная карточка провайдера (`provider_custom_cards`): заголовок,
/// подзаголовок и копирование значения (реферальный код).
///
/// В стиле остальных плашек профиля: одна рамка, без тени и без вложений.
class ProviderCardTile extends StatelessWidget {
  /// Создаёт карточку.
  const ProviderCardTile({
    super.key,
    required this.card,
    required this.onCopy,
  });

  /// Данные карточки.
  final ProviderCard card;

  /// Обработчик копирования (null — кнопка не показывается).
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ExcludeFocus(
        excluding: onCopy == null,
        child: FocusHighlightBox(
          borderRadius: BorderRadius.circular(18),
          child: Material(
            color: scheme.onSurface.withValues(alpha: 0.03),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusColor: AppColors.transparent,
              onTap: onCopy,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.card_giftcard_outlined,
                        color: AppColors.accentWarm,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              card.title,
                              style: AppTypography.labelMedium
                                  .copyWith(color: palette.textPrimary),
                            ),
                            if (card.subtitle != null)
                              Text(
                                card.subtitle!,
                                style: AppTypography.caption
                                    .copyWith(color: palette.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      if (onCopy != null)
                        ExcludeFocus(
                          child: IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 20),
                            tooltip: l10n.subTooltipCopy,
                            onPressed: onCopy,
                          ),
                        ),
                    ],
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
