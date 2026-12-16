part of 'status_dashboard_card.dart';

/// Матовая нижняя капсула трафика.
class _TrafficPill extends StatelessWidget {
  const _TrafficPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    return _NotchPill(
      icon: Icons.swap_vert_rounded,
      label: label,
      fillColor:
          isDark ? AppColors.brandContainerDark : AppColors.brandContainerLight,
      borderColor: brand.withOpacity(isDark ? 0.65 : 0.72),
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
      bold: true,
      tabular: true,
    );
  }
}

/// Единый компактный ярлычок-капсула, врезанный в верхнюю или нижнюю грань карточки.
///
/// Цвет, иконка и подпись меняются плавно: статус «Защищаем соединение»
/// перетекает в «Защищено» с мягким «доводом» галочки, а не рывком.
class _NotchPill extends StatelessWidget {
  const _NotchPill({
    required this.icon,
    required this.label,
    required this.fillColor,
    required this.borderColor,
    required this.iconColor,
    required this.textColor,
    required this.bold,
    this.tabular = false,
  });

  final IconData icon;
  final String label;
  final Color fillColor;
  final Color borderColor;
  final Color iconColor;
  final Color textColor;
  final bool bold;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle =
        (tabular ? AppTypography.tabularNums : AppTypography.caption).copyWith(
      fontSize: 11,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
      color: textColor,
      letterSpacing: 0.1,
    );
    return Material(
      color: theme.scaffoldBackgroundColor,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 22),
          child: AnimatedSize(
            duration: AppMotion.resolve(context, AppMotion.medium),
            curve: AppMotion.emphasizedCurve,
            alignment: Alignment.center,
            child: AnimatedContainer(
              duration: AppMotion.resolve(context, AppMotion.standard),
              curve: AppMotion.standardCurve,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 0.9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.resolve(context, AppMotion.medium),
                    switchInCurve: AppMotion.popoverCurve,
                    switchOutCurve: AppMotion.exitCurve,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.55, end: 1)
                            .animate(animation),
                        child: child,
                      ),
                    ),
                    child: Icon(
                      icon,
                      key: ValueKey<IconData>(icon),
                      size: 11.5,
                      color: iconColor,
                    ),
                  ),
                  const SizedBox(width: 4.5),
                  Flexible(
                    child: AppAnimatedText(
                      label,
                      maxLines: 1,
                      style: textStyle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Аккуратный маленький бейдж статуса, врезанный в верхнюю грань.
class _NotchBadge extends StatelessWidget {
  const _NotchBadge({
    required this.tone,
    required this.label,
  });

  final StatusTone tone;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = tone.color(theme);
    final active = tone == StatusTone.on;

    final icon = switch (tone) {
      StatusTone.on => Icons.verified_user_rounded,
      StatusTone.progress => Icons.sync_rounded,
      StatusTone.error => Icons.gpp_maybe_rounded,
      StatusTone.off => Icons.shield_outlined,
    };

    if (active) {
      final fg = AppColors.onBrandFor(theme.brightness);
      return _NotchPill(
        icon: icon,
        label: label,
        fillColor: color,
        borderColor: color,
        iconColor: fg,
        textColor: fg,
        bold: true,
      );
    }

    final bgColor = switch (tone) {
      StatusTone.on => color,
      StatusTone.progress => color.withOpacity(0.14),
      StatusTone.error => color.withOpacity(0.14),
      StatusTone.off => scheme.surfaceContainerHighest.withOpacity(0.9),
    };

    return _NotchPill(
      icon: icon,
      label: label,
      fillColor: bgColor,
      borderColor: scheme.outlineVariant.withOpacity(0.3),
      iconColor: color,
      textColor: color,
      bold: false,
    );
  }
}

class _TimerColumn extends StatelessWidget {
  const _TimerColumn({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AppAnimatedText(
            value,
            maxLines: 1,
            style: AppTypography.tabularNums.copyWith(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 2.5),
                Text(
                  label,
                  maxLines: 1,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AppAnimatedText(
              value,
              maxLines: 1,
              style: AppTypography.tabularNums.copyWith(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
