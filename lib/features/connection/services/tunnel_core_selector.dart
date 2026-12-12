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

  /// Ядро, которое выбрал пользователь, а без выбора — платформа.
  ///
  /// Доступность не учитывается: в отличие от [current], здесь видно, что
  /// хотели shoes там, где его нет (это нужно журналу выбора ядра).
  static TunnelCore get requestedCore =>
      overrideProvider?.call() ?? TunnelCore.platformDefault;

  /// Ядро для следующего подключения.
  static TunnelCore get current =>
      TunnelCore.isSupportedPlatform && (availabilityProvider?.call() ?? false)
          ? requestedCore
          : defaultCore;

  /// Выбрал ли пользователь ядро явно.
  ///
  /// Явный выбор не подменяется запасным sing-box: shoes получает только те
  /// узлы и правила, которые умеет, а остальные остаются недоступными.
  static bool get hasExplicitChoice => overrideProvider?.call() != null;

  /// Закрепил ли пользователь shoes вручную.
  ///
  /// Тогда правила, которых shoes не умеет, не заработают и после
  /// переподключения: ядро выберется то же. Без явного выбора переподключение
  /// уйдёт на sing-box, и правило начнёт действовать.
  static bool get pinsShoes => hasExplicitChoice && current == TunnelCore.shoes;
}
