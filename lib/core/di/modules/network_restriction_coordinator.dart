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
  Future<NetworkRestriction>? _preflightInFlight;
  String? _preflightInFlightKey;
  String? _preflightKey;
  DateTime? _preflightAt;
  NetworkRestriction? _preflightResult;
  int _preflightGeneration = 0;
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
  /// Результат кэшируется по отпечатку сети, а параллельные вызовы для одной
  /// сети делят один запрос (single-flight). Кратковременный `unknown`
  /// (таймаут) не затирает уже подтверждённое ограничение той же сети.
  Future<NetworkRestriction> preflight({
    String? cacheKey,
    Duration ttl = const Duration(minutes: 2),
  }) {
    final now = DateTime.now();
    if (cacheKey != null &&
        cacheKey == _preflightKey &&
        _preflightAt != null &&
        now.difference(_preflightAt!) < ttl &&
        _preflightResult != null) {
      return Future<NetworkRestriction>.value(_preflightResult!);
    }
    final inFlight = _preflightInFlight;
    if (inFlight != null && _preflightInFlightKey == cacheKey) {
      return inFlight;
    }
    final generation = ++_preflightGeneration;
    final future = _detector.assess(confirmWhitelist: false).then((result) {
      // Устаревший ответ старой сети не должен затирать кэш новой.
      if (generation != _preflightGeneration) return result;
      final keepPrevious = result == NetworkRestriction.unknown &&
          cacheKey != null &&
          cacheKey == _preflightKey &&
          _preflightResult != null &&
          _preflightResult != NetworkRestriction.none &&
          _preflightResult != NetworkRestriction.unknown;
      if (keepPrevious) return _preflightResult!;
      _preflightKey = cacheKey;
      _preflightAt = DateTime.now();
      _preflightResult = result;
      return result;
    });
    _preflightInFlight = future;
    _preflightInFlightKey = cacheKey;
    void clearInFlight() {
      if (identical(_preflightInFlight, future)) {
        _preflightInFlight = null;
        _preflightInFlightKey = null;
      }
    }

    future.then<void>(
      (_) => clearInFlight(),
      onError: (Object _) => clearInFlight(),
    );
    return future;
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
