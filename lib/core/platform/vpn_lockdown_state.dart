/// Состояние системной защиты «Always-on VPN» (Android).
library;

import 'package:flutter/foundation.dart';

/// Что сказала система Android о постоянном VPN.
@immutable
class VpnLockdownState {
  /// Создаёт снимок состояния.
  const VpnLockdownState({required this.alwaysOn, required this.lockdown});

  /// Включён ли «Постоянный VPN»: система сама перезапускает службу
  /// после смерти процесса и перезагрузки.
  final bool alwaysOn;

  /// Включена ли «Блокировка подключений без VPN»: трафик вне туннеля
  /// запрещён на уровне ОС и переживает убийство процесса приложения.
  final bool lockdown;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VpnLockdownState &&
          other.alwaysOn == alwaysOn &&
          other.lockdown == lockdown;

  @override
  int get hashCode => Object.hash(alwaysOn, lockdown);
}
