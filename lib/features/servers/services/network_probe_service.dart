/// Сервис безопасного определения параметров текущей сети (NetworkProbe).
///
/// Определяет тип сети, обезличенный отпечаток без опасных разрешений геолокации
/// (AGENTS.md, правило 7), безопасный размер MTU и наличие портала авторизации (Captive Portal).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:network_info_plus/network_info_plus.dart';

import '../../../core/constants/diagnostics_constants.dart';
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

/// Провайдер оператора и MCC-MNC сотовой сети (без опасных разрешений).
typedef CarrierIdentityProvider = Future<({String? carrier, String? mccMnc})?>
    Function();

/// Сервис определения параметров активной сети.
class NetworkProbeService {
  /// Создаёт сервис проверки сети.
  NetworkProbeService({
    ConnectivityChecker? connectivityChecker,
    NetworkInfo? networkInfo,
    NetworkInterfacesProvider? interfacesProvider,
    CaptivePortalProbe? portalProbe,
    Future<bool> Function()? nativeCaptiveCheck,
    List<String> Function()? captiveUrlsProvider,
    CarrierIdentityProvider? carrierIdentityProvider,
  })  : _connectivityChecker = connectivityChecker ?? _defaultConnectivity,
        _networkInfo = networkInfo ?? NetworkInfo(),
        _interfacesProvider = interfacesProvider ?? NetworkInterface.list,
        _portalProbe = portalProbe ?? _defaultPortalProbe,
        _nativeCaptiveCheck = nativeCaptiveCheck,
        _captiveUrlsProvider = captiveUrlsProvider,
        _carrierIdentityProvider = carrierIdentityProvider;

  final ConnectivityChecker _connectivityChecker;
  final NetworkInfo _networkInfo;
  final NetworkInterfacesProvider _interfacesProvider;
  final CaptivePortalProbe _portalProbe;
  final Future<bool> Function()? _nativeCaptiveCheck;
  final List<String> Function()? _captiveUrlsProvider;
  final CarrierIdentityProvider? _carrierIdentityProvider;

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
      // `none` может прийти в одном списке с активным интерфейсом во время
      // переключения Wi-Fi ↔ сотовая: сеть считаем отсутствующей только если
      // других результатов нет.
      if (results.isEmpty ||
          results.every((result) => result == ConnectivityResult.none)) {
        return NetworkSnapshot.disconnected(now: timestamp);
      }

      if (results.contains(ConnectivityResult.wifi)) {
        return await _probeWifi(timestamp, checkCaptive: checkCaptive);
      }

      if (results.contains(ConnectivityResult.mobile)) {
        return await _probeCellular(timestamp, checkCaptive: checkCaptive);
      }

      if (results.contains(ConnectivityResult.ethernet)) {
        return NetworkSnapshot(
          kind: NetworkKind.ethernet,
          fingerprint: 'eth:wired',
          region: _deviceRegion(),
          isMetered: false,
          suggestedMtu: 1500,
          timestamp: timestamp,
        );
      }

      return NetworkSnapshot(
        kind: NetworkKind.other,
        fingerprint: 'net:other',
        region: _deviceRegion(),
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
        if (_isWifiInterfaceName(iface.name)) {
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

    bool isCaptive = false;
    if (checkCaptive) {
      isCaptive = await _detectCaptivePortal();
    }

    return NetworkSnapshot(
      kind: NetworkKind.wifi,
      fingerprint: fingerprint,
      ssid: ssid,
      region: _deviceRegion(),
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
    final identity = await _readCarrierIdentity();
    final mccMnc = identity?.mccMnc?.trim() ?? '';
    final carrier = identity?.carrier?.trim();

    bool isCaptive = false;
    if (checkCaptive) {
      isCaptive = await _detectCaptivePortal();
    }

    return NetworkSnapshot(
      kind: NetworkKind.cellular,
      fingerprint: mccMnc.isEmpty ? 'cell:mobile' : 'cell:$mccMnc',
      carrier: carrier == null || carrier.isEmpty ? null : carrier,
      region: _deviceRegion(),
      isMetered: true,
      isCaptivePortal: isCaptive,
      suggestedMtu: cellularMtu,
      timestamp: timestamp,
    );
  }

  Future<({String? carrier, String? mccMnc})?> _readCarrierIdentity() async {
    final provider = _carrierIdentityProvider;
    if (provider == null) return null;
    try {
      return await provider().timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    }
  }

  static String? _deviceRegion() {
    final code = PlatformDispatcher.instance.locale.countryCode?.trim();
    if (code == null || code.length != 2) return null;
    return code.toUpperCase();
  }

  Future<bool> _detectCaptivePortal() async {
    try {
      final nativeCheck = _nativeCaptiveCheck;
      if (nativeCheck != null && await nativeCheck()) {
        return true;
      }
      final urls = _captiveUrlsProvider?.call() ??
          DiagnosticsConstants.captivePortalCheckUrls;
      if (urls.isEmpty) return false;
      // Проверяем точки параллельно: последовательные таймауты по 2 секунды
      // растягивали смену сети до 6 секунд, пока хотя бы один адрес отвечал.
      final statuses = await Future.wait<int?>([
        for (final url in urls)
          _portalProbe(url, const Duration(seconds: 2))
              .catchError((Object _) => null),
      ]);
      for (var i = 0; i < urls.length; i++) {
        final url = urls[i];
        final statusCode = statuses[i];
        if (statusCode == null) continue;
        final isSuccess204Url = url.contains('generate_204');
        // HTTP 204 на /generate_204 и 200 на success.txt/hotspot-detect — свободный доступ;
        // 3xx редирект, 511 (Network Auth Required) или 200 вместо 204 — Captive Portal.
        if (statusCode == 204 && isSuccess204Url) return false;
        if (statusCode == 200 && !isSuccess204Url) return false;
        if ((statusCode >= 300 && statusCode < 400) ||
            statusCode == 511 ||
            (isSuccess204Url && statusCode == 200)) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Имена беспроводных интерфейсов разных ОС: Android `wlan0`, Linux
  /// `wlp2s0`/`wlan0`, macOS `en0`, Windows `Wi-Fi`.
  static bool _isWifiInterfaceName(String rawName) {
    final name = rawName.trim().toLowerCase();
    return name.contains('wlan') ||
        name.contains('wifi') ||
        name.contains('wi-fi') ||
        name.contains('wireless') ||
        name.startsWith('wl') ||
        name == 'en0';
  }

  static Future<List<ConnectivityResult>> _defaultConnectivity() =>
      Connectivity().checkConnectivity();

  static Future<int?> _defaultPortalProbe(String url, Duration timeout) async {
    try {
      final response = await HttpConnectionPool.instance.client.get<void>(
        url,
        options: Options(
          connectTimeout: timeout,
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
