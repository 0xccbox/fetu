import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import 'provider_links_bar.dart';

/// Ссылки провайдера (сайт, бот, поддержка) в виде компактных «таблеток».
///
/// Зона нажатия остаётся не меньше 48 dp; на узких экранах (<360dp) или
/// при крупном шрифте пилюли переходят в [Wrap] без обрезки до 1 символа.
class ProviderQuickLinks extends StatelessWidget {
  /// Создаёт ряд ссылок; пустой список ничего не рисует.
  const ProviderQuickLinks({
    super.key,
    required this.links,
    this.alignment = MainAxisAlignment.start,
    this.trustedHosts = const <String>[],
  });

  /// Максимум видимых ссылок, остальные уходят в меню «Ещё».
  static const visibleCount = 3;

  /// Ссылки провайдера в порядке приоритета.
  final List<ProviderLink> links;

  /// Выравнивание ряда ссылок.
  final MainAxisAlignment alignment;

  /// Доверенные домены подписки (открываются без подтверждения).
  final Iterable<String> trustedHosts;

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final visible = links.take(visibleCount).toList(growable: false);
    final overflowMenu = links.length > visibleCount
        ? FocusHighlightBox(
            borderRadius: BorderRadius.circular(24),
            child: PopupMenuButton<ProviderLink>(
              tooltip: l10n.homeMoreLinks,
              icon: Icon(
                Icons.more_horiz_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onSelected: (link) => openProviderLink(
                context,
                link.uri,
                trustedHosts: trustedHosts,
              ),
              itemBuilder: (_) => [
                for (final link in links.skip(visibleCount))
                  PopupMenuItem(
                    value: link,
                    child: Text(link.label(l10n)),
                  ),
              ],
            ),
          )
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final useWrap = visible.length > 1 &&
            (AppBreakpoints.isCompact(width) || textScale >= 1.3);

        if (useWrap) {
          final wrapAlignment = switch (alignment) {
            MainAxisAlignment.center => WrapAlignment.center,
            MainAxisAlignment.end => WrapAlignment.end,
            _ => WrapAlignment.start,
          };
          return Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: wrapAlignment,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final link in visible)
                _pill(context, l10n, link, stretch: false),
              if (overflowMenu != null) overflowMenu,
            ],
          );
        }

        // На обычной ширине 2–3 ссылки делят строку поровну; одиночная — гибкая.
        final stretch = visible.length > 1;
        return Row(
          mainAxisAlignment: alignment,
          children: [
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              if (stretch)
                Expanded(
                  child: _pill(context, l10n, visible[i], stretch: true),
                )
              else
                Flexible(
                  child: _pill(context, l10n, visible[i], stretch: false),
                ),
            ],
            if (overflowMenu != null) overflowMenu,
          ],
        );
      },
    );
  }

  Widget _pill(
    BuildContext context,
    AppLocalizations l10n,
    ProviderLink link, {
    required bool stretch,
  }) =>
      _LinkPill(
        icon: link.icon,
        label: link.label(l10n),
        stretch: stretch,
        onTap: () => openProviderLink(
          context,
          link.uri,
          trustedHosts: trustedHosts,
        ),
      );
}

class _LinkPill extends StatelessWidget {
  const _LinkPill({
    required this.icon,
    required this.label,
    required this.stretch,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Тянуть ли таблетку на всю выделенную ширину (подпись по центру).
  final bool stretch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: AppColors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            focusColor: AppColors.transparent,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                widthFactor: stretch ? null : 1.0,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.onSurface.withOpacity(0.06),
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize:
                          stretch ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 14, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMedium.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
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
      ),
    );
  }
}
