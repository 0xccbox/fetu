/// Компактный предпросмотр стран подписки (флаги + названия без IP и ссылок).
library;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'server_location.dart';

/// Показывает флаги и локализованные названия стран подписки (или число серверов).
///
/// Ограничивает число чипов на экране, чтобы карточка оставалась компактной и
/// понятной с первого взгляда даже на телевизоре.
class ShareCountryPreview extends StatelessWidget {
  /// Создаёт компактный список стран для [countries] с запасом [serverCount].
  const ShareCountryPreview({
    super.key,
    required this.countries,
    this.serverCount = 0,
    this.maxVisible = 3,
  });

  /// Уникальные ISO-2 коды стран серверов.
  final List<String> countries;

  /// Общее число серверов (используется, если коды стран не переданы).
  final int serverCount;

  /// Сколько стран показать перед компактным `+N`.
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final languageCode = Localizations.localeOf(context).languageCode;

    if (countries.isEmpty) {
      if (serverCount <= 0) return const SizedBox.shrink();
      return Text(
        l10n.subCabinetNodesCount(serverCount),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption.copyWith(color: palette.textSecondary),
      );
    }

    final visible = countries.take(maxVisible).toList(growable: false);
    final overflow = countries.length - visible.length;

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final code in visible)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CountryFlag(country: code, size: 13),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  countryDisplayName(code, languageCode),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        if (overflow > 0)
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '+$overflow',
              style: AppTypography.caption.copyWith(
                color: palette.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}
