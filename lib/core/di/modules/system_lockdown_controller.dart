/// Статус системной блокировки Android (Always-on VPN) для настроек.
library;

import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:flutter/foundation.dart';

/// Честный ответ на вопрос «переживает ли защита убийство приложения».
///
/// Сама блокировка включается только пользователем в настройках Android —
/// приложение читает статус, открывает нужный экран и предупреждает о
/// конфликте с правилами «приложение напрямую».
class SystemLockdownController extends ChangeNotifier {
  /// Создаёт контроллер.
  ///
  /// [appBypassConflict] — конфликтуют ли правила «приложение напрямую»
  /// с системной блокировкой на текущем ядре туннеля.
  SystemLockdownController({
    VpnMethodChannel? channel,
    bool Function()? appBypassConflict,
  })  : _channel = channel ?? defaultVpnChannel(),
        _appBypassConflict = appBypassConflict ?? (() => false);

  final VpnMethodChannel? _channel;
  final bool Function() _appBypassConflict;

  VpnLockdownState? _state;

  /// Последний прочитанный статус; `null` — платформа без такого понятия
  /// (настольные ОС) или статус ещё не читался ([refresh]).
  VpnLockdownState? get state => _state;

  /// Конфликтует ли блокировка с правилами «приложение напрямую».
  ///
  /// На ядре shoes такие правила применяет ОС (приложение идёт мимо VPN),
  /// и под блокировкой эти приложения теряют интернет; у sing-box правила
  /// живут внутри туннеля и конфликтуют меньше.
  bool get breaksAppBypass => _appBypassConflict();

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
