import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Форматирует время последнего обновления подписки в относительный вид
/// («только что», «5 минут назад», «час назад», «3 часа назад», «вчера»).
///
/// [l10n] — словарь текущей локали.
/// [updatedAt] — момент последнего успешного обновления.
/// [now] — текущее время (для детерминированного тестирования).
/// [compact] — короткий вариант для узких мест и подзаголовков мини-окон
/// («5 мин назад», «3 ч назад», «2 дн назад»).
String formatSubscriptionUpdatedAgo(
  AppLocalizations l10n,
  DateTime updatedAt, {
  DateTime? now,
  bool compact = false,
}) {
  final diff = (now ?? DateTime.now()).difference(updatedAt);
  if (diff.isNegative || diff.inMinutes < 1) {
    return l10n.subUpdatedJustNow;
  }
  final minutes = diff.inMinutes;
  if (minutes < Duration.minutesPerHour) {
    if (compact) return l10n.subUpdatedMinutesAgoShort(minutes);
    return minutes == 1
        ? l10n.subUpdatedOneMinuteAgo
        : l10n.subUpdatedMinutesAgo(minutes);
  }
  final hours = diff.inHours;
  if (hours < Duration.hoursPerDay) {
    if (compact) return l10n.subUpdatedHoursAgoShort(hours);
    return hours == 1
        ? l10n.subUpdatedOneHourAgo
        : l10n.subUpdatedHoursAgo(hours);
  }
  final days = diff.inDays;
  if (days == 1) {
    return l10n.subUpdatedYesterday;
  }
  return compact
      ? l10n.subUpdatedDaysAgoShort(days)
      : l10n.subUpdatedDaysAgo(days);
}

/// Вычисляет задержку до следующей точной границы смены подписи
/// (минута → час → сутки), чтобы текст не обновлялся слишком часто, но и не
/// отставал при переходе минут и часов.
Duration nextSubscriptionAgoTickDelay(DateTime updatedAt, DateTime now) {
  final diff = now.difference(updatedAt);
  const pad = Duration(milliseconds: 50);
  if (diff.isNegative) {
    final untilStart = updatedAt.difference(now) + const Duration(minutes: 1);
    return untilStart > const Duration(hours: 1)
        ? const Duration(hours: 1)
        : untilStart + pad;
  }
  if (diff.inMinutes < Duration.minutesPerHour) {
    final nextBoundary = Duration(minutes: diff.inMinutes + 1) - diff + pad;
    return nextBoundary.isNegative ? const Duration(seconds: 1) : nextBoundary;
  }
  if (diff.inHours < Duration.hoursPerDay) {
    final nextBoundary = Duration(hours: diff.inHours + 1) - diff + pad;
    return nextBoundary.isNegative ? const Duration(minutes: 1) : nextBoundary;
  }
  final nextBoundary = Duration(days: diff.inDays + 1) - diff + pad;
  return nextBoundary.isNegative ? const Duration(hours: 1) : nextBoundary;
}

/// Гранулярная подпись «Обновлено … назад» с точным обновлением по границам
/// минут/часов и пересчётом при возврате приложения из фона.
///
/// Изолирует перерисовку только внутри этой строки текста, не затрагивая
/// родительский список серверов и главный экран.
class SubscriptionLastUpdatedText extends StatefulWidget {
  /// Создаёт виджет относительного времени обновления подписки.
  const SubscriptionLastUpdatedText({
    super.key,
    required this.updatedAt,
    this.clock,
    this.style,
  });

  /// Момент последнего успешного обновления подписки.
  final DateTime updatedAt;

  /// Источник текущего времени (подменяется в тестах).
  final DateTime Function()? clock;

  /// Переопределение стиля текста; по умолчанию — приглушённый `caption`.
  final TextStyle? style;

  @override
  State<SubscriptionLastUpdatedText> createState() =>
      _SubscriptionLastUpdatedTextState();
}

class _SubscriptionLastUpdatedTextState
    extends State<SubscriptionLastUpdatedText> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleNextTick();
  }

  @override
  void didUpdateWidget(SubscriptionLastUpdatedText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.updatedAt != widget.updatedAt ||
        oldWidget.clock != widget.clock) {
      _scheduleNextTick();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      _scheduleNextTick();
    }
  }

  void _scheduleNextTick() {
    _timer?.cancel();
    final now = (widget.clock ?? DateTime.now)();
    final delay = nextSubscriptionAgoTickDelay(widget.updatedAt, now);
    _timer = Timer(delay, () {
      if (!mounted) return;
      setState(() {});
      _scheduleNextTick();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final now = (widget.clock ?? DateTime.now)();
    final label = formatSubscriptionUpdatedAgo(
      l10n,
      widget.updatedAt,
      now: now,
    );
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: widget.style ??
          AppTypography.caption.copyWith(
            color: scheme.onSurfaceVariant,
          ),
    );
  }
}
