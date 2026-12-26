import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../servers/models/server_health.dart';

/// Точка доступности сервера в углу флага.
///
/// Зелёная — TCP-порт ответил, красная пульсирует — не ответил. Для узлов,
/// которые нельзя проверить без подключения, и пока идёт проверка, точка не
/// показывается: сводка над списком объясняет эти случаи текстом.
class ServerHealthDot extends StatefulWidget {
  /// Создаёт точку по результату проверки; null — не показывать.
  const ServerHealthDot({super.key, this.result, this.ringColor});

  /// Последний результат проверки узла.
  final ServerHealthResult? result;

  /// Цвет контура-выреза вокруг точки (подстраивается под фон выделенной строки).
  final Color? ringColor;

  @override
  State<ServerHealthDot> createState() => _ServerHealthDotState();
}

class _ServerHealthDotState extends State<ServerHealthDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _pulsing = false;
  int _pulseGeneration = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant ServerHealthDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result?.state != widget.result?.state) _syncPulse();
  }

  void _syncPulse() {
    final animate = widget.result?.state == ServerHealthState.unreachable &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulsing) {
      _runPulse();
    } else if (!animate) {
      _pulseGeneration++;
      _pulsing = false;
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  /// Короткая серия «вдохов» привлекает внимание, затем точка остаётся
  /// ровной красной — без бесконечной анимации и лишнего расхода батареи.
  Future<void> _runPulse() async {
    final generation = ++_pulseGeneration;
    _pulsing = true;
    try {
      for (var i = 0; i < 3; i++) {
        if (!mounted || generation != _pulseGeneration) return;
        await _pulse.forward(from: 0);
        if (!mounted || generation != _pulseGeneration) return;
        await _pulse.reverse();
      }
    } catch (_) {
      // Анимацию остановили сменой состояния или закрытием экрана.
      return;
    }
    if (mounted && generation == _pulseGeneration) {
      _pulsing = false;
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.result?.state;
    if (state != ServerHealthState.reachable &&
        state != ServerHealthState.unreachable) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final reachable = state == ServerHealthState.reachable;
    // Приглушённая точка «жив» не перетягивает внимание с активного сервера;
    // явный цвет остаётся только для недоступных узлов.
    final color = reachable
        ? AppColors.brandFor(theme.brightness).withValues(alpha: 0.62)
        : theme.colorScheme.error.withValues(alpha: 0.88);
    final ring = widget.ringColor ?? theme.scaffoldBackgroundColor;
    final label = reachable
        ? l10n.serverHealthNodeReachable
        : l10n.serverHealthNodeUnreachable;
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              final opacity =
                  reachable ? 1.0 : 0.48 + 0.52 * (1 - _pulse.value);
              return Container(
                width: 8.5,
                height: 8.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: color.a * opacity),
                  border: Border.all(color: ring, width: 1.5),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
