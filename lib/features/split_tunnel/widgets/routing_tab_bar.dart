import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Вкладки экрана маршрутизации.
enum RoutingTab {
  /// Приложения (только Android).
  apps,

  /// Свои сайты.
  sites,

  /// Готовые списки.
  lists,
}

/// Переключатель вкладок «Приложения · Сайты · Списки» в одну строку.
///
/// Рядом с названием показывается число правил, если они есть. Подписи
/// сжимаются, а не режутся — на узком экране и при крупном шрифте.
class RoutingTabBar extends StatelessWidget {
  /// Создаёт переключатель.
  const RoutingTabBar({
    super.key,
    required this.tabs,
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  /// Доступные вкладки в порядке показа.
  final List<RoutingTab> tabs;

  /// Выбранная вкладка.
  final RoutingTab selected;

  /// Число правил на вкладках (для вкладок без правил можно не указывать).
  final Map<RoutingTab, int> counts;

  /// Обработчик выбора.
  final ValueChanged<RoutingTab> onSelected;

  String _label(AppLocalizations l10n, RoutingTab tab) {
    final name = switch (tab) {
      RoutingTab.apps => l10n.routingTabApps,
      RoutingTab.sites => l10n.routingTabSites,
      RoutingTab.lists => l10n.routingTabLists,
    };
    final count = counts[tab] ?? 0;
    return count > 0 ? '$name · $count' : name;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<RoutingTab>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            minimumSize: WidgetStatePropertyAll(Size(0, 44)),
            padding:
                WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
          ),
          segments: [
            for (final tab in tabs)
              ButtonSegment<RoutingTab>(
                value: tab,
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_label(l10n, tab), maxLines: 1),
                ),
              ),
          ],
          selected: {selected},
          onSelectionChanged: (set) => onSelected(set.first),
        ),
      ),
    );
  }
}
