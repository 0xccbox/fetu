/// Контроллер автозапуска приложения при входе в ОС (Windows / Linux / macOS).
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/desktop_shell_channel.dart';

/// Управляет состоянием автозапуска на настольных платформах.
class DesktopAutostartController extends ChangeNotifier {
  /// Создаёт контроллер поверх [DesktopShellChannel].
  DesktopAutostartController({required DesktopShellChannel shell})
      : _shell = shell;

  final DesktopShellChannel _shell;
  bool _enabled = false;
  bool _busy = false;
  bool _disposed = false;
  int _opSeq = 0;

  /// Включён ли автозапуск при входе в систему.
  bool get isEnabled => _enabled;

  /// Выполняется ли чтение или запись системной настройки.
  bool get isBusy => _busy;

  /// Перечитывает состояние автозапуска из ОС.
  Future<void> refresh() async {
    if (_disposed || _busy) return;
    final seq = ++_opSeq;
    final enabled = await _shell.isAutostartEnabled();
    if (_disposed || seq != _opSeq || _busy || enabled == _enabled) return;
    _enabled = enabled;
    notifyListeners();
  }

  /// Включает или отключает автозапуск в ОС.
  Future<bool> setEnabled(bool value) async {
    if (_busy || _disposed) return false;
    final seq = ++_opSeq;
    _busy = true;
    notifyListeners();
    try {
      final ok = await _shell.setAutostartEnabled(value);
      final actual = await _shell.isAutostartEnabled();
      if (!_disposed && seq == _opSeq) {
        _enabled = actual;
      }
      return ok;
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
