import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Пустое состояние списка серверов: приветственная карточка с призывом
/// к действию и «призрачные» строки-заглушки под ней.
///
/// Нужна, чтобы до первого импорта экран выглядел так же цельно, как со
/// списком серверов: те же радиусы, тот же ритм строк, тот же акцент бренда.
/// Строки-заглушки декоративны — они скрыты от доступности и не нажимаются.
class ServersEmptyState extends StatelessWidget {
  /// Создаёт пустое состояние с кнопкой действия или встроенной формой ввода.
  const ServersEmptyState({
    super.key,
    required this.icon,
    this.hero,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.actionIcon = Icons.add_link_rounded,
    this.secondaryLabel,
    this.onSecondary,
    this.inlineForm,
    this.autofocusAction = false,
  });

  /// Крупная иконка в верхней части карточки.
  final IconData icon;

  /// Произвольный брендовый знак вместо [icon].
  final Widget? hero;

  /// Заголовок карточки.
  final String title;

  /// Пояснение под заголовком.
  final String subtitle;

  /// Подпись главной кнопки (если не задана [inlineForm]).
  final String? actionLabel;

  /// Действие кнопки и карточки целиком; null — кнопка неактивна.
  final VoidCallback? onAction;

  /// Иконка главной кнопки.
  final IconData actionIcon;

  /// Подпись вторичного действия (например, сброса хранилища).
  final String? secondaryLabel;

  /// Вторичное действие; показывается только вместе с [secondaryLabel].
  final VoidCallback? onSecondary;

  /// Встроенная форма ввода ссылки вместо кнопки открытия шторки.
  final Widget? inlineForm;

  /// Запрашивать ли фокус на кнопке действия при показе.
  final bool autofocusAction;

  /// Варианты призрачных строк: верхняя слегка подсвечена как готовый сервер,
  /// следующие плавно растворяются вниз.
  static const _ghostSpecs = [
    _GhostRowSpec(
      opacity: 0.96,
      nameWidth: 118,
      subWidth: 64,
      trailingWidth: 54,
      highlighted: true,
      hasDivider: false,
    ),
    _GhostRowSpec(
      opacity: 0.78,
      nameWidth: 96,
      subWidth: 52,
      trailingWidth: 46,
    ),
    _GhostRowSpec(
      opacity: 0.48,
      nameWidth: 132,
      subWidth: 72,
      trailingWidth: 46,
      hasDivider: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final radius = BorderRadius.circular(24);

    return _EntranceFade(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            child: Material(
              color: AppColors.transparent,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: brand.withValues(alpha: 0.22)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      brand.withValues(alpha: 0.14),
                      brand.withValues(alpha: 0.04),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                  child: Column(
                    children: [
                      hero ?? _HeroIcon(icon: icon, color: brand),
                      const SizedBox(height: 14),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: AppTypography.h4.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (inlineForm != null)
                        inlineForm!
                      else if (actionLabel != null)
                        SizedBox(
                          width: double.infinity,
                          child: AppPressScale(
                            enabled: onAction != null,
                            scale: 0.98,
                            child: FilledButton.icon(
                              autofocus: autofocusAction,
                              onPressed: onAction == null
                                  ? null
                                  : () {
                                      HapticFeedback.lightImpact();
                                      onAction!();
                                    },
                              icon: Icon(actionIcon, size: 20),
                              label: Text(actionLabel!),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ),
                      if (secondaryLabel != null && onSecondary != null) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton.icon(
                            onPressed: onSecondary,
                            icon: const Icon(
                              Icons.cleaning_services_outlined,
                              size: 18,
                            ),
                            label: Text(secondaryLabel!),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: IgnorePointer(
              child: Column(
                children: [
                  for (final spec in _ghostSpecs) _GhostRow(spec: spec),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Плавное появление: прозрачность и лёгкий сдвиг вверх при первом показе.
class _EntranceFade extends StatelessWidget {
  const _EntranceFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.slow,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Круглая иконка с мягким двойным ореолом; свечение «дышит».
///
/// Анимация выключается, если в системе отключены анимации.
class _HeroIcon extends StatefulWidget {
  const _HeroIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  State<_HeroIcon> createState() => _HeroIconState();
}

class _HeroIconState extends State<_HeroIcon>
    with SingleTickerProviderStateMixin {
  /// Сколько раз свечение «вдыхает» после появления карточки.
  static const _breathCycles = 3;

  bool _started = false;
  bool _stopped = false;

  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate && !_started) {
      _started = true;
      // Конечное число вдохов: бесконечная анимация тратит батарею
      // и мешает pumpAndSettle в тестах. `repeat(count:)` недоступен в
      // текущей версии Flutter — цикл управляется явным await-циклом.
      unawaited(_breathe());
    } else if (!animate && _breath.isAnimating) {
      _stopped = true;
      _breath
        ..stop()
        ..value = 0;
    }
  }

  /// Полные вдохи-выдохи свечения, не больше [_breathCycles].
  Future<void> _breathe() async {
    for (var cycle = 0; cycle < _breathCycles; cycle++) {
      if (!mounted || _stopped) return;
      await _breath.forward();
      if (!mounted || _stopped) return;
      await _breath.reverse();
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _breath,
        builder: (context, _) => DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.06 + 0.04 * _breath.value),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.16),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.18 + 0.16 * _breath.value),
                    blurRadius: 20 + 8 * _breath.value,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: SizedBox.square(
                dimension: 56,
                child: Icon(widget.icon, size: 28, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Параметры одной декоративной строки-заглушки сервера.
class _GhostRowSpec {
  const _GhostRowSpec({
    required this.opacity,
    required this.nameWidth,
    required this.subWidth,
    required this.trailingWidth,
    this.highlighted = false,
    this.hasDivider = true,
  });

  final double opacity;
  final double nameWidth;
  final double subWidth;
  final double trailingWidth;
  final bool highlighted;
  final bool hasDivider;
}

/// Декоративная строка-заглушка в форме строки сервера.
class _GhostRow extends StatelessWidget {
  const _GhostRow({required this.spec});

  final _GhostRowSpec spec;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final brand = AppColors.brandFor(theme.brightness);
    final highlighted = spec.highlighted;

    Widget bar(double width, double height, Color color) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        );

    final rowFill = highlighted
        ? brand.withValues(alpha: isDark ? 0.14 : 0.10)
        : AppColors.transparent;
    final rowBorder = highlighted
        ? Border.all(color: brand.withValues(alpha: isDark ? 0.34 : 0.28))
        : null;
    final badgeFill = highlighted
        ? brand.withValues(alpha: isDark ? 0.22 : 0.16)
        : onSurface.withValues(alpha: isDark ? 0.12 : 0.08);
    final badgeBorder = highlighted
        ? brand.withValues(alpha: isDark ? 0.42 : 0.32)
        : onSurface.withValues(alpha: isDark ? 0.18 : 0.14);
    final iconColor =
        highlighted ? brand : onSurface.withValues(alpha: isDark ? 0.56 : 0.46);
    final nameColor = onSurface.withValues(
      alpha: highlighted ? (isDark ? 0.32 : 0.24) : (isDark ? 0.26 : 0.20),
    );
    final subColor = highlighted
        ? brand.withValues(alpha: isDark ? 0.65 : 0.55)
        : onSurface.withValues(alpha: isDark ? 0.16 : 0.13);
    final pillFill = highlighted
        ? brand.withValues(alpha: isDark ? 0.20 : 0.14)
        : onSurface.withValues(alpha: isDark ? 0.11 : 0.08);
    final signalColor =
        highlighted ? brand : brand.withValues(alpha: isDark ? 0.62 : 0.52);

    return Opacity(
      opacity: spec.opacity,
      child: Column(
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            decoration: BoxDecoration(
              color: rowFill,
              borderRadius: BorderRadius.circular(14),
              border: rowBorder,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: badgeFill,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: badgeBorder),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.public_rounded,
                      size: 19,
                      color: iconColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      bar(spec.nameWidth, 11, nameColor),
                      const SizedBox(height: 6),
                      bar(spec.subWidth, 7.5, subColor),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: spec.trailingWidth,
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    color: pillFill,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.signal_cellular_alt_rounded,
                        size: 13,
                        color: signalColor,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: bar(
                          16,
                          6,
                          highlighted
                              ? brand.withValues(alpha: isDark ? 0.55 : 0.45)
                              : onSurface.withValues(
                                  alpha: isDark ? 0.18 : 0.14,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (spec.hasDivider)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 58, end: 10),
              child: Divider(
                height: 1,
                thickness: 1,
                color: onSurface.withValues(alpha: isDark ? 0.14 : 0.11),
              ),
            )
          else if (highlighted)
            const SizedBox(height: 4),
        ],
      ),
    );
  }
}
