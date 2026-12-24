import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../typography/app_typography.dart';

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

  /// Тот же текст и тон: повтор не должен перезапускать появление.
  bool sameContent(AppNoticeData other) =>
      message == other.message &&
      detail == other.detail &&
      tone == other.tone &&
      icon == other.icon;
}

/// Хост микроуведомлений: один раз оборачивает навигатор приложения.
///
/// Показывает одну лёгкую нижнюю капсулу поверх содержимого, не перехватывая
/// нажатия и не забирая фокус. Новое уведомление заменяет предыдущее, повтор
/// того же текста только продлевает показ. Без [AppNoticeHost] вызов
/// [show] ничего не делает — изолированные виджет-тесты не ломаются.
class AppNoticeHost extends StatefulWidget {
  /// Создаёт хост вокруг [child].
  const AppNoticeHost({super.key, required this.child});

  /// Содержимое приложения.
  final Widget child;

  /// Показывает короткое уведомление ближайшего [AppNoticeHost].
  static void show(BuildContext context, AppNoticeData notice) {
    if (!context.mounted) return;
    context.findAncestorStateOfType<_AppNoticeHostState>()?._show(notice);
  }

  @override
  State<AppNoticeHost> createState() => _AppNoticeHostState();
}

class _AppNoticeHostState extends State<AppNoticeHost> {
  AppNoticeData? _notice;
  Timer? _hideTimer;

  void _show(AppNoticeData notice) {
    final current = _notice;
    if (current == null || !current.sameContent(notice)) {
      setState(() => _notice = notice);
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(AppMotion.noticeLifetime, () {
      if (!mounted) return;
      setState(() => _notice = null);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notice = _notice;
    final duration = AppMotion.resolve(context, AppMotion.standard);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: 0,
          right: 0,
          bottom: keyboardInset,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: IgnorePointer(
                  child: AnimatedSwitcher(
                    duration: duration,
                    switchInCurve: AppMotion.enterCurve,
                    switchOutCurve: AppMotion.exitCurve,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.18),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: notice == null
                        ? const SizedBox.shrink(key: ValueKey('notice-empty'))
                        : _NoticeCard(
                            key: ValueKey(
                              '${notice.tone.name}|${notice.message}|'
                              '${notice.detail ?? ''}|${notice.icon?.codePoint}',
                            ),
                            notice: notice,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.notice});

  final AppNoticeData notice;

  static IconData _iconFor(AppNoticeTone tone) => switch (tone) {
        AppNoticeTone.success => Icons.check_rounded,
        AppNoticeTone.info => Icons.info_outline_rounded,
        AppNoticeTone.warning => Icons.warning_amber_rounded,
        AppNoticeTone.error => Icons.error_outline_rounded,
      };

  static Color _colorFor(BuildContext context, AppNoticeTone tone) {
    final brightness = Theme.of(context).brightness;
    return switch (tone) {
      AppNoticeTone.success => AppColors.brandFor(brightness),
      AppNoticeTone.info => AppColors.infoFor(brightness),
      AppNoticeTone.warning => AppColors.warningFor(brightness),
      AppNoticeTone.error => AppColors.errorFor(brightness),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = _colorFor(context, notice.tone);
    final label = notice.detail == null
        ? notice.message
        : '${notice.message}. ${notice.detail}';
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 16, 10),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border.withValues(alpha: 0.8)),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowSoft,
                blurRadius: 20,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  notice.icon ?? _iconFor(notice.tone),
                  size: 16,
                  color: color,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.message,
                      style: AppTypography.labelMedium.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    if (notice.detail != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        notice.detail!,
                        style: AppTypography.bodySmall.copyWith(
                          color: palette.textSecondary,
                          height: 1.3,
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
    );
  }
}
