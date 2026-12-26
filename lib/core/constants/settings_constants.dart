/// Константы фичи настроек (AGENTS.md, правило 12: без magic numbers).
abstract final class SettingsConstants {
  /// Ключ флага «подсказка про тап по серверу уже показана».
  static const String connectHintSeenStorageKey =
      'fetu.settings.connect_hint_seen';

  /// Ключ флага «проверять доступность серверов после ручного обновления списка».
  static const String checkServersOnRefreshStorageKey =
      'fetu.settings.check_servers_on_refresh';

  /// Ключ хранения выбранного языка интерфейса (system/ru/en).
  static const String uiLanguageStorageKey = 'fetu.settings.ui_language';

  /// Ключ хранения интервала автообновления подписок.
  static const String subscriptionAutoUpdateStorageKey =
      'fetu.settings.subscription_auto_update';

  /// Ключ хранения выбранных пользователем протоколов узлов.
  static const String nodeProtocolChoiceStorageKey =
      'fetu.settings.node_protocol_choices';

  /// Ключ хранения флага Kill Switch (блокировка трафика при сбое VPN).
  static const String killSwitchStorageKey = 'fetu.settings.kill_switch';

  /// Ключ хранения пользовательских настроек DNS (каталог и приоритет).
  static const String dnsSettingsStorageKey = 'fetu.settings.dns_settings';

  /// Ключ автоподключения VPN при запуске приложения.
  static const String autoConnectOnLaunchStorageKey =
      'fetu.settings.auto_connect_on_launch';

  /// Ключ автоподключения VPN при входе в недоверенный Wi-Fi.
  static const String autoConnectUntrustedWifiStorageKey =
      'fetu.settings.auto_connect_untrusted_wifi';

  /// Ключ режима «в сотовой сети только скрытный TCP-канал».
  static const String cellularStealthOnlyStorageKey =
      'fetu.settings.cellular_stealth_only';

  /// Ключ туннелирования IPv6-трафика через VPN (`prefer_ipv4` vs `ipv4_only`).
  static const String ipv6EnabledStorageKey = 'fetu.settings.ipv6_enabled';

  /// Ключ хранения настроек режима «Строгая изоляция» (Lockdown).
  static const String strictIsolationStorageKey =
      'fetu.settings.strict_isolation';

  /// Момент публикации (UTC) последнего принятого подписанного манифеста:
  /// защита от отката к старому `released_at`.
  static const String updateSeenReleasedAtStorageKey =
      'fetu.settings.update_seen_released_at';

  /// Время (UTC) последней успешной проверки обновлений приложения.
  static const String updateLastCheckedAtStorageKey =
      'fetu.settings.update_last_checked_at';

  /// Версия обновления, уведомление о которой пользователь отложил («Позже»).
  static const String updateDismissedVersionStorageKey =
      'fetu.settings.update_dismissed_version';
}
