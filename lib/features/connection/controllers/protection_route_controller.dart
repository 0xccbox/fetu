/// Контроллер проверки выходного адреса для экрана «Маршрут защиты».
///
/// Зонд запускается только по действию пользователя (открытие экрана или
/// нажатие «Проверить выход») и привязан к ключу активного соединения:
/// результаты от прежнего сервера или канала не показываются.
library;

import 'package:flutter/foundation.dart';

import '../models/exit_network_identity.dart';
import '../services/exit_ip_probe.dart';

/// Хранит последний результат проверки выхода и состояние зонда.
class ProtectionRouteController extends ChangeNotifier {
  /// Создаёт контроллер с заданным зондом.
  ProtectionRouteController({required ExitIpProbe exitProbe})
      : _exitProbe = exitProbe;

  final ExitIpProbe _exitProbe;
  String? _key;
  ExitNetworkIdentity? _exit;
  bool _checking = false;
  bool _failed = false;
  DateTime? _checkedAt;
  int _request = 0;
  bool _disposed = false;

  /// Ключ соединения, к которому относится последняя проверка.
  String? get key => _key;

  /// Идёт ли проверка выхода.
  bool get isChecking => _checking;

  /// Завершилась ли последняя проверка ошибкой.
  bool get failed => _failed;

  /// Время последней завершённой проверки.
  DateTime? get checkedAt => _checkedAt;

  /// Результат проверки для соединения [key] (null — ещё не проверялось).
  ExitNetworkIdentity? exitFor(String key) => _key == key ? _exit : null;

  /// Идёт ли проверка именно для соединения [key].
  bool isCheckingFor(String key) => _key == key && _checking;

  /// Завершилась ли ошибкой проверка именно для соединения [key].
  bool failedFor(String key) => _key == key && _failed;

  /// Время проверки для соединения [key].
  DateTime? checkedAtFor(String key) => _key == key ? _checkedAt : null;

  /// Запускает проверку выходного адреса через активный туннель.
  ///
  /// Повторный вызов отменяет предыдущую незавершённую проверку: её результат
  /// устаревает и не попадёт в UI.
  Future<void> checkExit(String key) async {
    if (_disposed) return;
    final request = ++_request;
    _key = key;
    _exit = null;
    _checking = true;
    _failed = false;
    _checkedAt = null;
    notifyListeners();

    ExitNetworkIdentity? identity;
    try {
      identity = await _exitProbe.probe();
    } on Object {
      identity = null;
    }
    if (_disposed || request != _request || _key != key) return;

    _checking = false;
    _exit = identity;
    _failed = identity == null;
    _checkedAt = DateTime.now();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    super.dispose();
  }
}
