/// Определяет, ограничил ли оператор доступ к зарубежным сайтам.
library;

import 'dart:async';
import 'dart:io';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/failover/models/network_restriction.dart';
import 'package:fetu/features/failover/models/probe_point.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';

/// Активный TLS-зонд одной точки: рукопожатие с заданным SNI в обход TUN.
typedef ForeignTlsProbe = Future<bool?> Function(
  ProbePoint point,
  Duration timeout,
);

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
    ForeignTlsProbe? tlsProbe,
  })  : _probe = probe,
        _domestic = domesticPoints,
        _foreign = foreignPoints,
        _confirmDelay = confirmDelay,
        _wait = wait ?? Future<void>.delayed,
        _tlsProbe = tlsProbe;

  final PhysicalConnectivityProbe _probe;
  final List<ProbePoint> _domestic;
  final List<ProbePoint> _foreign;
  final Duration _confirmDelay;
  final Future<void> Function(Duration delay) _wait;
  final ForeignTlsProbe? _tlsProbe;

  /// Оценивает сеть. «Белый список» объявляется только после двух замеров
  /// подряд с паузой между ними; любой другой исход второго замера побеждает.
  Future<NetworkRestriction> assess({bool confirmWhitelist = true}) async {
    final first = await _measure();
    if (first != NetworkRestriction.operatorWhitelist || !confirmWhitelist) {
      return first;
    }
    await _wait(_confirmDelay);
    return _measure();
  }

  /// Активное TLS-рукопожатие к зарубежной точке (SNI известного сервиса).
  ///
  /// TCP-соединение устанавливается по IP, поэтому вердикт отличает «порт
  /// закрыт/адрес заблокирован» от «TCP проходит, а TLS с SNI рвётся».
  static Future<bool?> defaultTlsProbe(
    ProbePoint point,
    Duration timeout,
  ) async {
    final sni = _sniForHost(point.host);
    final Socket socket;
    try {
      socket = await Socket.connect(point.host, point.port, timeout: timeout);
    } catch (_) {
      return null;
    }
    try {
      final secure =
          await SecureSocket.secure(socket, host: sni).timeout(timeout);
      await secure.close();
      return true;
    } catch (_) {
      socket.destroy();
      return false;
    }
  }

  static String _sniForHost(String host) => switch (host) {
        '1.1.1.1' => 'cloudflare-dns.com',
        '8.8.8.8' => 'dns.google',
        '9.9.9.9' => 'dns.quad9.net',
        '208.67.222.222' => 'dns.opendns.com',
        _ => host,
      };

  Future<bool?> _probeTlsGroup() async {
    final probe = _tlsProbe;
    if (probe == null || _foreign.isEmpty) return null;
    final results = await Future.wait<bool?>([
      for (final point in _foreign) _probeTlsOne(probe, point),
    ]);
    var anyFailed = false;
    for (final result in results) {
      if (result == true) return true;
      if (result == false) anyFailed = true;
    }
    return anyFailed ? false : null;
  }

  Future<bool?> _probeTlsOne(ForeignTlsProbe probe, ProbePoint point) {
    final completer = Completer<bool?>();
    final guard = Timer(
      FailoverConstants.bypassProbeTimeout *
          FailoverConstants.probeDeadlineFactor,
      () {
        if (!completer.isCompleted) completer.complete(null);
      },
    );
    unawaited(
      Future<bool?>.sync(
        () => probe(point, FailoverConstants.bypassProbeTimeout),
      ).then(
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
    if (foreign == true) {
      if (_tlsProbe != null) {
        final tls = await _probeTlsGroup();
        // TCP прошёл, но TLS с SNI не поднялся: DPI режет рукопожатие.
        if (tls == false) return NetworkRestriction.dpiFiltering;
      }
      return NetworkRestriction.none;
    }
    if (foreign == false && domestic == true) {
      return NetworkRestriction.operatorWhitelist;
    }
    if (foreign == false && domestic == false) {
      return NetworkRestriction.noInternet;
    }
    return NetworkRestriction.unknown;
  }
}
