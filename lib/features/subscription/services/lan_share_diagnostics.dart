/// Диагностика локальной сети при сбое передачи подписки между устройствами.
library;

import 'package:connectivity_plus/connectivity_plus.dart';

import '../models/share_models.dart';

/// Проверяет тип сети и подсказывает пользователю точную причину и действие.
abstract final class LanShareDiagnostics {
  /// Определяет [ShareNetworkDiagnosis] по результатам подключения.
  static Future<ShareNetworkDiagnosis> diagnose({
    Future<List<ConnectivityResult>> Function()? checkConnectivity,
  }) async {
    final List<ConnectivityResult> results;
    try {
      results = await (checkConnectivity ?? Connectivity().checkConnectivity)();
    } catch (_) {
      return ShareNetworkDiagnosis.unknown;
    }
    return classify(results);
  }

  /// Чистая классификация списка подключений ОС (покрывается тестами).
  static ShareNetworkDiagnosis classify(List<ConnectivityResult> results) {
    if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
      return ShareNetworkDiagnosis.offline;
    }
    final hasLan = results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
    final hasVpn = results.contains(ConnectivityResult.vpn);
    if (!hasLan && results.contains(ConnectivityResult.mobile)) {
      return ShareNetworkDiagnosis.cellularOnly;
    }
    if (hasVpn) return ShareNetworkDiagnosis.vpnActive;
    if (hasLan) return ShareNetworkDiagnosis.isolatedOrFirewall;
    return ShareNetworkDiagnosis.unknown;
  }
}
