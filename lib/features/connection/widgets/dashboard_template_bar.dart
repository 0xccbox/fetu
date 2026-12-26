import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/protection_template.dart';

part 'dashboard_template_bar_parts.dart';
part 'protection_template_swipe_scope.dart';

/// Единая полоса из трёх шаблонов на нижней грани дашборда с укрупнённым
/// центром «Максимум», повторяющим верхнюю капсулу «Защищено».
///
/// Боковые пункты («Местные напрямую» и «Мой список») объединены в более
/// компактную сплошную капсулу (26 dp), а центральный «Максимум» (34 dp)
/// аккуратно выступает выше и ниже них строго по оси под «Защищено» и таймером.
/// Вся конструкция имеет единую вырезку цвета фона — рамка карточки нигде
/// не проглядывает. Высота текста ограничена внутри каждой капсулы, чтобы
/// буквы никогда не обрезались при крупном шрифте.
class DashboardTemplateBar extends StatefulWidget {
  /// Создаёт полосу шаблонов.
  const DashboardTemplateBar({
    super.key,
    required this.activeTemplate,
    required this.tunnelActive,
    required this.onSelect,
  });

  /// Активный шаблон (null — ручной режим «Всё через VPN» без полной защиты).
  final ProtectionTemplate? activeTemplate;

  /// Подключён ли сейчас VPN: при выключенном активная плашка спокойная,
  /// при включённом «Максимум» получает мягкий оттенок бренда.
  final bool tunnelActive;

  /// Вызывается при нажатии, перетаскивании или Enter/OK с клавиатуры и ТВ.
  final ValueChanged<ProtectionTemplate> onSelect;

  /// Высота более компактных боковых крыльев.
  static const double wingHeight = 26;

  /// Высота центральной капсулы «Максимум» (визуальная пара к «Защищено»).
  static const double centerHeight = 34;

  /// Максимальная визуальная высота полосы (без запаса зоны нажатия).
  static const double pillHeight = centerHeight;

  /// Минимальная высота зоны нажатия по правилам доступности.
  static const double touchHeight = 48;

  /// Возвращает соседний шаблон для горизонтального свайпа или стрелки.
  ///
  /// В LTR жест вправо двигает выбор к следующему шаблону, в RTL — наоборот,
  /// чтобы выбор всегда следовал за пальцем.
  static ProtectionTemplate? nextForHorizontalDelta(
    BuildContext context, {
    required ProtectionTemplate? current,
    required double delta,
  }) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final logicalDelta = (delta > 0 ? 1 : -1) * (rtl ? -1 : 1);
    final next = current == null
        ? (logicalDelta < 0
            ? ProtectionTemplate.smart
            : ProtectionTemplate.selective)
        : current.shiftBy(logicalDelta);
    return next == current ? null : next;
  }

  @override
  State<DashboardTemplateBar> createState() => _DashboardTemplateBarState();
}

class _DashboardTemplateBarState extends State<DashboardTemplateBar> {
  static const double _cutoutInset = 2;
  static const double _wingThumbInset = 2;
  static const double _centerOverlap = 6;
  static const double _maxBarWidth = 380;
  static const double _dragDistanceThreshold = 24;
  static const double _flickVelocityThreshold = 120;

  bool _dragging = false;
  double? _dragStartX;
  double _dragDx = 0;
  double? _dragSlot;
  int? _lastHapticIndex;
  double _currentSlotWidth = 1;

  int? get _activeIndex => widget.activeTemplate?.index;

  void _onDragStart(DragStartDetails details) {
    _dragStartX = details.localPosition.dx;
    _dragDx = 0;
    final startIdx = _activeIndex;
    _lastHapticIndex = startIdx;
    setState(() {
      _dragging = true;
      _dragSlot = startIdx?.toDouble();
    });
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    final startX = _dragStartX;
    _dragDx = startX == null
        ? _dragDx + details.delta.dx
        : details.localPosition.dx - startX;
    final startIdx = _activeIndex;
    if (startIdx == null) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final slotDelta = (_dragDx / _currentSlotWidth) * (rtl ? -1 : 1);
    final nextSlot = (startIdx + slotDelta).clamp(0.0, 2.0);
    final rounded = nextSlot.round();
    if (rounded != _lastHapticIndex) {
      _lastHapticIndex = rounded;
      HapticFeedback.selectionClick();
    }
    setState(() => _dragSlot = nextSlot);
  }

  void _onDragEnd(DragEndDetails details) {
    final dx = _dragDx;
    final slot = _dragSlot;
    final startIdx = _activeIndex;
    final velocity = details.primaryVelocity ?? 0;
    _resetDrag();

    final rtl = Directionality.of(context) == TextDirection.rtl;
    const values = ProtectionTemplate.values;
    ProtectionTemplate? target;

    if (startIdx == null) {
      final signal = velocity.abs() >= _flickVelocityThreshold
          ? velocity
          : dx.abs() >= _dragDistanceThreshold
              ? dx
              : null;
      if (signal == null) return;
      target = DashboardTemplateBar.nextForHorizontalDelta(
        context,
        current: null,
        delta: signal,
      );
    } else if (velocity.abs() >= _flickVelocityThreshold) {
      final logicalStep = (velocity > 0 ? 1 : -1) * (rtl ? -1 : 1);
      final moved = slot?.round();
      final candidate = (moved != null && moved != startIdx)
          ? moved
          : (startIdx + logicalStep).clamp(0, values.length - 1);
      target = values[candidate];
    } else if (slot != null && slot.round() != startIdx) {
      target = values[slot.round().clamp(0, values.length - 1)];
    } else if (dx.abs() >= _dragDistanceThreshold) {
      final logicalStep = (dx > 0 ? 1 : -1) * (rtl ? -1 : 1);
      target = values[(startIdx + logicalStep).clamp(0, values.length - 1)];
    }

    if (target == null || target == widget.activeTemplate) return;
    HapticFeedback.selectionClick();
    widget.onSelect(target);
  }

  void _resetDrag() {
    _dragStartX = null;
    _dragDx = 0;
    _lastHapticIndex = null;
    if (_dragging || _dragSlot != null) {
      setState(() {
        _dragging = false;
        _dragSlot = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    final brand = AppColors.brandFor(brightness);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final double? displayedSlot =
        _dragging && _dragSlot != null ? _dragSlot : _activeIndex?.toDouble();
    final visualIndex = displayedSlot?.round();
    final isMaxSelected = visualIndex == ProtectionTemplate.maximum.index;
    final tintMax = widget.tunnelActive && isMaxSelected;

    // Боковая оболочка повторяет спокойный тон «Сайт / Бот / Поддержка».
    final wingTrackFill = Color.alphaBlend(
      scheme.onSurface.withValues(alpha: isDark ? 0.065 : 0.05),
      bg,
    );
    final wingTrackBorder =
        scheme.onSurface.withValues(alpha: isDark ? 0.11 : 0.085);

    // Непрозрачные цвета активной плашки: ничего не просвечивает сквозь текст.
    final activeNeutralFill = isDark
        ? Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.16), bg)
        : scheme.surface;
    final activeNeutralBorder =
        scheme.onSurface.withValues(alpha: isDark ? 0.22 : 0.14);
    final activeShadow = isDark
        ? null
        : [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.08),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ];

    final centerFill = tintMax
        ? Color.alphaBlend(
            brand.withValues(alpha: isDark ? 0.28 : 0.16),
            isDark ? bg : scheme.surface,
          )
        : isMaxSelected
            ? activeNeutralFill
            : Color.alphaBlend(
                scheme.onSurface.withValues(alpha: isDark ? 0.085 : 0.06),
                bg,
              );
    final centerBorder = tintMax
        ? brand.withValues(alpha: isDark ? 0.62 : 0.50)
        : isMaxSelected
            ? activeNeutralBorder
            : scheme.onSurface.withValues(alpha: isDark ? 0.13 : 0.10);

    final fast = AppMotion.resolve(context, AppMotion.fast);

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Semantics(
        container: true,
        label: l10n.templateGroupSemantics,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final barWidth =
                constraints.maxWidth.clamp(0.0, _maxBarWidth).toDouble();
            final trackWidth = (barWidth - _cutoutInset * 2)
                .clamp(0.0, double.infinity)
                .toDouble();
            final slotWidth = trackWidth / ProtectionTemplate.values.length;
            _currentSlotWidth = slotWidth > 0 ? slotWidth : 1;
            final centerVisualWidth =
                (slotWidth + _centerOverlap * 2).clamp(0.0, trackWidth);

            final leftVisualIndex = rtl ? 2 : 0;
            final rightVisualIndex = rtl ? 0 : 2;
            final leftWingActive = visualIndex == leftVisualIndex;
            final rightWingActive = visualIndex == rightVisualIndex;

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth,
                minHeight: DashboardTemplateBar.touchHeight,
              ),
              child: Center(
                child: SizedBox(
                  width: barWidth,
                  height: DashboardTemplateBar.touchHeight,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onHorizontalDragStart: _onDragStart,
                    onHorizontalDragUpdate: _onDragUpdate,
                    onHorizontalDragEnd: _onDragEnd,
                    onHorizontalDragCancel: _resetDrag,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Единая вырезка цвета фона вокруг крыльев.
                        Container(
                          width: barWidth,
                          height: DashboardTemplateBar.wingHeight + 4,
                          decoration: ShapeDecoration(
                            color: bg,
                            shape: const StadiumBorder(),
                          ),
                        ),
                        // Вырезка цвета фона вокруг более крупного центра.
                        Container(
                          width: centerVisualWidth + 4,
                          height: DashboardTemplateBar.centerHeight + 4,
                          decoration: ShapeDecoration(
                            color: bg,
                            shape: const StadiumBorder(),
                          ),
                        ),
                        // Сплошное компактное тело боковых крыльев.
                        Container(
                          key: const Key('template_bar_wing_track'),
                          width: trackWidth,
                          height: DashboardTemplateBar.wingHeight,
                          decoration: ShapeDecoration(
                            color: wingTrackFill,
                            shape: StadiumBorder(
                              side: BorderSide(
                                color: wingTrackBorder,
                                width: 0.8,
                              ),
                            ),
                          ),
                          child: Stack(
                            children: [
                              _SideHighlight(
                                isLeft: true,
                                width: slotWidth - _wingThumbInset,
                                active: leftWingActive,
                                fill: activeNeutralFill,
                                border: activeNeutralBorder,
                                shadows: activeShadow,
                                duration: fast,
                              ),
                              _SideHighlight(
                                isLeft: false,
                                width: slotWidth - _wingThumbInset,
                                active: rightWingActive,
                                fill: activeNeutralFill,
                                border: activeNeutralBorder,
                                shadows: activeShadow,
                                duration: fast,
                              ),
                            ],
                          ),
                        ),
                        // Укрупнённый центр «Максимум» — пара к верхнему «Защищено».
                        AnimatedScale(
                          scale: _dragging && isMaxSelected ? 1.03 : 1.0,
                          duration: fast,
                          curve: AppMotion.emphasizedCurve,
                          child: AnimatedContainer(
                            key: const Key('template_bar_center_capsule'),
                            duration: fast,
                            curve: AppMotion.standardCurve,
                            width: centerVisualWidth,
                            height: DashboardTemplateBar.centerHeight,
                            decoration: ShapeDecoration(
                              color: centerFill,
                              shadows: isMaxSelected ? activeShadow : null,
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: centerBorder,
                                  width: isMaxSelected ? 1.0 : 0.85,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Тексты и зоны нажатия 48 dp точно над своими слотами.
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _cutoutInset,
                          ),
                          child: Row(
                            children: [
                              for (final template in ProtectionTemplate.values)
                                Expanded(
                                  child: _SegmentLabel(
                                    template: template,
                                    selected: visualIndex == template.index,
                                    isCenter:
                                        template == ProtectionTemplate.maximum,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onSelect(template);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
