/// Секундный тикер метрик подключения для контроллера подключения.
library;

import 'dart:async';

/// Опрашивает метрики раз в секунду только при активной сессии и слушателе.
///
/// Без экрана (свёрнутое приложение, выключенный экран) таймер остановлен
/// и не будит цикл событий впустую.
class ConnectionMetricsTicker {
  /// Создаёт тикер с проверкой сессии и подписчиков UI.
  ConnectionMetricsTicker({
    required bool Function() isActive,
    required bool Function() hasListeners,
    required void Function() onTick,
  })  : _isActive = isActive,
        _hasListeners = hasListeners,
        _onTick = onTick;

  final bool Function() _isActive;
  final bool Function() _hasListeners;
  final void Function() _onTick;
  Timer? _timer;

  /// Идёт ли сейчас фоновый опрос метрик.
  bool get isRunning => _timer != null;

  /// Запускает или останавливает таймер под текущее состояние.
  void sync() {
    if (_isActive() && _hasListeners()) {
      _start();
    } else {
      stop();
    }
  }

  void _start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isActive() && _hasListeners()) {
        _onTick();
      } else {
        stop();
      }
    });
  }

  /// Останавливает опрос метрик.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
