import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_status.dart';
import 'strict_isolation_status_card.dart';

/// Открывает спокойную карточку проверки выходного адреса и окружения.
///
/// Вызывается из «Настройки → Защита и приватность → Дополнительно», чтобы
/// технические детали пояса/языка/типа IP не захламляли быстрое окно щита.
Future<void> showProtectionEnvironmentPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.protectionEnvExitTitle,
    estimatedHeight: PopoverMetrics.estimateHeight(2, extraHintLines: 3),
    builder: (_) => const _EnvironmentCheckBody(),
  );
}

class _EnvironmentCheckBody extends StatelessWidget {
  const _EnvironmentCheckBody();

  @override
  Widget build(BuildContext context) {
    SettingsController? settings;
    try {
      settings = context.watch<SettingsController>();
    } catch (_) {}
    StrictIsolationCoordinator? coordinator;
    try {
      coordinator = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}

    final iso = settings?.strictIsolationSettings;
    final active =
        (iso?.enabled ?? false) || (iso?.effectivePinExitIp ?? false);
    final isConnected = coordinator?.isTunnelConnected ?? false;

    final status = StrictIsolationStatus.resolve(
      enabled: active,
      isTunnelConnected: isConnected,
      isChecking: coordinator?.isCheckingExit ?? false,
      hasMismatch: coordinator?.ipMismatch != null,
      readiness: coordinator?.readiness,
    );

    return StrictIsolationStatusCard(
      status: status,
      killSwitchActive:
          (settings?.effectiveKillSwitchEnabled ?? false) && active,
      killSwitchHold: coordinator?.isKillSwitchHold ?? false,
      readiness: coordinator?.readiness,
      showEnvironmentChips: isConnected,
      cascadeIndex: 0,
      onVerify: coordinator == null
          ? null
          : () => unawaited(coordinator!.verifyExitIp()),
    );
  }
}
