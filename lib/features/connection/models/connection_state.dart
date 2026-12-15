/// Состояние VPN-подключения.
///
/// Используется для отображения текущего статуса в UI.
enum ConnectionState {
  /// Отключено
  disconnected,

  /// Подключение в процессе
  connecting,

  /// Успешно подключено
  connected,

  /// Отключение в процессе
  disconnecting,

  /// Ошибка подключения
  error;

  /// Проверка, находится ли подключение в активном состоянии
  bool get isActive => this == ConnectionState.connected;

  /// Проверка, находится ли подключение в процессе изменения
  bool get isTransitioning =>
      this == ConnectionState.connecting ||
      this == ConnectionState.disconnecting;

  /// Есть ли сессия туннеля: подключена или сейчас меняется.
  ///
  /// «Отключено» и «ошибка» — сессии нет: прошлый выбор ядра не выдаётся
  /// за факт текущего подключения.
  bool get hasSession => isActive || isTransitioning;
}

/// Причина доступности или недоступности системного Kill Switch.
enum KillSwitchAvailability {
  /// Системная блокировка доступна (нативная или через службу Windows).
  supported,

  /// Windows работает без службы — нужна переустановка «Для всех пользователей».
  needsServiceInstall,

  /// Служба VPN на Windows установлена, но сейчас не отвечает.
  serviceUnavailable,

  /// Текущая ОС/служба не поддерживает блокировку трафика после сбоя.
  unsupportedPlatform,
}
