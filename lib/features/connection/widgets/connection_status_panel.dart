import 'dart:math' as math;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../subscription/controllers/providers_controller.dart';
import '../models/connection_metrics.dart';
import 'connection_status_view.dart';
import 'status_dashboard_card.dart';

/// Размеры закреплённой шапки главного экрана с учётом масштаба текста.
class HomeHeaderGeometry {
  HomeHeaderGeometry._({required this.expanded, required this.compact});

  /// Подбирает высоты развёрнутой и компактной шапки.
  factory HomeHeaderGeometry.of(
    BuildContext context, {
    required bool showsError,
  }) {
    final scale = (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
      1.0,
      2.2,
    );
    final compact = math.max(48.0, 20.0 + (showsError ? 48.0 : 28.0) * scale);
    // Единая высота в любом состоянии (Off/Connecting/On), чтобы список не прыгал.
    final cardHeight = 10.0 + (82.0 + 26.0 * scale) + 6.0;
    final expanded = math.max(compact + 1.0, cardHeight);
    return HomeHeaderGeometry._(expanded: expanded, compact: compact);
  }

  /// Высота развёрнутой шапки (единый дашборд).
  final double expanded;

  /// Высота закреплённой компактной полосы.
  final double compact;

  /// Расстояние прокрутки до полного сворачивания.
  double get collapseExtent => expanded - compact;
}

/// Живой индикатор состояния: точка со свечением или янтарным «дыханием».
class StatusOrb extends StatefulWidget {
  /// Создаёт индикатор заданного тона и диаметра.
  const StatusOrb({super.key, required this.tone, this.size = 12});

  /// Смысловой тон индикатора.
  final StatusTone tone;

  /// Диаметр точки.
  final double size;

  @override
  State<StatusOrb> createState() => _StatusOrbState();
}

class _StatusOrbState extends State<StatusOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.pulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(StatusOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final animate = widget.tone == StatusTone.progress &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!animate && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.tone.color(Theme.of(context));
    final glow = widget.tone == StatusTone.on;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => AnimatedContainer(
          duration: AppMotion.slow,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.55 + 0.45 * (1 - _pulse.value * 0.6)),
            boxShadow: [
              if (glow)
                BoxShadow(
                  color: color.withOpacity(0.45),
                  blurRadius: widget.size * 1.2,
                  spreadRadius: widget.size * 0.12,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Круглый значок состояния: щит в тоне статуса или пульс при переходе.
/// Развёрнутая шапка: единый дашборд статуса и телеметрии.
class ConnectionStatusPanel extends StatelessWidget {
  /// Создаёт панель статуса.
  const ConnectionStatusPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final view = ConnectionStatusView.watch(context);
    // Без серверов подсказка «нажмите на сервер» бессмысленна — зовём добавить.
    final needsSubscription = context.select(
      (ProvidersController p) =>
          !p.all.any((c) => !c.isExpired && c.nodes.isNotEmpty),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: StatusDashboardCard(
        view: view,
        needsSubscription: needsSubscription,
      ),
    );
  }
}

/// Компактная полоса при прокрутке: статус и таймер.
class CompactStatusBar extends StatelessWidget {
  /// Создаёт компактную полосу.
  const CompactStatusBar({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final view = ConnectionStatusView.watch(context);
    final tone = view.tone;
    final failed = tone == StatusTone.error;
    final title = Text(
      view.title(l10n),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.labelMedium.copyWith(
        fontWeight: FontWeight.w700,
        color: failed ? theme.colorScheme.error : null,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          StatusOrb(tone: tone, size: 10),
          const SizedBox(width: 12),
          Expanded(
            child: failed
                ? Semantics(
                    liveRegion: true,
                    container: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        Text(
                          view.subtitle(l10n, withSpeed: false) ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                  )
                : Row(
                    children: [
                      Flexible(
                        child: Semantics(
                          liveRegion: true,
                          child: title,
                        ),
                      ),
                      if (view.active) ...[
                        const SizedBox(width: 8),
                        Text(
                          ConnectionMetrics.formatDurationCompact(
                            view.duration,
                          ),
                          style: AppTypography.tabularNums.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: view.tone.color(theme),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
