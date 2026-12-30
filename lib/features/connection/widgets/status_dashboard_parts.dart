part of 'status_dashboard_card.dart';

/// Единый компактный ярлычок-капсула, врезанный в верхнюю грань карточки.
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
  });

  final IconData icon;
  final String label;
  final Color fillColor;
  final Color borderColor;
  final Color iconColor;
  final Color textColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = AppTypography.caption.copyWith(
      fontSize: 12,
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
          constraints: const BoxConstraints(minHeight: 26),
          child: AnimatedSize(
            duration: AppMotion.resolve(context, AppMotion.medium),
            curve: AppMotion.emphasizedCurve,
            alignment: Alignment.center,
            child: AnimatedContainer(
              duration: AppMotion.resolve(context, AppMotion.standard),
              curve: AppMotion.standardCurve,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(14),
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
                      size: 12.5,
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
    this.isWarning = false,
    this.isPause = false,
  });

  final StatusTone tone;
  final String label;
  final bool isWarning;
  final bool isPause;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color =
        isWarning ? AppColors.warningFor(theme.brightness) : tone.color(theme);
    final active = tone == StatusTone.on;

    final icon = isPause
        ? Icons.pause_circle_outline_rounded
        : isWarning
            ? Icons.warning_amber_rounded
            : switch (tone) {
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
      StatusTone.progress => color.withValues(alpha: 0.14),
      StatusTone.error => color.withValues(alpha: 0.14),
      StatusTone.off => scheme.surfaceContainerHighest,
    };

    return _NotchPill(
      icon: icon,
      label: label,
      fillColor: bgColor,
      borderColor: isWarning
          ? color.withValues(alpha: 0.35)
          : scheme.onSurface.withValues(alpha: 0.14),
      iconColor: color,
      textColor: tone == StatusTone.off ? scheme.onSurface : color,
      bold: false,
    );
  }
}

/// Значение телеметрии без анимации и без «прыжков» размера.
///
/// Цифры табличные, а ширину слота задаёт расчётная ширина образца
/// максимальной длины: при смене секунд и скоростей масштаб текста и колонок
/// не меняется (даже на узком экране с крупным шрифтом).
class _StableNumberText extends StatelessWidget {
  const _StableNumberText(
    this.text, {
    required this.style,
    this.reserveText,
  });

  /// Показываемое значение.
  final String text;

  /// Стиль цифр.
  final TextStyle style;

  /// Образец максимальной ширины; null — ширина по самому значению
  /// (для таймера с табличными цифрами и строки трафика, где важна
  /// плотная пара «иконка + значение» по центру).
  final String? reserveText;

  @override
  Widget build(BuildContext context) {
    final resolved = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final reserve = reserveText;
    if (reserve == null) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: resolved,
        ),
      );
    }
    final painter = TextPainter(
      text: TextSpan(text: reserve, style: resolved),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final slotWidth = painter.width;
    painter.dispose();
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: slotWidth,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.center,
          style: resolved,
        ),
      ),
    );
  }
}

/// Центральная колонка: время и общий трафик внутри карточки.
class _TimerColumn extends StatelessWidget {
  const _TimerColumn({
    required this.value,
    this.traffic,
  });

  final String value;
  final String? traffic;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trafficLabel = traffic?.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StableNumberText(
              value,
              style: AppTypography.tabularNums.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                letterSpacing: 0.3,
              ),
            ),
            if (trafficLabel != null && trafficLabel.isNotEmpty) ...[
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.swap_vert_rounded,
                      size: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 3),
                    // Без резерва ширины: стрелка и значение стоят вплотную
                    // и центрируются под таймером одной парой.
                    _StableNumberText(
                      trafficLabel,
                      style: AppTypography.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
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
                  size: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 2.5),
                Text(
                  label,
                  maxLines: 1,
                  style: AppTypography.caption.copyWith(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          _StableNumberText(
            value,
            reserveText: '8888.8 KB/s',
            style: AppTypography.tabularNums.copyWith(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// Строка метрик активной сессии: отдача слева, время по центру, загрузка справа.
class _ActiveMetricsRow extends StatelessWidget {
  const _ActiveMetricsRow({
    required this.uploadSpeed,
    required this.downloadSpeed,
    required this.timeValue,
    required this.trafficText,
    required this.showsTemplates,
  });

  final String uploadSpeed;
  final String downloadSpeed;
  final String timeValue;
  final String trafficText;
  final bool showsTemplates;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        14,
        8,
        showsTemplates ? 12 + HomeHeaderGeometry.expandedTemplateInner : 12,
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatColumn(
                icon: Icons.north_rounded,
                label: l10n.telemetryUpload,
                value: uploadSpeed,
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              indent: 6,
              endIndent: 6,
              color: colorScheme.onSurface.withValues(alpha: 0.10),
            ),
            Expanded(
              child: _TimerColumn(
                value: timeValue,
                traffic: trafficText,
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              indent: 6,
              endIndent: 6,
              color: colorScheme.onSurface.withValues(alpha: 0.10),
            ),
            Expanded(
              child: _StatColumn(
                icon: Icons.south_rounded,
                label: l10n.telemetryDownload,
                value: downloadSpeed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Тихий индикатор переключения сервера без лишнего текста и кнопки «Отмена».
class _SwitchingProgressBody extends StatelessWidget {
  const _SwitchingProgressBody({
    required this.topPad,
    required this.extraBottom,
  });

  final double topPad;
  final double extraBottom;

  @override
  Widget build(BuildContext context) {
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    return ExcludeSemantics(
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, topPad, 24, 12 + extraBottom),
          child: SizedBox(
            width: 112,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: brand,
                backgroundColor: brand.withValues(alpha: 0.16),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Спокойная подсказка состояния выключенной карточки с отступом под бейдж.
class _IdleHintBody extends StatelessWidget {
  const _IdleHintBody({
    required this.icon,
    required this.hintText,
    required this.topPad,
    required this.extraBottom,
  });

  final IconData icon;
  final String hintText;
  final double topPad;
  final double extraBottom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, topPad, 16, 12 + extraBottom),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Flexible(
                child: AppAnimatedText(
                  hintText,
                  maxLines: 2,
                  style: AppTypography.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
