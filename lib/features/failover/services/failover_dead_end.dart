/// Эскалация «тихой смерти сервера» — наблюдатель за исчерпанием каналов.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

/// Держит окно подтверждения и одноразовость эскалации «все каналы мертвы».
///
/// Когда failover исчерпал протоколы и резервные каскады, оркестратор раньше
/// молча возвращался: здоровье застревало в `failed`, а UI оставался
/// зелёным при мёртвом канале. Наблюдатель:
/// - ждёт окно подтверждения — канал может ожить (кратковременная просадка);
/// - сверяет текущее здоровье и двухслойную канарейку: узел в обход туннеля,
///   затем независимый хост («есть ли интернет вообще»);
/// - без физического интернета эскалацию откладывает — утечки невозможны,
///   туннель не рвём;
/// - эскалирует один раз до сброса ([reset] — новая сессия или возврат сети).
class FailoverDeadEndWatcher {
  /// Создаёт наблюдателя.
  FailoverDeadEndWatcher({
    required Duration window,
    required bool Function() isSessionActive,
    required bool Function() isNetworkUnavailable,
    required bool Function() healthStillFailed,
    required Future<bool?> Function() probeNodeBypass,
    required Future<bool?> Function() probeReferenceConnectivity,
    required Future<void> Function() onEscalate,
  })  : _window = window,
        _isSessionActive = isSessionActive,
        _isNetworkUnavailable = isNetworkUnavailable,
        _healthStillFailed = healthStillFailed,
        _probeNodeBypass = probeNodeBypass,
        _probeReferenceConnectivity = probeReferenceConnectivity,
        _onEscalate = onEscalate;

  final Duration _window;
  final bool Function() _isSessionActive;
  final bool Function() _isNetworkUnavailable;
  final bool Function() _healthStillFailed;
  final Future<bool?> Function() _probeNodeBypass;
  final Future<bool?> Function() _probeReferenceConnectivity;
  final Future<void> Function() _onEscalate;

  Timer? _timer;
  bool _handled = false;

  /// Была ли эскалация уже выполнена (до сброса повторной не будет).
  bool get isHandled => _handled;

  /// Планирует эскалацию после окна подтверждения.
  ///
  /// Повторные исчерпания во время уже идущего окна его НЕ продлевают:
  /// иначе мигающее здоровье (failed ↔ degraded) откладывало бы
  /// эскалацию неограниченно долго.
  void schedule() {
    if (_handled || _timer != null) return;
    _timer = Timer(_window, () => unawaited(_handle()));
    if (kDebugMode) {
      debugPrint(
        '[FailoverOrchestrator] Каналы исчерпаны — окно подтверждения '
        '${_window.inMilliseconds} мс',
      );
    }
  }

  Future<void> _handle() async {
    _timer = null;
    if (_handled || !_isSessionActive()) return;
    if (_isNetworkUnavailable()) return;
    // Зонд мог отстать от реальности: сверяем текущее здоровье.
    if (!_healthStillFailed()) {
      _logRecovery();
      return;
    }

    // Второй слой канарейки: доступен ли сам узел в обход туннеля.
    final nodeReachable = await _probeNodeBypass();
    if (!_isSessionActive()) return;
    if (nodeReachable != true) {
      // Узел не отвечает и в обход туннеля: возможно, интернета нет вообще —
      // тогда утечки невозможны и туннель рвать нельзя, ждём возврата сети.
      final internetUp = await _probeReferenceConnectivity();
      if (!_isSessionActive()) return;
      if (internetUp == false) {
        if (kDebugMode) {
          debugPrint('[FailoverOrchestrator] Физического интернета нет — ждём');
        }
        schedule();
        return;
      }
    }

    // Зонды шли секунды — канал мог ожить за это время (гонка с
    // восстановлением): переспрашиваем здоровье перед решением, иначе
    // рванём живую сессию.
    if (!_healthStillFailed()) {
      _logRecovery();
      return;
    }

    _handled = true;
    try {
      if (kDebugMode) {
        debugPrint('[FailoverOrchestrator] Все каналы узла мертвы — эскалация');
      }
      await _onEscalate();
    } catch (_) {
      // Ошибка обработчика не должна возвращать «тихую смерть» навсегда:
      // сбрасываем одноразовость и попробуем снова в новом окне.
      _handled = false;
      schedule();
    }
  }

  void _logRecovery() {
    if (kDebugMode) {
      debugPrint('[FailoverOrchestrator] Канал восстановился — отмена');
    }
  }

  /// Отменяет запланированную эскалацию (канал ожил или переключился).
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Разрешает новую эскалацию: новая сессия или возврат физической сети.
  void reset() {
    cancel();
    _handled = false;
  }

  /// Освобождает ресурсы.
  void dispose() => cancel();
}
