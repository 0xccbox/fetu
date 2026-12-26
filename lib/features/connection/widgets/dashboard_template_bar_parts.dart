part of 'dashboard_template_bar.dart';

class _SideHighlight extends StatelessWidget {
  const _SideHighlight({
    required this.isLeft,
    required this.width,
    required this.active,
    required this.fill,
    required this.border,
    required this.shadows,
    required this.duration,
  });

  final bool isLeft;
  final double width;
  final bool active;
  final Color fill;
  final Color border;
  final List<BoxShadow>? shadows;
  final Duration duration;

  static const double _inset = 2;

  @override
  Widget build(BuildContext context) {
    const height = DashboardTemplateBar.wingHeight - _inset * 2;
    return Positioned(
      left: isLeft ? _inset : null,
      right: isLeft ? null : _inset,
      top: _inset,
      width: width.clamp(0.0, double.infinity),
      height: height,
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: duration,
          opacity: active ? 1 : 0,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: fill,
              shadows: shadows,
              shape: StadiumBorder(
                side: BorderSide(color: border, width: 0.8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel({
    required this.template,
    required this.selected,
    required this.isCenter,
    required this.onTap,
  });

  final ProtectionTemplate template;
  final bool selected;
  final bool isCenter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    final (label, semanticsDesc) = switch (template) {
      ProtectionTemplate.smart => (
          l10n.templateSmartShort,
          l10n.templateSmartTitle,
        ),
      ProtectionTemplate.maximum => (
          l10n.templateMaxShort,
          l10n.templateMaxTitle,
        ),
      ProtectionTemplate.selective => (
          l10n.templateListShort,
          l10n.templateListTitle,
        ),
    };

    // Строго ограниченная высота внутри FittedBox масштабирует текст вниз при
    // крупном системном шрифте, чтобы низ букв никогда не касался рамки капсулы.
    final safeTextHeight = isCenter ? 24.0 : 18.0;
    final fontSize = isCenter ? 12.5 : 10.8;
    final horizontalPad = isCenter ? 6.0 : 10.0;

    return Semantics(
      button: true,
      selected: selected,
      enabled: true,
      label: semanticsDesc,
      excludeSemantics: true,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: AppColors.transparent,
          child: InkWell(
            onTap: onTap,
            splashColor: AppColors.transparent,
            highlightColor: AppColors.transparent,
            hoverColor: AppColors.transparent,
            focusColor: AppColors.transparent,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: DashboardTemplateBar.touchHeight,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Center(
                  child: SizedBox(
                    height: safeTextHeight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: AnimatedDefaultTextStyle(
                        duration: AppMotion.resolve(context, AppMotion.fast),
                        style: AppTypography.labelMedium.copyWith(
                          fontSize: fontSize,
                          height: 1.05,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          strutStyle: const StrutStyle(
                            forceStrutHeight: true,
                            height: 1.05,
                          ),
                        ),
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
