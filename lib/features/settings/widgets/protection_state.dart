import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/connection_state.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_settings.dart';
import '../models/ui_experience_mode.dart';

/// Единый снимок состояния «Защиты и приватности» для поповера на главной
/// и группы в настройках.
///
/// Считает доступность Kill Switch, состояние блокировки IPv6 и подсказки
/// в одном месте, чтобы на главной и в настройках всегда были одни и те же
/// строки и тексты.
class ProtectionState {
  const ProtectionState._({
    required this.mode,
    required this.iso,
    required this.ksSupported,
    required this.ksAvailability,
    required this.killSwitchOn,
    required this.killSwitchPending,
    required this.killSwitchFailed,
    required this.ipv6On,
    required this.system,
  });

  /// Собирает снимок из текущих контроллеров.
  factory ProtectionState.resolve({
    required SettingsController settings,
    StrictIsolationCoordinator? strict,
    SystemLockdownController? lockdown,
  }) {
    final ksSupported =
        strict?.isKillSwitchSupported ?? settings.isKillSwitchSupported;
    final ksAvailability = strict?.killSwitchAvailability ??
        (ksSupported
            ? KillSwitchAvailability.supported
            : KillSwitchAvailability.unsupportedPlatform);
    return ProtectionState._(
      mode: settings.mode,
      iso: settings.strictIsolationSettings,
      ksSupported: ksSupported,
      ksAvailability: ksAvailability,
      killSwitchOn: ksSupported && settings.effectiveKillSwitchEnabled,
      killSwitchPending: settings.killSwitchChangeInProgress,
      killSwitchFailed: settings.killSwitchChangeFailed,
      ipv6On: settings.ipv6Enabled,
      system: lockdown?.state,
    );
  }

  /// Текущий режим интерфейса (простой или для профи).
  final UiExperienceMode mode;

  /// Настройки полной защиты (вкл, домашняя сеть, слежение за адресом).
  final StrictIsolationSettings iso;

  /// Поддерживает ли платформа Kill Switch.
  final bool ksSupported;

  /// Причина недоступности Kill Switch (если не поддерживается).
  final KillSwitchAvailability ksAvailability;

  /// Включена ли защита от утечек по факту.
  final bool killSwitchOn;

  /// Применяется ли сейчас переключение Kill Switch.
  final bool killSwitchPending;

  /// Не удалось ли применить последнее переключение Kill Switch.
  final bool killSwitchFailed;

  /// Включены ли новые адреса (IPv6) в настройках.
  final bool ipv6On;

  /// Состояние системной защиты Android (если доступна).
  final VpnLockdownState? system;

  /// Расширенный режим интерфейса.
  bool get isAdvanced => mode == UiExperienceMode.advanced;

  /// Включена ли полная защита.
  bool get strictOn => iso.enabled;

  /// Можно ли переключить Kill Switch вручную.
  bool get canToggleKillSwitch =>
      ksSupported && !iso.enabled && !killSwitchPending;

  /// Работают ли новые адреса по факту (полная защита их выключает).
  bool get effectiveIpv6 => ipv6On && !iso.enabled;

  /// Заблокированы ли новые адреса полной защитой.
  bool get ipv6Locked => iso.enabled;

  /// Понятное объяснение состояния Kill Switch.
  String killSwitchHint(AppLocalizations l10n) {
    if (ksAvailability != KillSwitchAvailability.supported) {
      return switch (ksAvailability) {
        KillSwitchAvailability.needsServiceInstall =>
          l10n.settingsKillSwitchNeedsService,
        KillSwitchAvailability.serviceUnavailable =>
          l10n.settingsKillSwitchServiceUnavailable,
        KillSwitchAvailability.unsupportedPlatform ||
        KillSwitchAvailability.supported =>
          l10n.settingsKillSwitchUnsupportedPlatform,
      };
    }
    if (killSwitchPending) return l10n.settingsKillSwitchChangePending;
    if (iso.enabled) return l10n.settingsKillSwitchForcedHint;
    if (killSwitchFailed) return l10n.settingsKillSwitchChangeFailed;
    return isAdvanced
        ? l10n.settingsKillSwitchSubtitleAdvanced
        : l10n.settingsKillSwitchSubtitleSimple;
  }

  /// Объяснение для системной защиты Android по её состоянию [system].
  String lockdownHint(AppLocalizations l10n, VpnLockdownState system) =>
      system.lockdown
          ? l10n.settingsKillSwitchSystemHintLocked
          : system.alwaysOn
              ? l10n.settingsKillSwitchSystemHintAlwaysOn
              : l10n.settingsKillSwitchSystemHintOff;

  /// Объяснение строки «Новые адреса (IPv6)».
  String ipv6Hint(AppLocalizations l10n) {
    if (ipv6Locked) return l10n.settingsIpv6LockedStrict;
    return isAdvanced
        ? l10n.settingsIpv6SubtitleAdvanced
        : l10n.settingsIpv6SubtitleSimple;
  }
}
