import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/services/ux_terminology_translator.dart';
import '../models/connection_error.dart';
import '../models/exit_network_identity.dart';
import 'connection_error_actions.dart';

/// Итоговое описание ошибки или паузы защиты для расчёта высоты шапки.
({ConnectionErrorOffer offer, String? message}) resolveHeaderErrorInfo(
  AppLocalizations l10n, {
  required ConnectionError? errorCode,
  required ExitIpMismatch? mismatch,
  required bool canRetry,
  required bool canFix,
  required bool canCheckServers,
}) {
  final hasIpMismatch = mismatch != null;
  final baseOffer = ConnectionErrorOffer.of(
    error: errorCode,
    canRetry: canRetry,
    canDismiss: true,
    canFix: canFix,
    canCheckServers: canCheckServers,
    canUnlockKillSwitch:
        errorCode == ConnectionError.killSwitchActive && !hasIpMismatch,
  );
  final pauseSpec = ProtectionPauseSpec.resolve(
    l10n,
    active: false,
    errorCode: errorCode,
    mismatch: mismatch,
    canRetry: canRetry,
  );
  final message = pauseSpec == null
      ? (errorCode == null
          ? null
          : UxTerminologyTranslator.connectionErrorLabel(l10n, errorCode))
      : (pauseSpec.routeSummary == null
          ? pauseSpec.message
          : '${pauseSpec.routeSummary}\n${pauseSpec.message}');
  return (offer: pauseSpec?.offer ?? baseOffer, message: message);
}

/// Единое описание паузы защиты (смена выходного IP или Kill Switch)
/// для расчёта высоты шапки и отрисовки внутри `StatusDashboardCard`.
@immutable
class ProtectionPauseSpec {
  const ProtectionPauseSpec({
    required this.message,
    required this.offer,
    this.routeSummary,
    this.primaryLabel,
    this.primaryIcon,
    this.secondaryLabel,
    this.secondaryIcon,
    this.isMismatch = false,
  });

  /// Короткое понятное сообщение без воды.
  final String message;

  /// Короткая строка смены адреса (`RU (46.191.•.47) → PL (31.76.•.252)`),
  /// отображаемая отдельной строкой в LTR над пояснением.
  final String? routeSummary;

  /// Эквивалент [ConnectionErrorOffer] для расчёта высоты шапки.
  final ConnectionErrorOffer offer;

  /// Подпись главного действия.
  final String? primaryLabel;

  /// Иконка главного действия.
  final IconData? primaryIcon;

  /// Подпись вторичного действия.
  final String? secondaryLabel;

  /// Иконка вторичного действия.
  final IconData? secondaryIcon;

  /// Пауза вызвана сменой выходного IP (иначе — обрыв Kill Switch).
  final bool isMismatch;

  /// Вычисляет спецификацию паузы или `null`, если пауза не активна.
  static ProtectionPauseSpec? resolve(
    AppLocalizations l10n, {
    required bool active,
    required ConnectionError? errorCode,
    required ExitIpMismatch? mismatch,
    required bool canRetry,
  }) {
    if (active) return null;
    final isKillSwitchHold = errorCode == ConnectionError.killSwitchActive;
    if (mismatch != null) {
      final prev = '${mismatch.previous.countryCode} '
          '(${mismatch.previous.maskedIp})';
      final next = '${mismatch.current.countryCode} '
          '(${mismatch.current.maskedIp})';
      return ProtectionPauseSpec(
        message: isKillSwitchHold
            ? l10n.pauseMismatchActive
            : l10n.pauseMismatchDisconnected,
        routeSummary: '$prev → $next',
        offer: const ConnectionErrorOffer(
          retry: true,
          dismiss: true,
          fix: false,
          checkServers: false,
        ),
        primaryLabel: l10n.pauseActionContinue,
        primaryIcon: Icons.check_rounded,
        secondaryLabel: isKillSwitchHold
            ? l10n.pauseActionOpenNetwork
            : l10n.pauseActionDismiss,
        secondaryIcon:
            isKillSwitchHold ? Icons.lock_open_rounded : Icons.close_rounded,
        isMismatch: true,
      );
    }
    if (isKillSwitchHold) {
      return ProtectionPauseSpec(
        message: l10n.connectionErrorKillSwitchActive,
        offer: ConnectionErrorOffer(
          retry: canRetry,
          dismiss: false,
          fix: false,
          checkServers: false,
          unlockKillSwitch: true,
        ),
        primaryLabel:
            canRetry ? l10n.pauseActionReconnect : l10n.pauseActionOpenNetwork,
        primaryIcon: canRetry ? Icons.refresh_rounded : Icons.lock_open_rounded,
        secondaryLabel: canRetry ? l10n.pauseActionOpenNetwork : null,
        secondaryIcon: canRetry ? Icons.lock_open_rounded : null,
      );
    }
    return null;
  }
}
