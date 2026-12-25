/// Шторка выбора нескольких найденных подписок (текст бота, файл или `.fetu`).
library;

import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';
import '../services/subscription_url_rules.dart';

/// Открывает чек-лист найденных подписок и возвращает выбранные URL.
Future<List<String>?> showMultiSubscriptionImportSheet(
  BuildContext context, {
  required List<ImportCandidateItem> candidates,
  int? freeSlots,
}) =>
    showAppSheet<List<String>>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FetuSensitiveContent(
        child: MultiSubscriptionImportSheet(
          candidates: candidates,
          freeSlots: freeSlots,
        ),
      ),
    );

/// Чек-лист найденных ссылок с пометками «Обновится» и выбором нужных.
class MultiSubscriptionImportSheet extends StatefulWidget {
  /// Создаёт шторку.
  const MultiSubscriptionImportSheet({
    super.key,
    required this.candidates,
    this.freeSlots,
  });

  /// Найденные подписки.
  final List<ImportCandidateItem> candidates;

  /// Сколько свободных слотов осталось (null — не показывать счётчик).
  final int? freeSlots;

  @override
  State<MultiSubscriptionImportSheet> createState() =>
      _MultiSubscriptionImportSheetState();
}

class _MultiSubscriptionImportSheetState
    extends State<MultiSubscriptionImportSheet> {
  late final Set<String> _selected;
  late final Set<String> _duplicateHosts;

  @override
  void initState() {
    super.initState();
    final counts = <String, int>{};
    for (final c in widget.candidates) {
      final host = SubscriptionUrlRules.displayHost(c.url).toLowerCase();
      if (host.isNotEmpty) counts[host] = (counts[host] ?? 0) + 1;
    }
    _duplicateHosts = {
      for (final entry in counts.entries)
        if (entry.value > 1) entry.key,
    };
    final fresh = widget.candidates.where((c) => !c.alreadyAdded);
    _selected = (fresh.isNotEmpty ? fresh : widget.candidates)
        .map((c) => c.url)
        .toSet();
  }

  void _toggleAll() {
    setState(() {
      if (_selected.length == widget.candidates.length) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(widget.candidates.map((c) => c.url));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final allSelected = _selected.length == widget.candidates.length;
    final selectedNewCount = widget.candidates
        .where((c) => !c.alreadyAdded && _selected.contains(c.url))
        .length;
    final exceedsSlots =
        widget.freeSlots != null && selectedNewCount > widget.freeSlots!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.subMultiFoundTitle(widget.candidates.length),
                      style: AppTypography.h3,
                    ),
                  ),
                ),
                if (widget.candidates.length > 1)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _toggleAll,
                    child: Text(
                      allSelected
                          ? l10n.subShareClearSelection
                          : l10n.subShareSelectAll,
                    ),
                  ),
              ],
            ),
            if (widget.freeSlots != null) ...[
              Text(
                l10n.subShareFreeSlots(widget.freeSlots!),
                style: AppTypography.caption.copyWith(
                  color: exceedsSlots
                      ? AppColors.warningFor(theme.brightness)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in widget.candidates)
                      _ImportTile(
                        item: item,
                        selected: _selected.contains(item.url),
                        brand: brand,
                        showSuffix: _duplicateHosts.contains(
                          SubscriptionUrlRules.displayHost(item.url)
                              .toLowerCase(),
                        ),
                        onChanged: (checked) => setState(() {
                          if (checked) {
                            _selected.add(item.url);
                          } else {
                            _selected.remove(item.url);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
            if (exceedsSlots) ...[
              const SizedBox(height: 8),
              Text(
                l10n.subShareLimitHint,
                style: AppTypography.caption
                    .copyWith(color: AppColors.warningFor(theme.brightness)),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 52),
                shape: const StadiumBorder(),
              ),
              onPressed: _selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop<List<String>>(
                        [
                          for (final c in widget.candidates)
                            if (_selected.contains(c.url)) c.url,
                        ],
                      ),
              child: Text(l10n.subMultiImportButton(_selected.length)),
            ),
          ],
        ),
      ),
    );
  }
}

String _maskedSuffix(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return '';
  final source = uri.pathSegments.isNotEmpty
      ? uri.pathSegments.last
      : (uri.query.isNotEmpty ? uri.query : '');
  if (source.isEmpty) return '';
  if (source.length <= 4) return '…$source';
  return '…${source.substring(source.length - 4)}';
}

class _ImportTile extends StatelessWidget {
  const _ImportTile({
    required this.item,
    required this.selected,
    required this.brand,
    required this.showSuffix,
    required this.onChanged,
  });

  final ImportCandidateItem item;
  final bool selected;
  final Color brand;
  final bool showSuffix;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final domain = SubscriptionUrlRules.displayHost(item.url);
    final title = item.name.trim().isNotEmpty
        ? item.name.trim()
        : (domain.isNotEmpty ? domain : l10n.subDefaultTitle);
    final suffix = showSuffix ? _maskedSuffix(item.url) : '';
    final subtitleParts = <String>[
      if (suffix.isNotEmpty) suffix,
      if (item.serverCount > 0) l10n.subCabinetNodesCount(item.serverCount),
      if (domain.isNotEmpty && domain != title) domain,
      if (item.alreadyAdded) l10n.subShareWillUpdateBadge,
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
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: CheckboxListTile(
            value: selected,
            activeColor: brand,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (v) => onChanged(v ?? false),
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelMedium,
            ),
            subtitle: subtitleParts.isEmpty
                ? null
                : Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: item.alreadyAdded
                          ? brand
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
