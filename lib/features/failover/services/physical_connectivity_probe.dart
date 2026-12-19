/// Трёхслойная проверка «жив ли интернет» в обход активного туннеля.
library;

import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/failover/models/probe_point.dart';

/// TCP-зонд одной точки в обход туннеля.
///
/// `true` — соединение установлено, `false` — точка не ответила,
/// `null` — зонд выполнить не удалось (платформа не умеет обходить TUN,
/// DNS не ответил или не разрешил имя).
typedef PointTcpProbe = Future<bool?> Function(
  ProbePoint point,
  Duration timeout,
);

/// Состояние физической сети по данным ОС, без отправки пакетов.
///
/// `true` — ОС подтвердила интернет на не-VPN сети, `false` — такой сети нет
/// вовсе, `null` — сеть есть, но выход не подтверждён, либо узнать не удалось.
typedef SystemInternetStateProbe = Future<bool?> Function();

/// Требует ли физическая сеть авторизации на портале (по данным ОС).
typedef CaptivePortalCheck = Future<bool> Function();

/// Отвечает на вопрос «есть ли у пользователя интернет», не полагаясь на один
/// адрес: блокировка одной точки больше не выглядит как «интернета нет».
///
/// Слои по порядку (решение владельца 2026-12-09):
/// 1. независимые сетевые точки — разные операторы и страны;
/// 2. состояние ОС Android на физической не-VPN сети;
/// 3. своя точка владельца подписки.
///
/// Следующий слой опрашивается, только если предыдущий не подтвердил интернет.
class PhysicalConnectivityProbe {
  /// Создаёт проверку.
  PhysicalConnectivityProbe({
    required PointTcpProbe probePoint,
    required SystemInternetStateProbe systemState,
    CaptivePortalCheck? captivePortal,
    List<ProbePoint> Function()? providerPoints,
    List<ProbePoint> networkPoints = FailoverConstants.referenceProbePoints,
    Duration timeout = FailoverConstants.bypassProbeTimeout,
    Duration systemTimeout = FailoverConstants.systemStateTimeout,
  })  : _probePoint = probePoint,
        _systemState = systemState,
        _captivePortal = captivePortal,
        _providerPoints = providerPoints ?? (() => const <ProbePoint>[]),
        _networkPoints = networkPoints,
        _timeout = timeout,
        _systemTimeout = systemTimeout;

  final PointTcpProbe _probePoint;
  final SystemInternetStateProbe _systemState;
  final CaptivePortalCheck? _captivePortal;
  final List<ProbePoint> Function() _providerPoints;
  final List<ProbePoint> _networkPoints;
  final Duration _timeout;
  final Duration _systemTimeout;

  /// Итог проверки.
  ///
  /// `true` — интернет есть (хотя бы один слой подтвердил);
  /// `false` — интернета нет: ОС не видит физической сети, либо не ответила
  /// ни одна независимая точка, либо сеть требует авторизации на портале —
  /// туннель не рвём;
  /// `null` — ни один слой не смог ничего измерить.
  ///
  /// Слои идут по порядку, но отрицательный ответ ОС не отменяет точку
  /// владельца: реальное TCP-соединение — более надёжное свидетельство, чем
  /// флаги системы. Точка владельца может только подтвердить интернет, но не
  /// опровергнуть: её недоступность означает лишь, что домен заблокирован или
  /// панель провайдера лежит.
  ///
  /// [timeout] — время на одну точку; `null` — значение из конструктора.
  Future<bool?> check({Duration? timeout}) async {
    final pointTimeout = timeout ?? _timeout;
    // Портал авторизации перехватывает любые TCP-соединения: ответ точки не
    // означает интернет. До входа в сеть интернета нет — туннель не рвём,
    // порталом занимается CaptivePortalCoordinator.
    if (await _readCaptivePortal()) return false;

    final network = await _probeAny(_networkPoints, pointTimeout);
    if (network == true) return true;

    final system = await _readSystemState();
    if (system == true) return true;

    final provider = await _probeAny(_readProviderPoints(), pointTimeout);
    if (provider == true) return true;

    if (system == false || network == false) return false;
    return null;
  }

  /// Опрашивает произвольную группу точек в обход туннеля (для детектора
  /// ограничений оператора): `true` — ответила хотя бы одна, `false` — ни одна,
  /// `null` — измерить не удалось.
  Future<bool?> probeGroup(List<ProbePoint> points, {Duration? timeout}) =>
      _probeAny(points, timeout ?? _timeout);

  /// Требует ли физическая сеть входа на портале (по данным ОС).
  Future<bool> isBehindCaptivePortal() => _readCaptivePortal();

  /// Опрашивает точки параллельно и возвращает ответ первой.
  ///
  /// `false` — ни одна не ответила, но хотя бы одна попытка была настоящей;
  /// `null` — ни одной определённой попытки (платформа не умеет обходить TUN,
  /// DNS не ответил).
  ///
  /// Остальные зонды не отменяются и дожидаются ответа в фоне (не дольше
  /// общего предела) — их результат уже никому не нужен.
  Future<bool?> _probeAny(List<ProbePoint> points, Duration timeout) async {
    if (points.isEmpty) return null;
    final completer = Completer<bool?>();
    var remaining = points.length;
    var anyAnswered = false;
    for (final point in points) {
      unawaited(
        _probeOne(point, timeout).then((result) {
          if (result == true) {
            if (!completer.isCompleted) completer.complete(true);
            return;
          }
          if (result == false) anyAnswered = true;
        }).whenComplete(() {
          remaining--;
          if (remaining == 0 && !completer.isCompleted) {
            completer.complete(anyAnswered ? false : null);
          }
        }),
      );
    }
    return completer.future;
  }

  /// Зонд одной точки с общим пределом времени.
  Future<bool?> _probeOne(ProbePoint point, Duration timeout) =>
      _runBounded<bool?>(
        () => _probePoint(point, timeout),
        timeout * FailoverConstants.probeDeadlineFactor,
      );

  Future<bool?> _readSystemState() =>
      _runBounded<bool?>(_systemState, _systemTimeout);

  Future<bool> _readCaptivePortal() async {
    final check = _captivePortal;
    if (check == null) return false;
    return await _runBounded<bool>(check, _systemTimeout) ?? false;
  }

  List<ProbePoint> _readProviderPoints() {
    try {
      return _providerPoints();
    } catch (_) {
      return const <ProbePoint>[];
    }
  }

  /// Выполняет [action] с пределом времени: опоздавший или упавший ответ — `null`.
  ///
  /// Предел — через свой `Completer` + `Timer`, а не `Future.timeout`: у
  /// `timeout` тип `onTimeout` выводится из типа future **во время
  /// выполнения**. Зонд, отдающий `Future<bool>` (а не `Future<bool?>`), с
  /// `onTimeout: () => null` падает с ошибкой типа сразу при вызове — и
  /// `catch` молча превращал любой его ответ в «не знаю»: проверка всегда
  /// считала, что измерить не удалось.
  Future<T?> _runBounded<T>(Future<T> Function() action, Duration limit) {
    final completer = Completer<T?>();
    final guard = Timer(limit, () {
      if (!completer.isCompleted) completer.complete(null);
    });
    unawaited(
      Future<T>.sync(action).then(
        (result) {
          if (!completer.isCompleted) completer.complete(result);
        },
        onError: (Object _) {
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    return completer.future.whenComplete(guard.cancel);
  }
}
