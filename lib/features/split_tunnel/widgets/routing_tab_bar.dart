import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';

/// Вкладки экрана маршрутизации.
enum RoutingTab {
  /// Приложения: Android-пакеты или программы компьютера (Windows/Linux).
  apps,

  /// Свои сайты.
  sites,

  /// Готовые списки и геобазы.
  lists,
}

/// Тонкий минималистичный переключатель вкладок «Приложения · Сайты · Списки».
///
/// Без тяжёлой вложенной рамки («матрёшки»): лёгкая линия внизу, мягкая
/// подсветка активного текста и отдельный микро-бейдж с числом правил.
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

  /// Число правил на вкладках.
  final Map<RoutingTab, int> counts;

  /// Обработчик выбора.
  final ValueChanged<RoutingTab> onSelected;

  String _title(AppLocalizations l10n, RoutingTab tab) => switch (tab) {
        RoutingTab.apps => l10n.routingTabApps,
        RoutingTab.sites => l10n.routingTabSites,
        RoutingTab.lists => l10n.routingTabLists,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: theme.dividerColor.withValues(alpha: 0.28),
            ),
          ),
        ),
        child: Row(
          children: [
            for (final tab in tabs)
              Expanded(
                child: _SlimTabButton(
                  title: _title(l10n, tab),
                  count: counts[tab] ?? 0,
                  selected: tab == selected,
                  brand: brand,
                  onTap: () => onSelected(tab),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SlimTabButton extends StatelessWidget {
  const _SlimTabButton({
    required this.title,
    required this.count,
    required this.selected,
    required this.brand,
    required this.onTap,
  });

  final String title;
  final int count;
  final bool selected;
  final Color brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semanticsLabel = count > 0 ? '$title ($count)' : title;

    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(10),
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticsLabel,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 10,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: AppMotion.resolve(
                            context,
                            AppMotion.standard,
                          ),
                          curve: AppMotion.standardCurve,
                          style: AppTypography.labelMedium.copyWith(
                            color: selected
                                ? brand
                                : context.palette.textSecondary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                          child: Text(title, maxLines: 1),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: 5),
                          AnimatedContainer(
                            duration: AppMotion.resolve(
                              context,
                              AppMotion.standard,
                            ),
                            curve: AppMotion.standardCurve,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? brand.withValues(alpha: 0.14)
                                  : theme.colorScheme.onSurface
                                      .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: AnimatedDefaultTextStyle(
                              duration: AppMotion.resolve(
                                context,
                                AppMotion.standard,
                              ),
                              curve: AppMotion.standardCurve,
                              style: AppTypography.caption.copyWith(
                                color: selected
                                    ? brand
                                    : context.palette.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                              child: Text('$count'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: AppMotion.resolve(context, AppMotion.medium),
                  curve: AppMotion.emphasizedCurve,
                  height: 2.5,
                  width: selected ? 36 : 0,
                  decoration: BoxDecoration(
                    color: selected ? brand : AppColors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
