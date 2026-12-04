import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;

/// Результат выбора в окошке: обёртка отличает «Авто» (null) от закрытия.
typedef ProtocolChoice = ({ProtocolType? protocol});

/// Показывает компактное окошко выбора канала рядом с бейджем [anchor].
///
/// Окошко «вырастает» из бейджа (масштаб от его угла), открывается вниз или
/// вверх в зависимости от свободного места, а варианты появляются каскадом.
/// Возвращает выбор пользователя или null, если окошко закрыто без выбора.
Future<ProtocolChoice?> showNodeProtocolPopover(
  BuildContext anchor, {
  required String nodeName,
  required List<ProtocolType> protocols,
  required ProtocolType? selected,
  required ProtocolType? actual,
}) {
  final box = anchor.findRenderObject() as RenderBox;
  final origin = box.localToGlobal(Offset.zero);
  return Navigator.of(anchor).push<ProtocolChoice>(
    _PopoverRoute(
      anchorRect: origin & box.size,
      screen: MediaQuery.sizeOf(anchor),
      padding: MediaQuery.paddingOf(anchor),
      label: MaterialLocalizations.of(anchor).modalBarrierDismissLabel,
      nodeName: nodeName,
      protocols: protocols,
      selected: selected,
      actual: actual,
    ),
  );
}

/// Поля и размеры окошка выбора канала.
abstract final class _PopoverMetrics {
  static const double width = 300;
  static const double margin = 12;
  static const double gap = 6;
  static const double radius = 22;
  static const double headerHeight = 52;
  static const double optionHeight = 64;
}

class _PopoverRoute extends PopupRoute<ProtocolChoice> {
  _PopoverRoute({
    required this.anchorRect,
    required this.screen,
    required this.padding,
    required this.label,
    required this.nodeName,
    required this.protocols,
    required this.selected,
    required this.actual,
  }) : openUp = _shouldOpenUp(anchorRect, screen, padding, protocols.length);

  final Rect anchorRect;
  final Size screen;
  final EdgeInsets padding;
  final String label;
  final String nodeName;
  final List<ProtocolType> protocols;
  final ProtocolType? selected;
  final ProtocolType? actual;

  /// Открывать ли окошко вверх (внизу экрана не хватает места).
  final bool openUp;

  static bool _shouldOpenUp(
    Rect anchor,
    Size screen,
    EdgeInsets padding,
    int protocolCount,
  ) {
    final needed = _PopoverMetrics.headerHeight +
        _PopoverMetrics.optionHeight * (protocolCount + 1) +
        _PopoverMetrics.gap;
    final below = screen.height - padding.bottom - anchor.bottom;
    final above = anchor.top - padding.top;
    return below < needed && above > below;
  }

  @override
  Color? get barrierColor => AppColors.black.withOpacity(0.16);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => label;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 260);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 160);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final alignment = openUp ? Alignment.bottomRight : Alignment.topRight;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    return CustomSingleChildLayout(
      delegate: _PopoverLayout(
        anchor: anchorRect,
        padding: padding,
        openUp: openUp,
      ),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) => Opacity(
          opacity: Curves.easeOut.transform(animation.value.clamp(0.0, 1.0)),
          child: Transform.scale(
            scale: lerpDouble(0.6, 1, curved.value)!,
            alignment: alignment,
            child: child,
          ),
        ),
        child: _PopoverBody(
          animation: animation,
          nodeName: nodeName,
          protocols: protocols,
          selected: selected,
          actual: actual,
        ),
      ),
    );
  }
}

/// Ставит окошко под (или над) бейджем, выравнивая правые края.
class _PopoverLayout extends SingleChildLayoutDelegate {
  const _PopoverLayout({
    required this.anchor,
    required this.padding,
    required this.openUp,
  });

  final Rect anchor;
  final EdgeInsets padding;
  final bool openUp;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = (constraints.maxWidth - _PopoverMetrics.margin * 2)
        .clamp(0.0, _PopoverMetrics.width);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: constraints.maxHeight - padding.vertical,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = (anchor.right - childSize.width).clamp(
      _PopoverMetrics.margin,
      size.width - childSize.width - _PopoverMetrics.margin,
    );
    final top = openUp
        ? anchor.top - _PopoverMetrics.gap - childSize.height
        : anchor.bottom + _PopoverMetrics.gap;
    return Offset(
      left,
      top.clamp(
        padding.top,
        size.height - padding.bottom - childSize.height,
      ),
    );
  }

  @override
  bool shouldRelayout(_PopoverLayout old) =>
      anchor != old.anchor || openUp != old.openUp || padding != old.padding;
}

/// Матовая карточка с заголовком и вариантами канала.
class _PopoverBody extends StatelessWidget {
  const _PopoverBody({
    required this.animation,
    required this.nodeName,
    required this.protocols,
    required this.selected,
    required this.actual,
  });

  final Animation<double> animation;
  final String nodeName;
  final List<ProtocolType> protocols;
  final ProtocolType? selected;
  final ProtocolType? actual;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shape = BorderRadius.circular(_PopoverMetrics.radius);
    final options = <_OptionData>[
      _OptionData(
        protocol: null,
        icon: Icons.auto_awesome_rounded,
        title: l10n.protocolAuto,
        hint: l10n.protocolAutoHint,
        checked: selected == null,
        current: actual == null,
      ),
      for (final protocol in protocols)
        _OptionData(
          protocol: protocol,
          icon: protocol.isUdp ? Icons.bolt_rounded : Icons.shield_rounded,
          title: protocol.displayName,
          hint: protocol.isUdp ? l10n.protocolUdpHint : l10n.protocolTcpHint,
          checked: selected == protocol,
          current: actual == protocol,
        ),
    ];
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: l10n.protocolSelectorLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withOpacity(0.28),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface.withOpacity(0.92),
                borderRadius: shape,
                border: Border.all(
                  color: scheme.onSurface.withOpacity(0.08),
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.protocolSelectorLabel,
                              style: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              nodeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < options.length; i++)
                        _Cascade(
                          animation: animation,
                          index: i,
                          child: _Option(data: options[i]),
                        ),
                    ],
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

/// Каскадное появление: каждый следующий вариант чуть позже и выше.
class _Cascade extends StatelessWidget {
  const _Cascade({
    required this.animation,
    required this.index,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final begin = (0.18 + index * 0.12).clamp(0.0, 0.8);
    final progress = CurvedAnimation(
      parent: animation,
      curve: Interval(
        begin,
        (begin + 0.45).clamp(0.0, 1.0),
        curve: Curves.easeOut,
      ),
    );
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, (1 - progress.value) * 10),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _OptionData {
  const _OptionData({
    required this.protocol,
    required this.icon,
    required this.title,
    required this.hint,
    required this.checked,
    required this.current,
  });

  final ProtocolType? protocol;
  final IconData icon;
  final String title;
  final String hint;
  final bool checked;
  final bool current;
}

class _Option extends StatelessWidget {
  const _Option({required this.data});

  final _OptionData data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final checked = data.checked;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: checked,
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Material(
          color: checked ? brand.withOpacity(0.13) : AppColors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.pop<ProtocolChoice>(
              context,
              (protocol: data.protocol),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: _PopoverMetrics.optionHeight - 4,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: checked
                            ? brand.withOpacity(0.18)
                            : scheme.onSurface.withOpacity(0.06),
                      ),
                      child: Icon(
                        data.icon,
                        size: 20,
                        color: checked ? brand : scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  data.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLarge.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (data.current) ...[
                                const SizedBox(width: 8),
                                Text(
                                  l10n.protocolMenuCurrent,
                                  style: AppTypography.caption.copyWith(
                                    color: brand,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 1),
                          Text(
                            data.hint,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      checked
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 22,
                      color: checked
                          ? brand
                          : scheme.onSurfaceVariant.withOpacity(0.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
