import 'dart:async';

import 'package:fetu/core/di/modules/connection_fix_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/failover/models/connection_fix_result.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Открывает шторку «Чиним подключение» и сразу запускает починку.
///
/// Если человек закрыл шторку, не дождавшись конца, починка отменяется:
/// иначе она бы молча меняла протокол или DNS за его спиной.
Future<void> showConnectionFixSheet(
  BuildContext context,
  ConnectionFixCoordinator coordinator,
) async {
  unawaited(coordinator.start());
  await showAppSheet<void>(
    context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ConnectionFixSheet(coordinator: coordinator),
  );
  if (coordinator.isRunning) {
    coordinator.cancel();
  }
}

/// Шторка прогресса кнопки «Починить»: каждый этап виден человеку.
class ConnectionFixSheet extends StatelessWidget {
  /// Создаёт шторку поверх координатора починки.
  const ConnectionFixSheet({super.key, required this.coordinator});

  /// Координатор, за которым следит шторка.
  final ConnectionFixCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    return SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: coordinator,
        builder: (context, _) {
          final running = coordinator.isRunning;
          final outcome = coordinator.outcome;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.homeFixProgressTitle, style: AppTypography.h4),
                const SizedBox(height: 4),
                if (running)
                  Text(
                    l10n.homeFixProgressHint,
                    style: AppTypography.bodySmall.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Column(
                    children: [
                      for (final step in coordinator.steps)
                        _StepRow(state: step),
                    ],
                  ),
                ),
                if (!running && outcome != null) ...[
                  const SizedBox(height: 12),
                  _OutcomeMessage(outcome: outcome),
                ],
                const SizedBox(height: 16),
                if (running)
                  TextButton(
                    onPressed:
                        coordinator.isCancelling ? null : coordinator.cancel,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(
                      coordinator.isCancelling
                          ? l10n.homeFixCancelling
                          : l10n.homeFixCancel,
                    ),
                  )
                else
                  PrimaryButton(
                    state: ConnectionButtonState.idle,
                    label: l10n.homeFixDone,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Строка одного этапа: значок состояния и понятное название.
class _StepRow extends StatelessWidget {
  const _StepRow({required this.state});

  final ConnectionFixStepState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final label = _stepLabel(l10n, state.step);
    final status = _statusLabel(l10n, state.status);
    final color = switch (state.status) {
      ConnectionFixStepStatus.succeeded => scheme.primary,
      ConnectionFixStepStatus.failed => scheme.error,
      _ => palette.textSecondary,
    };
    final icon = switch (state.status) {
      ConnectionFixStepStatus.pending => Icon(
          Icons.circle_outlined,
          size: 18,
          color: color.withValues(alpha: 0.6),
        ),
      ConnectionFixStepStatus.running => SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        ),
      ConnectionFixStepStatus.succeeded =>
        Icon(Icons.check_circle_rounded, size: 18, color: color),
      ConnectionFixStepStatus.failed =>
        Icon(Icons.error_outline_rounded, size: 18, color: color),
      ConnectionFixStepStatus.skipped =>
        Icon(Icons.remove_circle_outline, size: 18, color: color),
    };
    return Semantics(
      label: '$label: $status',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(width: 18, height: 18, child: Center(child: icon)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyMedium.copyWith(
                  color: state.status == ConnectionFixStepStatus.pending
                      ? palette.textSecondary
                      : palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Итог починки: что получилось или что делать дальше.
class _OutcomeMessage extends StatelessWidget {
  const _OutcomeMessage({required this.outcome});

  final ConnectionFixOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final theme = Theme.of(context);
    final success = outcome == ConnectionFixOutcome.fixedDoor ||
        outcome == ConnectionFixOutcome.fixedProtocol ||
        outcome == ConnectionFixOutcome.fixedDns;
    final message = switch (outcome) {
      ConnectionFixOutcome.fixedDoor => l10n.homeFixOutcomeFixedDoor,
      ConnectionFixOutcome.fixedProtocol => l10n.homeFixOutcomeFixedProtocol,
      ConnectionFixOutcome.fixedDns => l10n.homeFixOutcomeFixedDns,
      ConnectionFixOutcome.notFixableRestricted =>
        l10n.connectionErrorOperatorRestricted,
      ConnectionFixOutcome.notFixableNoInternet =>
        l10n.homeFixOutcomeNoInternet,
      ConnectionFixOutcome.failed => l10n.homeFixOutcomeFailed,
      ConnectionFixOutcome.cancelled => l10n.homeFixOutcomeCancelled,
      ConnectionFixOutcome.timedOut => l10n.homeFixOutcomeTimedOut,
    };
    final color = success
        ? theme.colorScheme.primary
        : outcome == ConnectionFixOutcome.cancelled
            ? palette.textSecondary
            : theme.colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: AppTypography.bodyMedium.copyWith(
          color: color,
          fontWeight: success ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

String _stepLabel(AppLocalizations l10n, ConnectionFixStep step) =>
    switch (step) {
      ConnectionFixStep.checkRestriction => l10n.homeFixStepRestriction,
      ConnectionFixStep.nextDoor => l10n.homeFixStepDoor,
      ConnectionFixStep.nextProtocol => l10n.homeFixStepProtocol,
      ConnectionFixStep.alternativeDns => l10n.homeFixStepDns,
    };

String _statusLabel(AppLocalizations l10n, ConnectionFixStepStatus status) =>
    switch (status) {
      ConnectionFixStepStatus.pending => l10n.homeFixStepStatusPending,
      ConnectionFixStepStatus.running => l10n.homeFixStepStatusRunning,
      ConnectionFixStepStatus.succeeded => l10n.homeFixStepStatusSucceeded,
      ConnectionFixStepStatus.failed => l10n.homeFixStepStatusFailed,
      ConnectionFixStepStatus.skipped => l10n.homeFixStepStatusSkipped,
    };
