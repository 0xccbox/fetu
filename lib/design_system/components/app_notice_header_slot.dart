part of 'app_notice.dart';

/// Левый слот верхней шапки для коротких микроуведомлений.
///
/// Без активного уведомления (или когда сообщение не влезает / открыт другой
/// экран) возвращает пустой виджет без текста, не меняя высоту и вид шапки.
class AppNoticeHeaderSlot extends StatefulWidget {
  /// Создаёт слот микроуведомлений в шапке.
  const AppNoticeHeaderSlot({super.key});

  @override
  State<AppNoticeHeaderSlot> createState() => _AppNoticeHeaderSlotState();
}

class _AppNoticeHeaderSlotState extends State<AppNoticeHeaderSlot> {
  static const double _pillStartPad = 6;
  static const double _pillEndPad = 12;
  static const double _pillVertPad = 5;
  static const double _pillIconBox = 22;
  static const double _pillGap = 7;
  static const double _pillBorderAndSafety = 12;
  static const double _maxPillHeight = kToolbarHeight - 4;

  _AppNoticeHostState? _host;
  double _availableWidth = 0;
  bool _isCurrentRoute = true;
  bool _boldText = false;
  TextDirection _direction = TextDirection.ltr;
  Locale? _locale;
  TextScaler _textScaler = TextScaler.noScaling;
  TextHeightBehavior? _heightBehavior;
  TextStyle _baseStyle = const TextStyle();

  bool get isRouteActive => mounted && _isCurrentRoute;

  TextStyle _textStyle(Color color) => AppTypography.labelMedium.copyWith(
        fontSize: 13,
        fontWeight: _boldText ? FontWeight.bold : FontWeight.w600,
        color: color,
        height: 1.2,
      );

  bool canFit(AppNoticeData notice) {
    if (!mounted || !_isCurrentRoute || !notice.canFitInHeader) return false;
    if (_availableWidth <= 0) return false;
    final painter = TextPainter(
      text: TextSpan(
        text: notice.message,
        // Цвет не влияет на геометрию расчёта ширины/высоты строки.
        style: _baseStyle.merge(_textStyle(AppColors.black)),
      ),
      textDirection: _direction,
      locale: _locale,
      textScaler: _textScaler,
      textHeightBehavior: _heightBehavior,
      maxLines: 1,
    )..layout();
    final neededWidth = _pillStartPad +
        _pillIconBox +
        _pillGap +
        painter.width +
        _pillEndPad +
        _pillBorderAndSafety;
    final contentHeight =
        painter.height > _pillIconBox ? painter.height : _pillIconBox;
    final neededHeight = contentHeight + _pillVertPad * 2 + 2;
    painter.dispose();
    return neededWidth <= _availableWidth && neededHeight <= _maxPillHeight;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextHost =
        context.dependOnInheritedWidgetOfExactType<_AppNoticeScope>()?.host;
    if (nextHost != _host) {
      _host?._unregisterSlot(this);
      _host = nextHost;
      _host?._registerSlot(this);
    }
    _isCurrentRoute = ModalRoute.isCurrentOf(context) ?? true;
    _boldText = MediaQuery.boldTextOf(context);
    _direction = Directionality.of(context);
    _locale = Localizations.maybeLocaleOf(context);
    _textScaler = MediaQuery.textScalerOf(context);
    _heightBehavior = DefaultTextHeightBehavior.maybeOf(context);
    _baseStyle = DefaultTextStyle.of(context).style;
    _host?._schedulePlacementSync();
  }

  @override
  void activate() {
    super.activate();
    final nextHost =
        context.dependOnInheritedWidgetOfExactType<_AppNoticeScope>()?.host;
    if (nextHost != _host) {
      _host = nextHost;
      _host?._registerSlot(this);
    }
  }

  @override
  void deactivate() {
    _host?._unregisterSlot(this);
    _host = null;
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final host = _host;
    if (host == null) return const SizedBox.shrink();
    final duration = AppMotion.resolve(context, AppMotion.standard);
    return LayoutBuilder(
      builder: (context, constraints) {
        final nextWidth = constraints.maxWidth;
        if ((nextWidth - _availableWidth).abs() > 0.5) {
          _availableWidth = nextWidth;
          host._schedulePlacementSync();
        }
        return ValueListenableBuilder<({AppNoticeData? notice, bool inHeader})>(
          valueListenable: host._state,
          builder: (context, value, _) {
            final notice = value.inHeader ? value.notice : null;
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: IgnorePointer(
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: AppMotion.enterCurve,
                  switchOutCurve: AppMotion.exitCurve,
                  // Убираем прежний элемент сразу при переносе под шапку,
                  // чтобы не оставались две копии с liveRegion одновременно.
                  layoutBuilder: (currentChild, _) =>
                      currentChild ?? const SizedBox.shrink(),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale:
                          Tween<double>(begin: 0.94, end: 1).animate(animation),
                      child: child,
                    ),
                  ),
                  child: notice == null
                      ? const SizedBox.shrink(
                          key: ValueKey('header-notice-empty'),
                        )
                      : _HeaderNoticePill(
                          key: ValueKey(
                            'hdr|${notice.tone.name}|${notice.message}|'
                            '${notice.icon?.fontFamily}|'
                            '${notice.icon?.codePoint}',
                          ),
                          notice: notice,
                          textStyle: _textStyle(context.palette.textPrimary),
                        ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

IconData _noticeIconFor(AppNoticeTone tone) => switch (tone) {
      AppNoticeTone.success => Icons.check_rounded,
      AppNoticeTone.info => Icons.info_outline_rounded,
      AppNoticeTone.warning => Icons.warning_amber_rounded,
      AppNoticeTone.error => Icons.error_outline_rounded,
    };

Color _noticeColorFor(BuildContext context, AppNoticeTone tone) {
  final brightness = Theme.of(context).brightness;
  return switch (tone) {
    AppNoticeTone.success => AppColors.brandFor(brightness),
    AppNoticeTone.info => AppColors.infoFor(brightness),
    AppNoticeTone.warning => AppColors.warningFor(brightness),
    AppNoticeTone.error => AppColors.errorFor(brightness),
  };
}

class _HeaderNoticePill extends StatelessWidget {
  const _HeaderNoticePill({
    super.key,
    required this.notice,
    required this.textStyle,
  });

  final AppNoticeData notice;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = _noticeColorFor(context, notice.tone);
    return Semantics(
      container: true,
      liveRegion: true,
      label: notice.message,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(
              _AppNoticeHeaderSlotState._pillStartPad,
              _AppNoticeHeaderSlotState._pillVertPad,
              _AppNoticeHeaderSlotState._pillEndPad,
              _AppNoticeHeaderSlotState._pillVertPad,
            ),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: palette.border.withValues(alpha: 0.85)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: _AppNoticeHeaderSlotState._pillIconBox,
                  height: _AppNoticeHeaderSlotState._pillIconBox,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    notice.icon ?? _noticeIconFor(notice.tone),
                    size: 13.5,
                    color: color,
                  ),
                ),
                const SizedBox(width: _AppNoticeHeaderSlotState._pillGap),
                Flexible(
                  child: Text(
                    notice.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textStyle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.notice});

  final AppNoticeData notice;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = _noticeColorFor(context, notice.tone);
    final label = notice.detail == null
        ? notice.message
        : '${notice.message}. ${notice.detail}';
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 14, 8),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: palette.border.withValues(alpha: 0.6),
                width: 0.9,
              ),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadowSoft,
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    notice.icon ?? _noticeIconFor(notice.tone),
                    size: 14,
                    color: color,
                  ),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notice.message,
                        style: AppTypography.labelMedium.copyWith(
                          fontSize: 12.5,
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      if (notice.detail != null) ...[
                        const SizedBox(height: 1),
                        Text(
                          notice.detail!,
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 11.5,
                            color: palette.textSecondary,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
