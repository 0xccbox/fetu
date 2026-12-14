/// Статус системной блокировки Android (Always-on VPN) для настроек.
library;

import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:flutter/foundation.dart';

/// Честный ответ на вопрос «переживает ли защита убийство приложения».
///
/// Сама блокировка включается только пользователем в настройках Android —
/// приложение читает статус и открывает нужный экран.
class SystemLockdownController extends ChangeNotifier {
  /// Создаёт контроллер.
  SystemLockdownController({VpnMethodChannel? channel})
      : _channel = channel ?? defaultVpnChannel();

  final VpnMethodChannel? _channel;

  VpnLockdownState? _state;

  /// Последний прочитанный статус; `null` — платформа без такого понятия
  /// (настольные ОС) или статус ещё не читался ([refresh]).
  VpnLockdownState? get state => _state;

  /// Перечитывает статус блокировки (меняется только в настройках Android).
  Future<void> refresh() async {
    final state = await _channel?.getSystemVpnLockdown();
    if (_state == state) return;
    _state = state;
    notifyListeners();
  }

  /// Проверяет, блокирует ли Android подключения без Fetu в текущем профиле.
  Future<bool> isLockdownEnabled() async {
    await refresh();
    return _state?.lockdown == true;
  }

  /// Переносит отключение в системные настройки, пока Android блокирует сеть без VPN.
  Future<bool> handleLockedDisconnect() async {
    await refresh();
    final state = _state;
    if (state == null || !state.alwaysOn || !state.lockdown) return false;
    await openSettings();
    return true;
  }

  /// Открывает системные настройки VPN; `false` — не удалось.
  Future<bool> openSettings() async =>
      await _channel?.openVpnSettings() ?? false;

  /// Освобождает ресурсы.
  @override
  void dispose() {
    _state = null;
    super.dispose();
  }
}
