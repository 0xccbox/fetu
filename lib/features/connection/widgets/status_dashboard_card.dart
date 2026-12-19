import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, lerpDouble;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/connection_error.dart';
import '../models/connection_metrics.dart';
import 'connection_status_view.dart';
import 'fix_connection_button.dart';
import 'home_header_geometry.dart';

part 'collapsing_status_card.dart';
part 'status_dashboard_parts.dart';

/// Единый дашборд сессии: аккуратный верхний бейдж-статус и 3 показателя.
///
/// Обрамление карточки подсвечивается при активном VPN и мягко «дышит» пару
/// циклов после успешного подключения (конечная анимация — не тратит батарею).
/// Сверху по центру верхней границы расположен компактный ярлычок статуса
/// («Защищено» / «Защищаем соединение» / «Отключено»). Внутри — отдача слева,
/// время по центру, загрузка справа. Ошибка показывается плавно и сразу
/// предлагает одно понятное действие: «Повторить» или «Понятно».
class StatusDashboardCard extends StatefulWidget {
  /// Создаёт дашборд по снимку состояния.
  const StatusDashboardCard({
    super.key,
    required this.view,
    this.needsSubscription = false,
    this.onRetry,
    this.onDismissError,
    this.onFix,
    this.fixBusy = false,
  });

  /// Снимок состояния туннеля.
  final ConnectionStatusView view;

  /// Нет ни одного сервера: вместо «нажмите на сервер» зовём добавить подписку.
  final bool needsSubscription;

  /// Повтор последнего подключения (для ошибок, которые можно повторить).
  final VoidCallback? onRetry;

  /// Закрыть понятную ошибку (для ошибок-подсказок, где повтор не поможет).
  final VoidCallback? onDismissError;

  /// Запуск пошаговой починки «Починить» (для сетевых ошибок).
  final VoidCallback? onFix;

  /// Идёт ли починка: кнопка «Починить» показывает занятость.
  final bool fixBusy;

  @override
  State<StatusDashboardCard> createState() => _StatusDashboardCardState();
}

class _StatusDashboardCardState extends State<StatusDashboardCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow;
  bool _glowRunning = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: AppMotion.pulse,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) == true;
    if (_reduceMotion) _stopGlow();
  }

  @override
  void didUpdateWidget(covariant StatusDashboardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldTone = oldWidget.view.tone;
    final tone = widget.view.tone;
    if (oldTone == tone) return;
    if (tone == StatusTone.on) {
      if (oldTone == StatusTone.progress) {
        HapticFeedback.mediumImpact();
      }
      _playGlow();
    } else {
      if (tone == StatusTone.error && oldTone == StatusTone.progress) {
        HapticFeedback.heavyImpact();
      }
      _stopGlow();
    }
  }

  void _playGlow() {
    if (_reduceMotion || !mounted) return;
    _glowRunning = true;
    unawaited(_runGlow());
  }

  Future<void> _runGlow() async {
    for (var cycle = 0; cycle < 2; cycle++) {
      if (!mounted || !_glowRunning) return;
      await _glow.forward(from: 0);
      if (!mounted || !_glowRunning) return;
      await _glow.reverse();
    }
    if (mounted && _glowRunning) _glow.value = 0;
    _glowRunning = false;
  }

  void _stopGlow() {
    _glowRunning = false;
    _glow.stop();
    _glow.value = 0;
  }

  @override
  void dispose() {
    _glowRunning = false;
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final view = widget.view;
    final tone = view.tone;
    final active = view.active;
    final isDark = theme.brightness == Brightness.dark;
    final brand = AppColors.brandFor(theme.brightness);

    final borderColor = switch (tone) {
      StatusTone.on => brand.withOpacity(isDark ? 0.55 : 0.60),
      StatusTone.progress => brand.withOpacity(0.45),
      StatusTone.error => scheme.error.withOpacity(0.55),
      StatusTone.off => scheme.onSurface.withOpacity(0.12),
    };

    final fillColor = switch (tone) {
      StatusTone.on => brand.withOpacity(isDark ? 0.12 : 0.08),
      StatusTone.progress => brand.withOpacity(0.06),
      StatusTone.error => scheme.error.withOpacity(0.06),
      StatusTone.off => scheme.onSurface.withOpacity(0.03),
    };

    final timeValue = active
        ? ConnectionMetrics.formatDurationCompact(view.duration)
        : '00:00';
    final trafficText = ConnectionMetrics.formatTrafficMbGb(view.totalTraffic);

    // Подсказка выключенного состояния; ошибка и этапы подключения — как есть.
    final promptAdd = widget.needsSubscription && tone == StatusTone.off;
    final hintText = promptAdd
        ? l10n.homeStatusEmptyHint
        : tone == StatusTone.progress
            ? l10n.connectionStageHint
            : (view.subtitle(l10n) ?? l10n.homeStatusOffHint);

    final statusText = tone == StatusTone.off && promptAdd
        ? l10n.statusDisconnected
        : view.title(l10n);

    final error = view.effectiveError;
    final retryable = error == ConnectionError.connectFailed ||
        error == ConnectionError.operatorRestricted ||
        error == ConnectionError.channelsExhausted ||
        error == ConnectionError.killSwitchUnavailable;
    final showRetry = retryable && widget.onRetry != null;
    final showDismiss = error != null &&
        error != ConnectionError.killSwitchActive &&
        !showRetry &&
        widget.onDismissError != null;
    final showFix = error != null &&
        error != ConnectionError.killSwitchActive &&
        widget.onFix != null;
    final VoidCallback? errorAction = showRetry
        ? widget.onRetry
        : (showDismiss ? widget.onDismissError : null);
    final errorActionLabel =
        showRetry ? l10n.homeRetry : l10n.homeConnectHintGotIt;

    final card = AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.medium),
      curve: AppMotion.emphasizedCurve,
      constraints: const BoxConstraints(minHeight: 72),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
          width: active ? 1.2 : 1.0,
        ),
      ),
      child: AnimatedSwitcher(
        duration: AppMotion.resolve(context, AppMotion.medium),
        reverseDuration: AppMotion.resolve(context, AppMotion.fast),
        switchInCurve: AppMotion.emphasizedCurve,
        switchOutCurve: AppMotion.exitCurve,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.center,
          children: <Widget>[
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.97, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: active
            ? KeyedSubtree(
                key: const ValueKey<String>('active'),
                child: ExcludeSemantics(
                  child: _buildActiveBody(
                    context,
                    l10n: l10n,
                    view: view,
                    timeValue: timeValue,
                    trafficText: trafficText,
                  ),
                ),
              )
            : KeyedSubtree(
                key: ValueKey<String>(
                  'idle-${tone.name}-${errorAction != null}-$showFix',
                ),
                child: _buildIdleBody(
                  context,
                  l10n: l10n,
                  scheme: scheme,
                  tone: tone,
                  promptAdd: promptAdd,
                  hintText: hintText,
                  errorAction: errorAction,
                  errorActionLabel: errorActionLabel,
                  fixAction: showFix ? widget.onFix : null,
                  fixBusy: widget.fixBusy,
                ),
              ),
      ),
    );

    final glowingCard = active
        ? AnimatedBuilder(
            animation: _glow,
            builder: (context, child) => DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: _glow.value <= 0
                    ? null
                    : [
                        BoxShadow(
                          color: brand.withOpacity(0.10 + 0.16 * _glow.value),
                          blurRadius: 14 + 12 * _glow.value,
                          spreadRadius: -2 + 2 * _glow.value,
                        ),
                      ],
              ),
              child: child,
            ),
            child: card,
          )
        : card;

    return Semantics(
      container: true,
      label: active
          ? '$statusText. '
              '${l10n.telemetryUpload}: ${ConnectionMetrics.formatSpeed(view.upload)}, '
              '${l10n.metricTime}: $timeValue, '
              '${l10n.telemetryDownload}: ${ConnectionMetrics.formatSpeed(view.download)}, '
              '$trafficText'
          : '$statusText. $hintText',
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1.0,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 12),
              child: glowingCard,
            ),
            // Маленький аккуратный бейдж статуса сверху по центру.
            Positioned(
              top: 0,
              left: 16,
              right: 16,
              child: Center(
                child: ExcludeSemantics(
                  child: _NotchBadge(
                    tone: tone,
                    label: statusText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required ConnectionStatusView view,
    required String timeValue,
    required String trafficText,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // 3. Слева: Отдача
            Expanded(
              child: _StatColumn(
                icon: Icons.north_rounded,
                label: l10n.telemetryUpload,
                value: ConnectionMetrics.formatSpeed(view.upload),
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              indent: 6,
              endIndent: 6,
              color: colorScheme.onSurface.withOpacity(0.10),
            ),
            // 2. По центру: время и общий трафик внутри карточки.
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
              color: colorScheme.onSurface.withOpacity(0.10),
            ),
            // 3. Справа: Загрузка
            Expanded(
              child: _StatColumn(
                icon: Icons.south_rounded,
                label: l10n.telemetryDownload,
                value: ConnectionMetrics.formatSpeed(view.download),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIdleBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required ColorScheme scheme,
    required StatusTone tone,
    required bool promptAdd,
    required String hintText,
    required VoidCallback? errorAction,
    required String errorActionLabel,
    VoidCallback? fixAction,
    bool fixBusy = false,
  }) {
    final icon = tone == StatusTone.error
        ? Icons.error_outline_rounded
        : promptAdd
            ? Icons.dns_outlined
            : tone == StatusTone.progress
                ? Icons.lock_clock_outlined
                : Icons.touch_app_outlined;
    final iconColor =
        tone == StatusTone.error ? scheme.error : scheme.onSurfaceVariant;
    final textColor =
        tone == StatusTone.error ? scheme.error : scheme.onSurfaceVariant;
    final text = AppAnimatedText(
      hintText,
      maxLines: 2,
      style: AppTypography.bodySmall.copyWith(color: textColor),
    );
    // Текст и значок уже озвучены общим описанием карточки; отдельные узлы
    // семантики нужны только интерактивным кнопкам.
    final iconWidget =
        ExcludeSemantics(child: Icon(icon, size: 15, color: iconColor));
    final textWidget = ExcludeSemantics(child: text);

    if (fixAction != null) {
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                iconWidget,
                const SizedBox(width: 8),
                Expanded(child: textWidget),
              ],
            ),
            const SizedBox(height: 2),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  if (errorAction != null)
                    AppPressScale(
                      scale: 0.95,
                      child: TextButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          errorAction();
                        },
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(errorActionLabel),
                      ),
                    ),
                  FixConnectionButton(onPressed: fixAction, busy: fixBusy),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (errorAction == null) {
      return ExcludeSemantics(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                iconWidget,
                const SizedBox(width: 8),
                Flexible(child: textWidget),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 10, 6),
      child: Row(
        children: [
          iconWidget,
          const SizedBox(width: 8),
          Expanded(child: textWidget),
          const SizedBox(width: 4),
          AppPressScale(
            scale: 0.95,
            child: TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                errorAction();
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(errorActionLabel),
            ),
          ),
        ],
      ),
    );
  }
}
