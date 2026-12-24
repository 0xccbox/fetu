/// Координатор «оператор ограничил доступ»: запускает детектор при сбое.
library;

import 'dart:async';

import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/services/network_restriction_detector.dart';
import 'package:flutter/foundation.dart';

/// Держит последний вывод детектора для интерфейса.
///
/// Детектор запускается только когда подключение перешло в ошибку (и по
/// явной просьбе, например из «Починить») — не по таймеру. Любое другое
/// состояние туннеля сбрасывает вывод: он описывает ту сеть, в которой
/// случился сбой. Туннель координатор не трогает.
class NetworkRestrictionCoordinator extends ChangeNotifier {
  /// Создаёт координатор поверх потока состояний туннеля.
  NetworkRestrictionCoordinator({
    required NetworkRestrictionDetector detector,
    required Stream<ConnectionState> states,
    required ConnectionState Function() currentState,
  }) : _detector = detector {
    _subscription = states.listen(_onState);
    if (currentState() == ConnectionState.error) unawaited(assess());
  }

  final NetworkRestrictionDetector _detector;
  late final StreamSubscription<ConnectionState> _subscription;

  NetworkRestriction _restriction = NetworkRestriction.none;
  Future<NetworkRestriction>? _running;
  String? _preflightKey;
  DateTime? _preflightAt;
  NetworkRestriction? _preflightResult;
  int _generation = 0;
  bool _disposed = false;

  /// Последний вывод о сети.
  NetworkRestriction get restriction => _restriction;

  /// Оператор пропускает только часть сайтов (подтверждено двумя замерами).
  bool get isWhitelist => _restriction == NetworkRestriction.operatorWhitelist;

  /// DPI режет TLS-рукопожатие по SNI: помогает стелс/другой канал.
  bool get isDpiFiltering => _restriction == NetworkRestriction.dpiFiltering;

  /// Идёт ли сейчас замер.
  bool get isChecking => _running != null;

  /// Проводит замер; параллельный вызов получает тот же результат.
  Future<NetworkRestriction> assess() {
    final running = _running;
    if (running != null) return running;
    final generation = _generation;
    final future = _detector.assess().then((result) {
      // Состояние туннеля сменилось, пока мерили: вывод устарел.
      if (generation == _generation) _apply(result);
      return result;
    }).whenComplete(() {
      _running = null;
      _notify();
    });
    _running = future;
    _notify();
    return future;
  }

  /// Быстрая предварительная разведка перед подключением без паузы
  /// подтверждения белого списка: нужна только для выбора стартового стелса.
  ///
  /// Результат кэшируется по отпечатку сети, чтобы повторные подключения в
  /// той же сети не ждали сетевых зондов.
  Future<NetworkRestriction> preflight({
    String? cacheKey,
    Duration ttl = const Duration(minutes: 2),
  }) async {
    final now = DateTime.now();
    if (cacheKey != null &&
        cacheKey == _preflightKey &&
        _preflightAt != null &&
        now.difference(_preflightAt!) < ttl &&
        _preflightResult != null) {
      return _preflightResult!;
    }
    final result = await _detector.assess(confirmWhitelist: false);
    _preflightKey = cacheKey;
    _preflightAt = now;
    _preflightResult = result;
    return result;
  }

  void _onState(ConnectionState state) {
    if (state == ConnectionState.error) {
      unawaited(assess());
      return;
    }
    _generation++;
    _apply(NetworkRestriction.none);
  }

  void _apply(NetworkRestriction value) {
    if (_restriction == value) return;
    _restriction = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
