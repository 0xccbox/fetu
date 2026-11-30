/// Сервис безопасного определения параметров текущей сети (NetworkProbe).
///
/// Определяет тип сети, обезличенный отпечаток без опасных разрешений геолокации
/// (AGENTS.md, правило 7), безопасный размер MTU и наличие портала авторизации (Captive Portal).
library;

import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:network_info_plus/network_info_plus.dart';

import '../../../core/network/http_connection_pool.dart';
import '../models/network_kind.dart';
import '../models/network_snapshot.dart';

/// Провайдер проверки connectivity_plus.
typedef ConnectivityChecker = Future<List<ConnectivityResult>> Function();

/// Провайдер сетевых интерфейсов устройства.
typedef NetworkInterfacesProvider = Future<List<NetworkInterface>> Function();

/// Провайдер зонда интернет-валидации/портала авторизации.
typedef CaptivePortalProbe = Future<int?> Function(
  String url,
  Duration timeout,
);

/// Сервис определения параметров активной сети.
class NetworkProbeService {
  /// Создаёт сервис проверки сети.
  NetworkProbeService({
    ConnectivityChecker? connectivityChecker,
    NetworkInfo? networkInfo,
    NetworkInterfacesProvider? interfacesProvider,
    CaptivePortalProbe? portalProbe,
  })  : _connectivityChecker = connectivityChecker ?? _defaultConnectivity,
        _networkInfo = networkInfo ?? NetworkInfo(),
        _interfacesProvider = interfacesProvider ?? NetworkInterface.list,
        _portalProbe = portalProbe ?? _defaultPortalProbe;

  final ConnectivityChecker _connectivityChecker;
  final NetworkInfo _networkInfo;
  final NetworkInterfacesProvider _interfacesProvider;
  final CaptivePortalProbe _portalProbe;

  /// Стандартный URL Android/Chrome для быстрой детекции captive portal (HTTP 204).
  static const String captivePortalCheckUrl =
      'http://connectivitycheck.gstatic.com/generate_204';

  /// Замеряет и возвращает текущий снимок сети.
  Future<NetworkSnapshot> probeCurrentNetwork({
    bool checkCaptive = false,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    try {
      final results = await _connectivityChecker();
      if (results.isEmpty || results.contains(ConnectivityResult.none)) {
        return NetworkSnapshot.disconnected(now: timestamp);
      }

      if (results.contains(ConnectivityResult.wifi)) {
        return _probeWifi(timestamp, checkCaptive: checkCaptive);
      }

      if (results.contains(ConnectivityResult.mobile)) {
        return _probeCellular(timestamp, checkCaptive: checkCaptive);
      }

      if (results.contains(ConnectivityResult.ethernet)) {
        return NetworkSnapshot(
          kind: NetworkKind.ethernet,
          fingerprint: 'eth:wired',
          label: 'Проводная сеть',
          isMetered: false,
          suggestedMtu: 1500,
          timestamp: timestamp,
        );
      }

      return NetworkSnapshot(
        kind: NetworkKind.other,
        fingerprint: 'net:other',
        label: 'Другая сеть',
        isMetered: false,
        suggestedMtu: 1420,
        timestamp: timestamp,
      );
    } catch (_) {
      return NetworkSnapshot.disconnected(now: timestamp);
    }
  }

  Future<NetworkSnapshot> _probeWifi(
    DateTime timestamp, {
    required bool checkCaptive,
  }) async {
    String? ssid;
    try {
      final rawSsid = await _networkInfo.getWifiName();
      if (rawSsid != null &&
          rawSsid.isNotEmpty &&
          rawSsid != '<unknown ssid>' &&
          rawSsid != '"<unknown ssid>"') {
        ssid = rawSsid.replaceAll('"', '').trim();
      }
    } catch (_) {}

    // Безопасный отпечаток подсети без ACCESS_FINE_LOCATION:
    // Хешируем подсеть локального адреса (например, 192.168.1.0/24)
    String? subnetHash;
    try {
      final interfaces = await _interfacesProvider();
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (name.contains('wlan') ||
            name.contains('wifi') ||
            name.contains('en0')) {
          for (final addr in iface.addresses) {
            if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
              final parts = addr.address.split('.');
              if (parts.length == 4) {
                // Маскируем последний октет (192.168.1.*)
                final subnet = '${parts[0]}.${parts[1]}.${parts[2]}.0';
                final digest = sha256.convert(utf8.encode(subnet)).toString();
                subnetHash = digest.substring(0, 12);
                break;
              }
            }
          }
        }
        if (subnetHash != null) break;
      }
    } catch (_) {}

    final idPart = ssid != null && ssid.isNotEmpty
        ? 'ssid:${sha256.convert(utf8.encode(ssid)).toString().substring(0, 10)}'
        : (subnetHash != null ? 'sub:$subnetHash' : 'generic');

    final fingerprint = 'wifi:$idPart';
    final label =
        ssid != null && ssid.isNotEmpty ? 'Wi-Fi ($ssid)' : 'Сеть Wi-Fi';

    bool isCaptive = false;
    if (checkCaptive) {
      isCaptive = await _detectCaptivePortal();
    }

    return NetworkSnapshot(
      kind: NetworkKind.wifi,
      fingerprint: fingerprint,
      label: label,
      isMetered: false,
      isCaptivePortal: isCaptive,
      suggestedMtu: 1500,
      timestamp: timestamp,
    );
  }

  Future<NetworkSnapshot> _probeCellular(
    DateTime timestamp, {
    required bool checkCaptive,
  }) async {
    // В сотовых сетях безопасный базовый MTU 1360 для защиты от фрагментации GTP-U
    const cellularMtu = 1360;

    bool isCaptive = false;
    if (checkCaptive) {
      isCaptive = await _detectCaptivePortal();
    }

    return NetworkSnapshot(
      kind: NetworkKind.cellular,
      fingerprint: 'cell:mobile',
      label: 'Мобильный интернет',
      isMetered: true,
      isCaptivePortal: isCaptive,
      suggestedMtu: cellularMtu,
      timestamp: timestamp,
    );
  }

  Future<bool> _detectCaptivePortal() async {
    try {
      final statusCode = await _portalProbe(
        captivePortalCheckUrl,
        const Duration(seconds: 2),
      );
      // HTTP 204 No Content означает свободный прямой доступ в интернет.
      // Коды 200, 302, 301 обычно выдаются порталами авторизации Wi-Fi (редирект на страницу входа).
      if (statusCode != null && statusCode != 204) {
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<ConnectivityResult>> _defaultConnectivity() =>
      Connectivity().checkConnectivity();

  static Future<int?> _defaultPortalProbe(String url, Duration timeout) async {
    try {
      final response = await HttpConnectionPool.instance.client.get<void>(
        url,
        options: Options(
          receiveTimeout: timeout,
          sendTimeout: timeout,
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
      return response.statusCode;
    } catch (_) {
      return null;
    }
  }
}
