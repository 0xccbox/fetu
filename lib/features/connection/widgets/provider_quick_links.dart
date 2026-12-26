import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'provider_links_bar.dart';

/// Ссылки провайдера (сайт, бот, поддержка) в виде аккуратного ряда капсул.
///
/// Для 2–3 ссылок при обычном масштабе текста выравнивает ширину всех капсул
/// по самой аккуратной сетке, чтобы на любом языке «Сайт», «Бот» и «Поддержка»
/// выглядели сбалансированно. Одна капсула остаётся компактной по центру.
/// На очень узких экранах или при крупном шрифте ряд плавно переносится
/// в [Wrap] без обрезки.
class ProviderQuickLinks extends StatelessWidget {
  /// Создаёт ряд ссылок; пустой список ничего не рисует.
  const ProviderQuickLinks({
    super.key,
    required this.links,
    this.trustedHosts = const <String>[],
  });

  /// Максимум видимых ссылок (Сайт → Бот → Поддержка); остальные не выводятся.
  static const visibleCount = 3;

  static const double _gap = 8;
  static const double _minEqualItemWidth = 92;
  static const double _maxEqualRowWidth = 420;

  /// Ссылки провайдера в порядке приоритета.
  final List<ProviderLink> links;

  /// Доверенные домены подписки (открываются без подтверждения).
  final Iterable<String> trustedHosts;

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final visible = links.take(visibleCount).toList(growable: false);
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;

    Widget buildPill(int index, ProviderLink link, {bool expand = false}) =>
        AppStaggeredReveal(
          index: index,
          offset: const Offset(0, 0.10),
          child: _LinkPill(
            icon: link.icon,
            label: link.label(l10n),
            expand: expand,
            onTap: () => openProviderLink(
              context,
              link.uri,
              trustedHosts: trustedHosts,
            ),
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final canEqualRow = visible.length >= 2 &&
            textScale < 1.35 &&
            maxWidth.isFinite &&
            maxWidth >=
                visible.length * _minEqualItemWidth +
                    (visible.length - 1) * _gap;

        if (canEqualRow) {
          final targetWidth = visible.length == 2
              ? maxWidth.clamp(0.0, 290.0)
              : maxWidth.clamp(0.0, _maxEqualRowWidth);
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: targetWidth),
              child: Row(
                children: [
                  for (var i = 0; i < visible.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(child: buildPill(i, visible[i], expand: true)),
                  ],
                ],
              ),
            ),
          );
        }

        // Center растягивается на доступную ширину и центрирует Wrap: сам Wrap
        // сжимается по содержимому, поэтому без него капсулы прижимались бы к краю.
        return Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (index, link) in visible.indexed)
                buildPill(index, link),
            ],
          ),
        );
      },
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
    this.expand = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool expand;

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
            : scheme.onSurface.withValues(alpha: 0.055);
    final border = BorderSide(
      color: scheme.onSurface.withValues(alpha: pressed ? 0.14 : 0.07),
      width: 0.8,
    );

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
                widthFactor: widget.expand ? null : 1,
                child: AnimatedScale(
                  scale: pressed &&
                          MediaQuery.maybeDisableAnimationsOf(context) != true
                      ? 0.96
                      : 1.0,
                  duration: AppMotion.resolve(context, AppMotion.fast),
                  curve: AppMotion.emphasizedCurve,
                  child: AnimatedContainer(
                    duration: AppMotion.resolve(context, AppMotion.fast),
                    curve: AppMotion.standardCurve,
                    width: widget.expand ? double.infinity : null,
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.expand ? 8 : 14,
                      vertical: 8,
                    ),
                    decoration: ShapeDecoration(
                      color: fill,
                      shape: StadiumBorder(side: border),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            widget.icon,
                            size: 14.5,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTypography.labelMedium.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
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
      ),
    );
  }
}
