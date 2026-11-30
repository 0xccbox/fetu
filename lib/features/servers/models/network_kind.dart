/// Тип сетевого подключения (Wi-Fi, сотовая сеть, проводная сеть и др.).
library;

/// Категория активного физического сетевого интерфейса.
enum NetworkKind {
  /// Беспроводная локальная сеть (Wi-Fi).
  wifi,

  /// Сотовая мобильная сеть (LTE, 5G, 3G).
  cellular,

  /// Проводной Ethernet.
  ethernet,

  /// Другой тип (VPN, Bluetooth tethering и т.п.).
  other,

  /// Нет сетевого подключения.
  none;

  /// Является ли сеть сотовой связью.
  bool get isCellular => this == NetworkKind.cellular;

  /// Является ли сеть Wi-Fi подключением.
  bool get isWifi => this == NetworkKind.wifi;

  /// Имеется ли физическое подключение.
  bool get isConnected => this != NetworkKind.none;

  /// Сериализуемое имя для JSON и логов.
  String get wireName => switch (this) {
        NetworkKind.wifi => 'wifi',
        NetworkKind.cellular => 'cellular',
        NetworkKind.ethernet => 'ethernet',
        NetworkKind.other => 'other',
        NetworkKind.none => 'none',
      };

  /// Восстанавливает тип из строки.
  static NetworkKind fromName(String? raw) =>
      switch (raw?.trim().toLowerCase()) {
        'wifi' => NetworkKind.wifi,
        'cellular' || 'mobile' || 'cell' => NetworkKind.cellular,
        'ethernet' || 'eth' => NetworkKind.ethernet,
        'other' => NetworkKind.other,
        _ => NetworkKind.none,
      };
}
