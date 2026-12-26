import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'servers_empty_ghost_row.dart';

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
    ServersEmptyGhostRowSpec(
      opacity: 0.96,
      nameWidth: 118,
      subWidth: 64,
      trailingWidth: 54,
      highlighted: true,
      hasDivider: false,
    ),
    ServersEmptyGhostRowSpec(
      opacity: 0.78,
      nameWidth: 96,
      subWidth: 52,
      trailingWidth: 46,
    ),
    ServersEmptyGhostRowSpec(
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
                            child: FocusHighlightBox(
                              borderRadius: BorderRadius.circular(24),
                              borderColor: theme.brightness == Brightness.dark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                              borderWidth: 2.5,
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
                                ).copyWith(
                                  side: const WidgetStatePropertyAll(
                                    BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (secondaryLabel != null && onSecondary != null) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FocusHighlightBox(
                            borderRadius: BorderRadius.circular(24),
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: const StadiumBorder(),
                              ).copyWith(
                                side: const WidgetStatePropertyAll(
                                  BorderSide.none,
                                ),
                              ),
                              onPressed: onSecondary,
                              icon: const Icon(
                                Icons.cleaning_services_outlined,
                                size: 18,
                              ),
                              label: Text(
                                secondaryLabel!,
                                textAlign: TextAlign.center,
                              ),
                            ),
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
                  for (final spec in _ghostSpecs)
                    ServersEmptyGhostRow(spec: spec),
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
