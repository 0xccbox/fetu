/// Код ошибки операции подключения (для локализации в UI).
///
/// Контроллер выставляет код; UI переводит его в сообщение
/// через `AppLocalizations` (AGENTS.md, правило 14). Сырой текст
/// остаётся только в debug-логах.
library;

import '../../../core/constants/diagnostics_constants.dart';

enum ConnectionError {
  /// Узел подключения не указан.
  nodeMissing,

  /// Подключение не удалось.
  connectFailed,

  /// Не удалось переключить активный узел или протокол.
  switchFailed,

  /// В сборке отсутствует нативное ядро VPN.
  coreUnavailable,

  /// Файлы ядра не совпали с доверенной сборкой.
  coreIntegrityFailed,

  /// Выбранный DNS-адрес не поддерживается текущим ядром.
  dnsUnsupported,

  /// Выбранное вручную ядро не поддерживает текущие правила маршрутизации.
  rulesUnsupported,

  /// Для сетевого адаптера нужны права администратора (Windows).
  elevationRequired,

  /// Отключение не удалось.
  disconnectFailed,

  /// Сеть заблокирована Kill Switch из-за сбоя или разрыва VPN.
  killSwitchActive,

  /// Платформа не подтвердила блокировку сети.
  killSwitchUnavailable,

  /// Все каналы текущего сервера перестали пропускать трафик посреди сессии.
  channelsExhausted,

  /// Оператор пропускает только часть сайтов («белые списки»): подключение
  /// не удалось не по вине Fetu. Выставляется только в интерфейсе по выводу
  /// `NetworkRestrictionCoordinator`, в нативном слое такого кода нет.
  operatorRestricted;

  /// Код ошибки по сообщению нативного слоя (`null` — сообщения нет).
  ///
  /// Сообщения — устойчивые wire-коды (никаких текстов ядра).
  static ConnectionError? fromNativeCode(String? message) => switch (message) {
        'VPN_CORE_UNAVAILABLE' => ConnectionError.coreUnavailable,
        DiagnosticsConstants.windowsCoreIntegrityError =>
          ConnectionError.coreIntegrityFailed,
        'VPN_ELEVATION_REQUIRED' => ConnectionError.elevationRequired,
        'KILL_SWITCH_ACTIVE' ||
        'kill_switch_active' =>
          ConnectionError.killSwitchActive,
        DiagnosticsConstants.killSwitchUnavailableError =>
          ConnectionError.killSwitchUnavailable,
        DiagnosticsConstants.channelsExhaustedError =>
          ConnectionError.channelsExhausted,
        _ => null,
      };
}
