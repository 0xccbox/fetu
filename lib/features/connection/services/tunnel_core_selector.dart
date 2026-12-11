/// Единственная точка выбора ядра туннеля.
///
/// На Windows ядро по умолчанию — shoes, sing-box остаётся запасным. Выбор
/// shoes доступен, когда Android подтвердил загрузку библиотеки или
/// desktop-служба объявила поддержку shoes. Выбор применяется при следующем
/// подключении.
library;

import '../models/tunnel_core.dart';

abstract final class TunnelCoreSelector {
  /// Ядро, если платформа не поддерживает выбор или второе ядро недоступно.
  static const TunnelCore defaultCore = TunnelCore.singBox;

  /// Выбор пользователя из хранилища (`null` — не выбрана).
  ///
  /// Устанавливается в `core/di`; `core/` не импортирует `features/`.
  static TunnelCore? Function()? overrideProvider;

  /// Доступно ли второе ядро на текущем устройстве.
  static bool Function()? availabilityProvider;

  /// Ядро для следующего подключения.
  static TunnelCore get current =>
      TunnelCore.isSupportedPlatform && (availabilityProvider?.call() ?? false)
          ? overrideProvider?.call() ?? TunnelCore.platformDefault
          : defaultCore;

  /// Выбрал ли пользователь ядро явно.
  ///
  /// Явный выбор не подменяется запасным sing-box: shoes получает только те
  /// узлы и правила, которые умеет, а остальные остаются недоступными.
  static bool get hasExplicitChoice => overrideProvider?.call() != null;
}
