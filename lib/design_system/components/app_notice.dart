import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../typography/app_typography.dart';

part 'app_notice_header_slot.dart';

/// Тон короткого внутриэкранного уведомления.
enum AppNoticeTone {
  /// Действие выполнено.
  success,

  /// Спокойное пояснение.
  info,

  /// Действие выполнено не полностью.
  warning,

  /// Действие не выполнено.
  error,
}

/// Содержимое короткого уведомления.
@immutable
class AppNoticeData {
  /// Создаёт уведомление.
  const AppNoticeData({
    required this.message,
    this.detail,
    this.tone = AppNoticeTone.success,
    this.icon,
  });

  /// Короткая суть в одну строку.
  final String message;

  /// Необязательное пояснение следующим абзацем.
  final String? detail;

  /// Тон иконки.
  final AppNoticeTone tone;

  /// Своя иконка; null — иконка по тону.
  final IconData? icon;

  /// Можно ли показывать уведомление компактной пилюлей внутри верхней шапки.
  bool get canFitInHeader => detail == null;

  /// Тот же текст и тон: повтор не должен перезапускать появление.
  bool sameContent(AppNoticeData other) =>
      message == other.message &&
      detail == other.detail &&
      tone == other.tone &&
      icon == other.icon;
}

class _AppNoticeScope extends InheritedWidget {
  const _AppNoticeScope({
    required this.host,
    required super.child,
  });

  final _AppNoticeHostState host;

  @override
  bool updateShouldNotify(_AppNoticeScope oldWidget) => oldWidget.host != host;
}

/// Хост микроуведомлений: один раз оборачивает навигатор приложения.
///
/// Короткие уведомления без пояснения показываются прямо в левой части шапки
/// главного экрана через [AppNoticeHeaderSlot], если текст целиком помещается
/// в одну строку. Длинные сообщения, сообщения с пояснением и уведомления на
/// вложенных экранах отображаются той же капсулой снизу над системной полосой
/// жестов и клавиатурой, чтобы не перекрывать заголовок и верхние карточки.
/// Уведомления не перехватывают нажатия и не забирают фокус.
class AppNoticeHost extends StatefulWidget {
  /// Создаёт хост вокруг [child].
  const AppNoticeHost({super.key, required this.child});

  /// Содержимое приложения.
  final Widget child;

  /// Показывает короткое уведомление ближайшего [AppNoticeHost].
  ///
  /// Возвращает `true`, если хост найден и принял уведомление, иначе `false`.
  static bool show(BuildContext context, AppNoticeData notice) {
    if (!context.mounted) return false;
    final host = context.findAncestorStateOfType<_AppNoticeHostState>();
    if (host == null) return false;
    host._show(notice);
    return true;
  }

  /// Показывает уведомление через корневой активный [AppNoticeHost] без
  /// привязки к локальному [BuildContext].
  static bool showGlobal(AppNoticeData notice) {
    for (final host in _AppNoticeHostState._instances) {
      if (host.mounted) {
        host._show(notice);
        return true;
      }
    }
    return false;
  }

  @override
  State<AppNoticeHost> createState() => _AppNoticeHostState();
}

class _AppNoticeHostState extends State<AppNoticeHost> {
  static final List<_AppNoticeHostState> _instances = [];

  final ValueNotifier<({AppNoticeData? notice, bool inHeader})> _state =
      ValueNotifier((notice: null, inHeader: false));
  final List<_AppNoticeHeaderSlotState> _headerSlots = [];
  Timer? _hideTimer;
  bool _placementSyncScheduled = false;

  @override
  void initState() {
    super.initState();
    _instances.add(this);
  }

  _AppNoticeHeaderSlotState? get _activeHeaderSlot {
    for (var i = _headerSlots.length - 1; i >= 0; i--) {
      final slot = _headerSlots[i];
      if (slot.isRouteActive) return slot;
    }
    return null;
  }

  void _registerSlot(_AppNoticeHeaderSlotState slot) {
    if (!_headerSlots.contains(slot)) {
      _headerSlots.add(slot);
    }
    _schedulePlacementSync();
  }

  void _unregisterSlot(_AppNoticeHeaderSlotState slot) {
    _headerSlots.remove(slot);
    _schedulePlacementSync();
  }

  void _schedulePlacementSync() {
    if (_placementSyncScheduled || !mounted) return;
    _placementSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _placementSyncScheduled = false;
      if (!mounted) return;
      final current = _state.value;
      final notice = current.notice;
      if (notice == null) return;
      final nextInHeader = _activeHeaderSlot?.canFit(notice) ?? false;
      if (nextInHeader != current.inHeader) {
        _state.value = (notice: notice, inHeader: nextInHeader);
      }
    });
  }

  void _show(AppNoticeData notice) {
    if (!mounted) return;
    final current = _state.value;
    final nextInHeader = _activeHeaderSlot?.canFit(notice) ?? false;
    final same = current.notice != null &&
        current.notice!.sameContent(notice) &&
        current.inHeader == nextInHeader;
    if (!same) {
      _state.value = (notice: notice, inHeader: nextInHeader);
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(AppMotion.noticeLifetime, () {
      if (!mounted) return;
      _state.value = (notice: null, inHeader: false);
    });
  }

  @override
  void dispose() {
    _instances.remove(this);
    _hideTimer?.cancel();
    _headerSlots.clear();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(context, AppMotion.standard);
    return _AppNoticeScope(
      host: this,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                // Поднимаем капсулу над открытой клавиатурой и отступаем от
                // нижнего края (полосы жестов), не перекрывая верх экрана.
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  16 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: IgnorePointer(
                      child: ValueListenableBuilder<
                          ({AppNoticeData? notice, bool inHeader})>(
                        valueListenable: _state,
                        builder: (context, value, _) {
                          final overlayNotice =
                              value.inHeader ? null : value.notice;
                          return AnimatedSwitcher(
                            duration: duration,
                            switchInCurve: AppMotion.enterCurve,
                            switchOutCurve: AppMotion.exitCurve,
                            // Убираем прежний элемент сразу, чтобы при переносе
                            // между шапкой и оверлеем не было двойного показа.
                            layoutBuilder: (currentChild, _) =>
                                currentChild ?? const SizedBox.shrink(),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.18),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                            child: overlayNotice == null
                                ? const SizedBox.shrink(
                                    key: ValueKey('notice-empty'),
                                  )
                                : _NoticeCard(
                                    key: ValueKey(
                                      '${overlayNotice.tone.name}|'
                                      '${overlayNotice.message}|'
                                      '${overlayNotice.detail ?? ''}|'
                                      '${overlayNotice.icon?.fontFamily}|'
                                      '${overlayNotice.icon?.codePoint}',
                                    ),
                                    notice: overlayNotice,
                                  ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
