import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, lerpDouble;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/connection_metrics.dart';
import '../models/protection_template.dart';
import 'connection_cancel_body.dart';
import 'connection_error_actions.dart';
import 'connection_error_body.dart';
import 'connection_status_view.dart';
import 'dashboard_template_bar.dart';
import 'home_header_geometry.dart';
import 'protection_pause_body.dart';

part 'collapsing_status_card.dart';
part 'status_dashboard_parts.dart';

/// Единый дашборд сессии: аккуратный верхний бейдж-статус и 3 показателя.
///
/// Обрамление карточки подсвечивается при активном VPN и мягко «дышит» пару
/// циклов после успешного подключения (конечная анимация — не тратит батарею).
/// Сверху по центру верхней границы расположен компактный ярлычок статуса
/// («Защищено» / «Подключаемся…» / «Отключено»). Внутри — отдача слева,
/// время по центру, загрузка справа. Ошибка показывается спокойно и предлагает
/// одно главное действие по ситуации и кнопку «Ещё», если есть варианты.
class StatusDashboardCard extends StatefulWidget {
  /// Создаёт дашборд по снимку состояния.
  const StatusDashboardCard({
    super.key,
    required this.view,
    this.needsSubscription = false,
    this.onRetry,
    this.onDismissError,
    this.onFix,
    this.onCheckServers,
    this.onUnlockKillSwitch,
    this.onCancelConnecting,
    this.fixBusy = false,
    this.activeTemplate,
    this.onSelectTemplate,
    this.pauseMessage,
    this.pauseRoute,
    this.pausePrimaryLabel,
    this.pausePrimaryIcon,
    this.onPausePrimary,
    this.pauseSecondaryLabel,
    this.pauseSecondaryIcon,
    this.onPauseSecondary,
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

  /// Запуск проверки доступности серверов (доступна из меню «Ещё»).
  final VoidCallback? onCheckServers;

  /// Отключение и снятие удержания Kill Switch.
  final VoidCallback? onUnlockKillSwitch;

  /// Идёт ли починка: кнопка «Починить» показывает занятость.
  final bool fixBusy;

  /// Отмена идущего подключения/подготовки; null — кнопка «Отмена» не рисуется.
  final VoidCallback? onCancelConnecting;

  /// Активный шаблон защиты (null — ручной режим без полной защиты).
  final ProtectionTemplate? activeTemplate;

  /// Выбор шаблона нажатием или горизонтальным свайпом.
  final ValueChanged<ProtectionTemplate>? onSelectTemplate;

  /// Короткое сообщение для паузы защиты (смена IP или Kill Switch).
  final String? pauseMessage;

  /// Короткая пара адресов для паузы при смене IP (`RU (…) → PL (…)`).
  final String? pauseRoute;

  /// Главное действие паузы («Продолжить» / «Подключить»).
  final String? pausePrimaryLabel;

  /// Иконка главного действия паузы.
  final IconData? pausePrimaryIcon;

  /// Обработчик главного действия паузы.
  final VoidCallback? onPausePrimary;

  /// Вторичное действие паузы («Открыть сеть» / «Скрыть»).
  final String? pauseSecondaryLabel;

  /// Иконка вторичного действия паузы.
  final IconData? pauseSecondaryIcon;

  /// Обработчик вторичного действия паузы.
  final VoidCallback? onPauseSecondary;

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
        if (widget.view.isWarning) {
          HapticFeedback.selectionClick();
        } else {
          HapticFeedback.heavyImpact();
        }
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
    final isWarning = view.isWarning;
    final warning = AppColors.warningFor(theme.brightness);

    final borderColor = isWarning
        ? warning.withValues(alpha: 0.5)
        : switch (tone) {
            StatusTone.on => brand.withValues(alpha: isDark ? 0.55 : 0.60),
            StatusTone.progress => brand.withValues(alpha: 0.45),
            StatusTone.error => scheme.error.withValues(alpha: 0.5),
            StatusTone.off => scheme.onSurface.withValues(alpha: 0.12),
          };

    final fillColor = isWarning
        ? warning.withValues(alpha: isDark ? 0.08 : 0.06)
        : switch (tone) {
            StatusTone.on => brand.withValues(alpha: isDark ? 0.12 : 0.08),
            StatusTone.progress => brand.withValues(alpha: 0.06),
            StatusTone.error => scheme.error.withValues(alpha: 0.06),
            StatusTone.off => scheme.onSurface.withValues(alpha: 0.03),
          };

    final timeValue = active
        ? ConnectionMetrics.formatDurationCompact(view.duration)
        : '00:00';
    final trafficText = ConnectionMetrics.formatTrafficMbGb(view.totalTraffic);

    // Подсказка выключенного состояния; ошибка и этапы подключения — как есть.
    final promptAdd = widget.needsSubscription && tone == StatusTone.off;
    final String rawHintText;
    if (promptAdd) {
      rawHintText = l10n.homeStatusEmptyHint;
    } else if (view.disconnecting) {
      rawHintText = l10n.connectionStageDisconnectingHint;
    } else if (view.switching) {
      rawHintText = l10n.connectionStageSwitchingHint;
    } else if (tone == StatusTone.progress) {
      rawHintText = l10n.connectionStageHint;
    } else {
      rawHintText = view.subtitle(l10n) ?? l10n.homeStatusOffHint;
    }
    final hasPause = !active && widget.pauseMessage != null;
    final hintText = hasPause ? widget.pauseMessage! : rawHintText;

    final statusText = tone == StatusTone.off && promptAdd
        ? l10n.statusDisconnected
        : view.title(l10n);

    final error = view.effectiveError;
    final offer = ConnectionErrorOffer.of(
      error: error,
      canRetry: widget.onRetry != null,
      canDismiss: widget.onDismissError != null,
      canFix: widget.onFix != null,
      canCheckServers: widget.onCheckServers != null,
      canUnlockKillSwitch: widget.onUnlockKillSwitch != null,
    );

    final showsTemplates = widget.onSelectTemplate != null;
    final card = AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.medium),
      curve: AppMotion.emphasizedCurve,
      constraints: BoxConstraints(
        minHeight:
            showsTemplates ? 72 + HomeHeaderGeometry.expandedTemplateInner : 72,
      ),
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
        // Не держим прежний ребёнок в раскладке: высота шапки уже посчитана
        // под текущее состояние, и старый высокий блок ошибки не должен
        // распирать карточку во время смены (например, ошибка → подключение).
        layoutBuilder: (currentChild, previousChildren) =>
            currentChild ?? const SizedBox.shrink(),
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
                  child: _ActiveMetricsRow(
                    uploadSpeed: ConnectionMetrics.formatSpeed(view.upload),
                    downloadSpeed: ConnectionMetrics.formatSpeed(view.download),
                    timeValue: timeValue,
                    trafficText: trafficText,
                    showsTemplates: showsTemplates,
                  ),
                ),
              )
            : KeyedSubtree(
                key: ValueKey<String>(
                  'idle-${tone.name}-$isWarning-$hasPause-'
                  '${offer.primaryAction.name}-${offer.showsMore}',
                ),
                child: _buildIdleBody(
                  context,
                  l10n: l10n,
                  scheme: scheme,
                  tone: tone,
                  promptAdd: promptAdd,
                  hintText: hintText,
                  offer: offer,
                  showsTemplates: showsTemplates,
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
                          color: brand.withValues(
                            alpha: 0.10 + 0.16 * _glow.value,
                          ),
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
      child: ProtectionTemplateSwipeScope(
        activeTemplate: widget.activeTemplate,
        onSelect: widget.onSelectTemplate,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1.0,
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: HomeHeaderGeometry.expandedCardTop,
                  bottom: showsTemplates
                      ? HomeHeaderGeometry.expandedTemplateBottom
                      : 0,
                ),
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
                      isWarning: isWarning,
                      isPause: view.isProtectionPause,
                    ),
                  ),
                ),
              ),
              if (showsTemplates)
                Positioned(
                  bottom: 0,
                  left: 10,
                  right: 10,
                  child: DashboardTemplateBar(
                    activeTemplate: widget.activeTemplate,
                    tunnelActive: active,
                    onSelect: widget.onSelectTemplate!,
                  ),
                ),
            ],
          ),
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
    required ConnectionErrorOffer offer,
    required bool showsTemplates,
  }) {
    final extraBottom =
        showsTemplates ? HomeHeaderGeometry.expandedTemplateInner : 0.0;
    if (widget.pauseMessage != null && !widget.view.active) {
      return Padding(
        padding: EdgeInsets.only(bottom: extraBottom),
        child: ProtectionPauseBody(
          message: widget.pauseMessage!,
          route: widget.pauseRoute,
          primaryLabel: widget.pausePrimaryLabel,
          primaryIcon: widget.pausePrimaryIcon,
          onPrimary: widget.onPausePrimary,
          secondaryLabel: widget.pauseSecondaryLabel,
          secondaryIcon: widget.pauseSecondaryIcon,
          onSecondary: widget.onPauseSecondary,
        ),
      );
    }
    if (tone == StatusTone.error) {
      return Padding(
        padding: EdgeInsets.only(bottom: extraBottom),
        child: ConnectionErrorBody(
          message: hintText,
          offer: offer,
          onRetry: offer.retry ? widget.onRetry : null,
          onDismiss: offer.dismiss ? widget.onDismissError : null,
          onFix: offer.fix ? widget.onFix : null,
          fixBusy: widget.fixBusy,
          onCheckServers: offer.checkServers ? widget.onCheckServers : null,
          onUnlockKillSwitch:
              offer.unlockKillSwitch ? widget.onUnlockKillSwitch : null,
        ),
      );
    }
    if (tone == StatusTone.progress && widget.onCancelConnecting != null) {
      return Padding(
        padding: EdgeInsets.only(bottom: extraBottom),
        child: ConnectionCancelBody(
          hintText: hintText,
          onCancel: widget.onCancelConnecting,
        ),
      );
    }
    final icon = promptAdd
        ? Icons.dns_outlined
        : tone == StatusTone.progress
            ? Icons.lock_clock_outlined
            : Icons.touch_app_outlined;
    final text = AppAnimatedText(
      hintText,
      maxLines: 2,
      style: AppTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant),
    );
    // Текст и значок уже озвучены общим описанием карточки; отдельные узлы
    // семантики нужны только интерактивным кнопкам.
    return ExcludeSemantics(
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 15, 16, 15 + extraBottom),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Flexible(child: text),
            ],
          ),
        ),
      ),
    );
  }
}
