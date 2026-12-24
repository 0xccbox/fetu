import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/rule_set_source_spec.dart';
import '../services/ruleset_catalog_helper.dart';

/// Компактный список конкретных `.srs`-файлов пакета и их репозиториев.
///
/// Показывает пользователю, что именно скачивается с GitHub: имя файла и
/// источник, без общих фраз вроде «банки и Госуслуги».
class PackSourcesSummary extends StatelessWidget {
  /// Создаёт сводку источников [sources].
  const PackSourcesSummary({super.key, required this.sources});

  /// Файлы `.srs`, входящие в пакет.
  final List<RuleSetSourceSpec> sources;

  @override
  Widget build(BuildContext context) {
    if (sources.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final muted = context.palette.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.routingPackFilesTitle,
            style: AppTypography.caption.copyWith(
              color: muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          for (final source in sources)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                RuleSetCatalogHelper.sourceFileLabel(source),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
  }
}
