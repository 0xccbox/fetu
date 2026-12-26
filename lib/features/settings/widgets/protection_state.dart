import '../../../../core/di/modules/protection_template_controller.dart';
import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/connection_state.dart';
import '../../connection/models/protection_template.dart';
import '../controllers/settings_controller.dart';
import '../models/strict_isolation_settings.dart';

/// Единый снимок состояния «Защиты и приватности» для поповера щита
/// и группы в настройках.
///
/// Обеспечивает одинаковый порядок, состояния трёх независимых переключателей
/// и тексты в обоих местах.
class ProtectionState {
  const ProtectionState._({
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

  /// Настройки изоляции и дополнительных защит для всех режимов.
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

  /// Включён ли режим «Максимум» (полная защита).
  bool get strictOn => iso.enabled;

  /// Зафиксирована ли защита от утечек режимом «Максимум».
  bool get killSwitchLocked => iso.enabled && ksSupported;

  /// Можно ли переключить Kill Switch вручную.
  bool get canToggleKillSwitch =>
      ksSupported && !iso.enabled && !killSwitchPending;

  /// Работает ли сейчас слежение за выходным адресом и страной.
  bool get pinExitIpOn => iso.effectivePinExitIp;

  /// Работает ли сейчас скрытие от устройств в Wi-Fi.
  bool get blockLanOn => iso.effectiveBlockLan;

  /// Включена ли хотя бы одна дополнительная защита поверх режима.
  bool get hasAnyProtection => killSwitchOn || pinExitIpOn || blockLanOn;

  /// Работают ли новые адреса по факту (режим «Максимум» их отключает).
  bool get effectiveIpv6 => ipv6On && !iso.enabled;

  /// Заблокированы ли новые адреса режимом «Максимум».
  bool get ipv6Locked => iso.enabled;

  /// Понятное название активного режима для подзаголовка окна щита.
  String? modeSubtitle(
    AppLocalizations l10n,
    ProtectionTemplateController? templates,
  ) {
    if (strictOn) {
      return l10n.protectionShieldModeSubtitle(l10n.templateMaxShort);
    }
    if (templates == null) return null;
    final name = switch (templates.active) {
      ProtectionTemplate.smart => l10n.templateSmartShort,
      ProtectionTemplate.maximum => l10n.templateMaxShort,
      ProtectionTemplate.selective => l10n.templateListShort,
      null => l10n.routingModeGlobalTitle,
    };
    return l10n.protectionShieldModeSubtitle(name);
  }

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
    if (iso.enabled) return l10n.protectionShieldKillSwitchMaxHint;
    if (killSwitchFailed) return l10n.settingsKillSwitchChangeFailed;
    return l10n.settingsKillSwitchSubtitle;
  }

  /// Короткое объяснение системной защиты Android по её состоянию [system].
  String lockdownHint(AppLocalizations l10n, VpnLockdownState system) =>
      system.lockdown
          ? l10n.settingsKillSwitchSystemHintLocked
          : system.alwaysOn
              ? l10n.settingsKillSwitchSystemHintAlwaysOn
              : l10n.settingsKillSwitchSystemHintOff;

  /// Объяснение строки «Новые адреса (IPv6)».
  String ipv6Hint(AppLocalizations l10n) {
    if (ipv6Locked) return l10n.settingsIpv6LockedStrict;
    return l10n.settingsIpv6Subtitle;
  }
}
