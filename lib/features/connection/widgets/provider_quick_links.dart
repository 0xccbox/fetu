import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'provider_links_bar.dart';

/// Ссылки провайдера (сайт, бот, поддержка) в виде компактных «таблеток».
///
/// Показывает не больше [visibleCount] самых важных ссылок по центру: одна
/// капсула стоит ровно посередине, две и три — симметрично относительно центра.
/// Зона нажатия остаётся не меньше 48 dp; на узких экранах (<360dp) или при
/// крупном шрифте капсулы переносятся на следующую строку без обрезки до
/// одного символа. Остальные ссылки провайдера (правила, политика и т.п.)
/// на главном экране не показываются — меню «Другие ссылки» убрано.
class ProviderQuickLinks extends StatelessWidget {
  /// Создаёт ряд ссылок; пустой список ничего не рисует.
  const ProviderQuickLinks({
    super.key,
    required this.links,
    this.trustedHosts = const <String>[],
  });

  /// Максимум видимых ссылок (Сайт → Бот → Поддержка); остальные не выводятся.
  static const visibleCount = 3;

  /// Ссылки провайдера в порядке приоритета.
  final List<ProviderLink> links;

  /// Доверенные домены подписки (открываются без подтверждения).
  final Iterable<String> trustedHosts;

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final visible = links.take(visibleCount).toList(growable: false);

    // Center растягивается на доступную ширину и центрирует Wrap: сам Wrap
    // сжимается по содержимому, поэтому без него капсулы прижимались бы к краю.
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final (index, link) in visible.indexed)
            AppStaggeredReveal(
              index: index,
              offset: const Offset(0, 0.10),
              child: _LinkPill(
                icon: link.icon,
                label: link.label(l10n),
                onTap: () => openProviderLink(
                  context,
                  link.uri,
                  trustedHosts: trustedHosts,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Капсула-ссылка с откликом строго по форме самой капсулы.
///
/// Стандартная подсветка [InkWell] закрашивает всю зону нажатия 48 dp
/// скруглённым прямоугольником и рисует вокруг капсулы серый «ореол».
/// Поэтому оверлей отключён, а наведение/нажатие меняют заливку самой
/// капсулы; рамка фокуса (клавиатура/TV) повторяет её овальную форму.
class _LinkPill extends StatefulWidget {
  const _LinkPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_LinkPill> createState() => _LinkPillState();
}

class _LinkPillState extends State<_LinkPill> {
  final WidgetStatesController _states = WidgetStatesController();

  @override
  void initState() {
    super.initState();
    _states.addListener(_onStatesChanged);
  }

  @override
  void dispose() {
    _states.removeListener(_onStatesChanged);
    _states.dispose();
    super.dispose();
  }

  void _onStatesChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final states = _states.value;
    final pressed = states.contains(WidgetState.pressed);
    final hovered = states.contains(WidgetState.hovered);
    final fill = pressed
        ? scheme.onSurface.withValues(alpha: 0.14)
        : hovered
            ? scheme.onSurface.withValues(alpha: 0.10)
            : scheme.onSurface.withValues(alpha: 0.06);

    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            statesController: _states,
            customBorder: const StadiumBorder(),
            overlayColor: const WidgetStatePropertyAll(AppColors.transparent),
            focusColor: AppColors.transparent,
            hoverColor: AppColors.transparent,
            splashColor: AppColors.transparent,
            highlightColor: AppColors.transparent,
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                widthFactor: 1,
                child: AnimatedScale(
                  scale: pressed &&
                          MediaQuery.maybeDisableAnimationsOf(context) != true
                      ? 0.95
                      : 1.0,
                  duration: AppMotion.resolve(context, AppMotion.fast),
                  curve: AppMotion.emphasizedCurve,
                  child: AnimatedContainer(
                    duration: AppMotion.resolve(context, AppMotion.fast),
                    curve: AppMotion.standardCurve,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: ShapeDecoration(
                      color: fill,
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          widget.icon,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            widget.label,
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
