/// Константы фичи настроек (AGENTS.md, правило 12: без magic numbers).
abstract final class SettingsConstants {
  /// Ключ хранения выбранного режима интерфейса.
  static const String uiModeStorageKey = 'fetu.settings.ui_experience_mode';

  /// Ключ флага «подсказка про тап по серверу уже показана».
  static const String connectHintSeenStorageKey =
      'fetu.settings.connect_hint_seen';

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

  /// Ключ авто-паузы VPN при обнаружении Captive Portal (отельный/кафе Wi-Fi).
  static const String captiveAutoPauseStorageKey =
      'fetu.settings.captive_auto_pause';

  /// Значение режима «простой» в хранилище.
  static const String simpleModeValue = 'simple';

  /// Значение режима «расширенный» в хранилище.
  static const String advancedModeValue = 'advanced';
}
