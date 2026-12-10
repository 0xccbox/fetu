/// Единственная точка выбора ядра туннеля.
///
/// sing-box работает по умолчанию. Выбор shoes доступен, когда Android
/// подтвердил загрузку библиотеки или desktop-служба объявила поддержку shoes.
/// Выбор применяется при следующем подключении.
library;

import '../models/tunnel_core.dart';

abstract final class TunnelCoreSelector {
  /// Ядро, если флаг не задан или задан неверно.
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
          ? overrideProvider?.call() ?? defaultCore
          : defaultCore;
}
