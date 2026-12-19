/// Определяет, ограничил ли оператор доступ к зарубежным сайтам.
library;

import 'dart:async';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/models/probe_point.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';

/// Сравнивает отклик российских и зарубежных точек в обход туннеля.
///
/// Туннель по результату не рвётся: детектор только объясняет, что происходит.
/// Запускается по событию (сбой подключения, «Починить»), а не по таймеру —
/// экономит батарею и не создаёт лишних соединений. Адреса точек в журнал не
/// пишутся.
class NetworkRestrictionDetector {
  /// Создаёт детектор.
  NetworkRestrictionDetector({
    required PhysicalConnectivityProbe probe,
    List<ProbePoint> domesticPoints = FailoverConstants.domesticProbePoints,
    List<ProbePoint> foreignPoints = FailoverConstants.foreignProbePoints,
    Duration confirmDelay = FailoverConstants.restrictionConfirmDelay,
    Future<void> Function(Duration delay)? wait,
  })  : _probe = probe,
        _domestic = domesticPoints,
        _foreign = foreignPoints,
        _confirmDelay = confirmDelay,
        _wait = wait ?? Future<void>.delayed;

  final PhysicalConnectivityProbe _probe;
  final List<ProbePoint> _domestic;
  final List<ProbePoint> _foreign;
  final Duration _confirmDelay;
  final Future<void> Function(Duration delay) _wait;

  /// Оценивает сеть. «Белый список» объявляется только после двух замеров
  /// подряд с паузой между ними; любой другой исход второго замера побеждает.
  Future<NetworkRestriction> assess() async {
    final first = await _measure();
    if (first != NetworkRestriction.operatorWhitelist) return first;
    await _wait(_confirmDelay);
    return _measure();
  }

  Future<NetworkRestriction> _measure() async {
    // Портал авторизации перехватывает любые соединения — выводов не делаем.
    if (await _probe.isBehindCaptivePortal()) {
      return NetworkRestriction.unknown;
    }
    final results = await Future.wait<bool?>([
      _probe.probeGroup(_domestic),
      _probe.probeGroup(_foreign),
    ]);
    final domestic = results[0];
    final foreign = results[1];
    if (foreign == true) return NetworkRestriction.none;
    if (foreign == false && domestic == true) {
      return NetworkRestriction.operatorWhitelist;
    }
    if (foreign == false && domestic == false) {
      return NetworkRestriction.noInternet;
    }
    return NetworkRestriction.unknown;
  }
}
